import crypto from "node:crypto";
import { getStore } from "@netlify/blobs";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Admin-Key",
  "Cache-Control": "no-store",
};

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      ...CORS_HEADERS,
    },
  });
}

function getJwtSecret() {
  return process.env.ZEN_JWT_SECRET || "zen-fallback-dev-secret-change-in-prod";
}

function hashPassword(password, saltHex) {
  const salt = saltHex || crypto.randomBytes(16).toString("hex");
  const derived = crypto.scryptSync(password, salt, 64).toString("hex");
  return `${salt}:${derived}`;
}

function verifyPassword(password, stored) {
  if (!stored || !stored.includes(":")) return false;
  const [salt, hashHex] = stored.split(":");
  const derived = crypto.scryptSync(password, salt, 64);
  const expected = Buffer.from(hashHex, "hex");
  if (derived.length !== expected.length) return false;
  return crypto.timingSafeEqual(derived, expected);
}

function b64url(input) {
  const buf = typeof input === "string" ? Buffer.from(input, "utf8") : input;
  return buf.toString("base64").replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

function unb64url(str) {
  const padded = str.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - (str.length % 4)) % 4);
  return Buffer.from(padded, "base64").toString("utf8");
}

function signToken(payload) {
  const header = b64url(JSON.stringify({ alg: "HS256", typ: "JWT" }));
  const nowSec = Math.floor(Date.now() / 1000);
  const body = b64url(
    JSON.stringify({
      ...payload,
      iat: nowSec,
      exp: nowSec + 60 * 60 * 24 * 180, // 180 days
    })
  );
  const sig = b64url(
    crypto.createHmac("sha256", getJwtSecret()).update(`${header}.${body}`).digest()
  );
  return `${header}.${body}.${sig}`;
}

function verifyToken(token) {
  if (!token || typeof token !== "string") return null;
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const [header, body, sig] = parts;
  const expectedSig = b64url(
    crypto.createHmac("sha256", getJwtSecret()).update(`${header}.${body}`).digest()
  );
  const a = Buffer.from(sig);
  const b = Buffer.from(expectedSig);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  try {
    const parsed = JSON.parse(unb64url(body));
    if (parsed.exp && parsed.exp < Math.floor(Date.now() / 1000)) return null;
    return parsed;
  } catch {
    return null;
  }
}

function normalizeEmail(raw) {
  return String(raw || "").trim().toLowerCase();
}

function isValidEmail(email) {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
}

function getAuthUser(req) {
  const auth = req.headers.get("authorization") || "";
  if (!auth.toLowerCase().startsWith("bearer ")) return null;
  return verifyToken(auth.slice(7).trim());
}

async function recordUserInIndex(usersStore, user) {
  const index = (await usersStore.get("users_index", { type: "json" })) || [];
  const next = Array.isArray(index) ? index.filter((u) => u.id !== user.id) : [];
  next.unshift({
    id: user.id,
    email: user.email,
    createdAt: user.createdAt,
    lastActiveAt: new Date().toISOString(),
  });
  await usersStore.setJSON("users_index", next);
}

async function sendResendEmail({ to, subject, text, replyTo }) {
  const apiKey = process.env.RESEND_API_KEY;
  if (!apiKey) return false;
  const from = process.env.ZEN_EMAIL_FROM || "Zen <onboarding@resend.dev>";
  try {
    const res = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        from,
        to: [to],
        subject,
        text,
        ...(replyTo ? { reply_to: replyTo } : {}),
      }),
    });
    return res.ok;
  } catch {
    return false;
  }
}

function mergeSyncData(existing, incoming) {
  const base = existing && typeof existing === "object" ? existing : {};
  const inc = incoming && typeof incoming === "object" ? incoming : {};

  const deletedSet = new Set([
    ...(Array.isArray(base.deletedHabitIds) ? base.deletedHabitIds : []),
    ...(Array.isArray(inc.deletedHabitIds) ? inc.deletedHabitIds : []),
  ]);
  const deletedBnSet = new Set([
    ...(Array.isArray(base.deletedBottleneckIds) ? base.deletedBottleneckIds : []),
    ...(Array.isArray(inc.deletedBottleneckIds) ? inc.deletedBottleneckIds : []),
  ]);
  const deletedSessionSet = new Set([
    ...(Array.isArray(base.deletedSessionIds) ? base.deletedSessionIds : []),
    ...(Array.isArray(inc.deletedSessionIds) ? inc.deletedSessionIds : []),
  ]);

  // Merge habits by id (incoming overrides fields for same id; preserve remote-only habits)
  const habitsMap = new Map();
  for (const h of Array.isArray(base.habits) ? base.habits : []) {
    if (h && h.id && !deletedSet.has(h.id)) habitsMap.set(h.id, h);
  }
  for (const h of Array.isArray(inc.habits) ? inc.habits : []) {
    if (h && h.id && !deletedSet.has(h.id)) habitsMap.set(h.id, h);
  }

  // Merge sessions by id:
  // - completed beats running/awaiting_keep_going (so early-stopped sessions never revert to running)
  // - otherwise higher blockCount / totalMinutes wins
  const statusRank = (st) =>
    st === "completed" ? 3 : st === "awaiting_keep_going" ? 2 : 1;
  const sessionsMap = new Map();
  const putSession = (s) => {
    if (!s || !s.id || deletedSet.has(s.habitId) || deletedSessionSet.has(s.id)) {
      return;
    }
    const prev = sessionsMap.get(s.id);
    if (!prev) {
      sessionsMap.set(s.id, s);
      return;
    }
    const prevRank = statusRank(prev.status);
    const nextRank = statusRank(s.status);
    if (nextRank > prevRank) {
      sessionsMap.set(s.id, s);
      return;
    }
    if (nextRank < prevRank) return;
    const prevScore = (prev.blockCount || 1) * 10000 + (prev.totalMinutes || 0);
    const nextScore = (s.blockCount || 1) * 10000 + (s.totalMinutes || 0);
    if (nextScore >= prevScore) sessionsMap.set(s.id, s);
  };
  for (const s of Array.isArray(base.sessions) ? base.sessions : []) putSession(s);
  for (const s of Array.isArray(inc.sessions) ? inc.sessions : []) putSession(s);

  // Merge sessionBlocks by id
  const blocksMap = new Map();
  for (const b of Array.isArray(base.sessionBlocks) ? base.sessionBlocks : []) {
    if (b && b.id && !deletedSet.has(b.habitId) && !deletedSessionSet.has(b.sessionId)) {
      blocksMap.set(b.id, b);
    }
  }
  for (const b of Array.isArray(inc.sessionBlocks) ? inc.sessionBlocks : []) {
    if (b && b.id && !deletedSet.has(b.habitId) && !deletedSessionSet.has(b.sessionId)) {
      blocksMap.set(b.id, b);
    }
  }

  // Merge bottlenecks by id (newer updatedAtMs wins; honor deletedBottleneckIds tombstones)
  const bnsMap = new Map();
  const putBn = (bn) => {
    if (!bn || !bn.id || deletedSet.has(bn.habitId) || deletedBnSet.has(bn.id)) return;
    const prev = bnsMap.get(bn.id);
    if (!prev || (bn.updatedAtMs || 0) >= (prev.updatedAtMs || 0)) {
      bnsMap.set(bn.id, bn);
    }
  };
  for (const bn of Array.isArray(base.bottlenecks) ? base.bottlenecks : []) putBn(bn);
  for (const bn of Array.isArray(inc.bottlenecks) ? inc.bottlenecks : []) putBn(bn);

  const sessionBottlenecks = {
    ...(base.sessionBottlenecks || {}),
    ...(inc.sessionBottlenecks || {}),
  };

  const sessionBottleneckNotes = {
    ...(base.sessionBottleneckNotes || {}),
    ...(inc.sessionBottleneckNotes || {}),
  };

  const lastBottlenecks = {
    ...(base.lastBottlenecks || {}),
    ...(inc.lastBottlenecks || {}),
  };

  const pinnedBottlenecks = {
    ...(base.pinnedBottlenecks || {}),
    ...(inc.pinnedBottlenecks || {}),
  };

  const obsessionHabitId =
    inc.obsessionHabitId !== undefined
      ? inc.obsessionHabitId
      : base.obsessionHabitId || "";

  const dailyZenTargetMinutes =
    typeof inc.dailyZenTargetMinutes === "number"
      ? inc.dailyZenTargetMinutes
      : typeof base.dailyZenTargetMinutes === "number"
        ? base.dailyZenTargetMinutes
        : undefined;

  const habits = Array.from(habitsMap.values()).sort(
    (a, b) => (a.sortOrder || 0) - (b.sortOrder || 0)
  );

  return {
    updatedAtMs: Date.now(),
    deletedHabitIds: Array.from(deletedSet),
    deletedBottleneckIds: Array.from(deletedBnSet),
    deletedSessionIds: Array.from(deletedSessionSet),
    habits,
    sessions: Array.from(sessionsMap.values()).sort(
      (a, b) => (a.startedAt || 0) - (b.startedAt || 0)
    ),
    sessionBlocks: Array.from(blocksMap.values()),
    bottlenecks: Array.from(bnsMap.values()),
    sessionBottlenecks,
    sessionBottleneckNotes,
    lastBottlenecks,
    pinnedBottlenecks,
    obsessionHabitId,
    ...(dailyZenTargetMinutes !== undefined ? { dailyZenTargetMinutes } : {}),
  };
}

function compareSemver(a, b) {
  const parse = (v) =>
    String(v || "")
      .trim()
      .replace(/^[vV]/, "")
      .split("+")[0]
      .split(".")
      .map((p) => parseInt(p.replace(/[^0-9]/g, ""), 10) || 0);
  const pa = parse(a);
  const pb = parse(b);
  const len = Math.max(pa.length, pb.length);
  for (let i = 0; i < len; i++) {
    const va = pa[i] || 0;
    const vb = pb[i] || 0;
    if (va !== vb) return va > vb ? 1 : -1;
  }
  return 0;
}

export default async (req, context) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }

  const url = new URL(req.url);
  const path = url.pathname.replace(/\/+$/, "");

  try {
    // Health
    if (path === "/api/health" && req.method === "GET") {
      return json({
        ok: true,
        service: "zen-focus-app",
        version: "1.2.1",
        otpEnabled: Boolean(process.env.RESEND_API_KEY),
      });
    }

    const releasesStore = getStore("zen-releases");

    // Latest Android release manifest (?channel=personal | generalized | now)
    if (path === "/api/release" && req.method === "GET") {
      const rawChannel = (url.searchParams.get("channel") || "generalized").toLowerCase();
      const channel =
        rawChannel === "personal"
          ? "personal"
          : rawChannel === "now"
            ? "now"
            : "generalized";

      const stored = await releasesStore.get(`channel:${channel}`, {
        type: "json",
      });

      // Compare GitHub latest release vs stored Netlify release for the requested flavor
      let ghRelease = null;
      try {
        const ghRes = await fetch(
          "https://api.github.com/repos/etreks/Zen-habit-/releases/latest",
          {
            headers: {
              Accept: "application/vnd.github+json",
              "User-Agent": "Zen-Netlify-API",
            },
          }
        );
        if (ghRes.ok) {
          const rel = await ghRes.json();
          const assets = rel.assets || [];
          const apk = assets.find((a) => {
            const n = String(a.name || "").toLowerCase();
            if (!n.endsWith(".apk")) return false;
            if (channel === "now") return n === "now.apk" || n.includes("now");
            if (channel === "personal") {
              return n === "zen-personal.apk" || n.includes("personal");
            }
            return (
              n === "zen.apk" ||
              n.includes("generalized") ||
              (n.includes("zen") && !n.includes("personal") && !n.includes("now"))
            );
          });
          if (rel.tag_name && apk?.browser_download_url) {
            ghRelease = {
              version: String(rel.tag_name).replace(/^[vV]/, ""),
              notes: rel.body || "Latest Zen update.",
              downloadUrl: apk.browser_download_url,
              channel,
              source: "github",
            };
          }
        }
      } catch {
        // fallback below
      }

      if (
        stored &&
        stored.version &&
        stored.downloadUrl &&
        (!ghRelease || compareSemver(stored.version, ghRelease.version) > 0)
      ) {
        return json({
          version: String(stored.version).replace(/^[vV]/, ""),
          notes: stored.notes || "Latest Zen update.",
          downloadUrl: stored.downloadUrl,
          channel,
          updatedAt: stored.updatedAt || null,
          source: "netlify",
        });
      }

      if (ghRelease) return json(ghRelease);

      return json({
        version: "4.1.0",
        notes: "Zen 4.1.0",
        downloadUrl: "",
        channel,
        source: "netlify",
      });
    }

    // Admin endpoint to publish/update a direct release manifest (personal or generalized)
    if (path === "/api/admin/release" && req.method === "POST") {
      const providedKey =
        req.headers.get("x-admin-key") || url.searchParams.get("key") || "";
      const expectedKey = process.env.ZEN_ADMIN_KEY || "";
      if (!expectedKey || providedKey !== expectedKey) {
        return json({ error: "Forbidden" }, 403);
      }
      const body = await req.json();
      const channel =
        String(body.channel || "personal").toLowerCase() === "generalized"
          ? "generalized"
          : "personal";
      const version = String(body.version || "").trim().replace(/^[vV]/, "");
      const downloadUrl = String(body.downloadUrl || "").trim();
      const notes = String(body.notes || "").trim();
      if (!version) {
        return json({ error: "version is required" }, 400);
      }
      const record = {
        channel,
        version,
        downloadUrl,
        notes: notes || `Zen ${version} is ready.`,
        updatedAt: new Date().toISOString(),
      };
      await releasesStore.setJSON(`channel:${channel}`, record);
      return json({ ok: true, release: record });
    }

    const usersStore = getStore("zen-users");
    const dataStore = getStore("zen-data");
    const feedbackStore = getStore("zen-feedback");

    // Unified Continue (Instagram/Notion style: signs in if account exists,
    // or creates a new account automatically if the email is new)
    if (path === "/api/auth/continue" && req.method === "POST") {
      const body = await req.json();
      const email = normalizeEmail(body.email);
      const password = String(body.password || "");
      if (!isValidEmail(email)) return json({ error: "Enter a valid email address." }, 400);
      if (password.length < 6) {
        return json({ error: "Password must be at least 6 characters." }, 400);
      }

      const existing = await usersStore.get(`email:${email}`, { type: "json" });
      if (existing) {
        if (!verifyPassword(password, existing.passwordHash)) {
          return json({ error: "Incorrect password for this account." }, 401);
        }
        await recordUserInIndex(usersStore, existing);
        const token = signToken({ sub: existing.id, email: existing.email });
        return json({
          token,
          isNewUser: false,
          user: { id: existing.id, email: existing.email, createdAt: existing.createdAt },
        });
      }

      const user = {
        id: crypto.randomUUID(),
        email,
        passwordHash: hashPassword(password),
        createdAt: new Date().toISOString(),
      };
      await usersStore.setJSON(`email:${email}`, user);
      await recordUserInIndex(usersStore, user);

      const token = signToken({ sub: user.id, email: user.email });
      return json({
        token,
        isNewUser: true,
        user: { id: user.id, email: user.email, createdAt: user.createdAt },
      }, 201);
    }

    // Signup (Email + Password) — also signs in smoothly if existing credentials match
    if (path === "/api/auth/signup" && req.method === "POST") {
      const body = await req.json();
      const email = normalizeEmail(body.email);
      const password = String(body.password || "");
      if (!isValidEmail(email)) return json({ error: "Enter a valid email address." }, 400);
      if (password.length < 6) {
        return json({ error: "Password must be at least 6 characters." }, 400);
      }

      const existing = await usersStore.get(`email:${email}`, { type: "json" });
      if (existing) {
        if (verifyPassword(password, existing.passwordHash)) {
          await recordUserInIndex(usersStore, existing);
          const token = signToken({ sub: existing.id, email: existing.email });
          return json({
            token,
            isNewUser: false,
            user: { id: existing.id, email: existing.email, createdAt: existing.createdAt },
          });
        }
        return json({ error: "Incorrect password for this account." }, 401);
      }

      const user = {
        id: crypto.randomUUID(),
        email,
        passwordHash: hashPassword(password),
        createdAt: new Date().toISOString(),
      };
      await usersStore.setJSON(`email:${email}`, user);
      await recordUserInIndex(usersStore, user);

      const token = signToken({ sub: user.id, email: user.email });
      return json({
        token,
        isNewUser: true,
        user: { id: user.id, email: user.email, createdAt: user.createdAt },
      }, 201);
    }

    // Login (Email + Password)
    if (path === "/api/auth/login" && req.method === "POST") {
      const body = await req.json();
      const email = normalizeEmail(body.email);
      const password = String(body.password || "");
      if (!isValidEmail(email)) return json({ error: "Enter a valid email address." }, 400);

      const user = await usersStore.get(`email:${email}`, { type: "json" });
      if (!user || !verifyPassword(password, user.passwordHash)) {
        return json({ error: "Incorrect email or password." }, 401);
      }

      await recordUserInIndex(usersStore, user);
      const token = signToken({ sub: user.id, email: user.email });
      return json({
        token,
        user: { id: user.id, email: user.email, createdAt: user.createdAt },
      });
    }

    // 6-digit Email OTP Request (uses Resend when RESEND_API_KEY is configured)
    if (path === "/api/auth/otp/request" && req.method === "POST") {
      const body = await req.json();
      const email = normalizeEmail(body.email);
      if (!isValidEmail(email)) return json({ error: "Enter a valid email address." }, 400);
      if (!process.env.RESEND_API_KEY) {
        return json(
          {
            error:
              "Email codes are not enabled on this server yet. Use Create account or Sign in with password.",
          },
          400
        );
      }
      const code = String(crypto.randomInt(100000, 999999));
      await usersStore.setJSON(`otp:${email}`, {
        codeHash: hashPassword(code),
        expiresAtMs: Date.now() + 10 * 60 * 1000,
      });
      const sent = await sendResendEmail({
        to: email,
        subject: `${code} is your Zen sign-in code`,
        text: `Your 6-digit Zen sign-in code is: ${code}\n\nIt expires in 10 minutes.`,
      });
      if (!sent) {
        return json({ error: "Could not deliver email code right now." }, 502);
      }
      return json({ ok: true, sent: true });
    }

    // 6-digit Email OTP Verify
    if (path === "/api/auth/otp/verify" && req.method === "POST") {
      const body = await req.json();
      const email = normalizeEmail(body.email);
      const code = String(body.code || "").trim();
      const record = await usersStore.get(`otp:${email}`, { type: "json" });
      if (!record || Date.now() > record.expiresAtMs || !verifyPassword(code, record.codeHash)) {
        return json({ error: "Invalid or expired code." }, 401);
      }
      await usersStore.delete(`otp:${email}`);

      let user = await usersStore.get(`email:${email}`, { type: "json" });
      if (!user) {
        user = {
          id: crypto.randomUUID(),
          email,
          passwordHash: "",
          createdAt: new Date().toISOString(),
        };
        await usersStore.setJSON(`email:${email}`, user);
      }
      await recordUserInIndex(usersStore, user);
      const token = signToken({ sub: user.id, email: user.email });
      return json({
        token,
        user: { id: user.id, email: user.email, createdAt: user.createdAt },
      });
    }

    // Current User
    if (path === "/api/auth/me" && req.method === "GET") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      return json({ id: claims.sub, email: claims.email });
    }

    // Two-Way Lossless Sync (Android <-> Web <-> iOS PWA)
    if (path === "/api/sync") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      const key = `user:${claims.sub}`;

      if (req.method === "GET") {
        const existing = await dataStore.get(key, { type: "json" });
        return json({ ok: true, data: existing || null });
      }

      if (req.method === "POST") {
        const incoming = await req.json();
        const existing = await dataStore.get(key, { type: "json" });
        const merged = mergeSyncData(existing, incoming);
        await dataStore.setJSON(key, merged);
        return json({ ok: true, data: merged });
      }
    }

    // Direct Feedback -> Stored in Blobs + Netlify Forms + Email (when Resend configured)
    if (path === "/api/feedback" && req.method === "POST") {
      const body = await req.json();
      const message = String(body.message || "").trim();
      if (!message) return json({ error: "Please write a message first." }, 400);

      const claims = getAuthUser(req);
      const email = normalizeEmail(body.email || claims?.email || "");
      const category = String(body.category || "General").trim();
      const appVersion = String(body.appVersion || "1.1.0").trim();
      const platform = String(body.platform || "web").trim();

      const item = {
        id: crypto.randomUUID(),
        email: email || "anonymous",
        category,
        message,
        appVersion,
        platform,
        createdAt: new Date().toISOString(),
      };

      const list = (await feedbackStore.get("feedback_list", { type: "json" })) || [];
      const next = Array.isArray(list) ? [item, ...list].slice(0, 500) : [item];
      await feedbackStore.setJSON("feedback_list", next);

      // Forward to Netlify Forms so submissions show up in Netlify Dashboard & email notifications
      const origin = url.origin;
      try {
        const params = new URLSearchParams({
          "form-name": "zen-feedback",
          email: item.email,
          category: item.category,
          message: item.message,
          appVersion: item.appVersion,
          platform: item.platform,
        });
        await fetch(`${origin}/__forms.html`, {
          method: "POST",
          headers: { "Content-Type": "application/x-www-form-urlencoded" },
          body: params.toString(),
        });
      } catch {
        // Non-fatal: already safely stored in Netlify Blobs
      }

      // Direct email via Resend if configured
      const targetEmail = process.env.ZEN_FEEDBACK_EMAIL || "satyamp7092@gmail.com";
      await sendResendEmail({
        to: targetEmail,
        replyTo: isValidEmail(email) ? email : undefined,
        subject: `[Zen ${appVersion} · ${platform}] ${category} feedback`,
        text: `From: ${item.email}\nCategory: ${category}\nPlatform: ${platform} (${appVersion})\nTime: ${item.createdAt}\n\n${message}`,
      });

      return json({ ok: true, id: item.id }, 201);
    }

    // Admin endpoints (protected by ZEN_ADMIN_KEY) so Satyam can inspect user emails & feedback
    if (path === "/api/admin/users" || path === "/api/admin/feedback") {
      const providedKey =
        req.headers.get("x-admin-key") || url.searchParams.get("key") || "";
      const expectedKey = process.env.ZEN_ADMIN_KEY || "";
      if (!expectedKey || providedKey !== expectedKey) {
        return json({ error: "Forbidden" }, 403);
      }
      if (path === "/api/admin/users") {
        const users = (await usersStore.get("users_index", { type: "json" })) || [];
        return json({ ok: true, count: users.length, users });
      }
      if (path === "/api/admin/feedback") {
        const items = (await feedbackStore.get("feedback_list", { type: "json" })) || [];
        return json({ ok: true, count: items.length, feedback: items });
      }
    }

    return json({ error: "Not found" }, 404);
  } catch (err) {
    return json({ error: err?.message || "Internal server error" }, 500);
  }
};

export const config = {
  path: "/api/*",
};
