import crypto from "node:crypto";
import { getStore } from "@netlify/blobs";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Admin-Key",
  "Cache-Control": "no-store",
};

const STARTER_HABIT_IDS = new Set(["deep_work", "workout", "build", "reading"]);

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      ...CORS_HEADERS,
    },
  });
}

function getEnv(name, fallback = "") {
  try {
    if (typeof Netlify !== "undefined" && Netlify?.env?.get) {
      const v = Netlify.env.get(name);
      if (v !== undefined) return v;
    }
  } catch {}
  return process.env[name] ?? fallback;
}

function getJwtSecret() {
  return getEnv("ZEN_JWT_SECRET", "zen-fallback-dev-secret-change-in-prod");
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
  const apiKey = getEnv("RESEND_API_KEY");
  if (!apiKey) return false;
  const from = getEnv("ZEN_EMAIL_FROM", "Zen <onboarding@resend.dev>");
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

function isUntouchedStarterPayload(payload) {
  if (!payload || typeof payload !== "object") return true;
  if (Array.isArray(payload.sessions) && payload.sessions.length > 0) return false;
  if (Array.isArray(payload.bottlenecks) && payload.bottlenecks.length > 0) return false;
  if (Array.isArray(payload.deletedHabitIds) && payload.deletedHabitIds.length > 0) return false;
  if (Array.isArray(payload.deletedBottleneckIds) && payload.deletedBottleneckIds.length > 0) return false;
  const habits = Array.isArray(payload.habits) ? payload.habits : [];
  if (habits.length === 0) return true;
  return habits.every((h) => h && STARTER_HABIT_IDS.has(h.id));
}

function mergeMilestones(baseList, incList, deletedIds) {
  const delSet = new Set(Array.isArray(deletedIds) ? deletedIds : []);
  const map = new Map();
  const isRemoteUrl = (s) => typeof s === "string" && /^https?:\/\//i.test(s.trim());
  const normalizeM = (m) => ({
    id: String(m.id),
    dueDateKey: String(m.dueDateKey || ""),
    note: String(m.note || ""),
    isCompleted: Boolean(m.isCompleted),
    ...(m.notCompleted ? { notCompleted: true } : {}),
    ...(m.completedAtMs ? { completedAtMs: Number(m.completedAtMs) } : {}),
    ...(m.updatedAtMs ? { updatedAtMs: Number(m.updatedAtMs) } : {}),
    ...(m.completedBy ? { completedBy: String(m.completedBy) } : {}),
    ...(m.audioPath && String(m.audioPath).trim()
      ? { audioPath: String(m.audioPath).trim() }
      : {}),
    ...(m.audioDurationSec != null && Number(m.audioDurationSec) > 0
      ? { audioDurationSec: Number(m.audioDurationSec) }
      : {}),
  });
  const put = (m) => {
    if (!m || !m.id || delSet.has(m.id)) return;
    const prev = map.get(m.id);
    const norm = normalizeM(m);
    if (!prev) {
      map.set(m.id, norm);
      return;
    }
    const prevTs = Number(prev.updatedAtMs || prev.completedAtMs || 0);
    const nextTs = Number(norm.updatedAtMs || norm.completedAtMs || 0);
    // Prefer cloud https:// audio URL over a device-local path so collaborators always get playable audio
    const bestAudioPath = isRemoteUrl(norm.audioPath)
      ? norm.audioPath
      : isRemoteUrl(prev.audioPath)
        ? prev.audioPath
        : (norm.audioPath || prev.audioPath);
    const bestAudioDur = norm.audioDurationSec || prev.audioDurationSec;
    if (nextTs >= prevTs) {
      map.set(m.id, {
        ...prev,
        ...norm,
        isCompleted: Boolean(norm.isCompleted),
        ...(bestAudioPath ? { audioPath: bestAudioPath } : {}),
        ...(bestAudioDur ? { audioDurationSec: bestAudioDur } : {}),
      });
    } else if (bestAudioPath && bestAudioPath !== prev.audioPath) {
      map.set(m.id, {
        ...prev,
        audioPath: bestAudioPath,
        ...(bestAudioDur ? { audioDurationSec: bestAudioDur } : {}),
      });
    }
  };
  for (const m of Array.isArray(baseList) ? baseList : []) put(m);
  for (const m of Array.isArray(incList) ? incList : []) put(m);
  return Array.from(map.values()).sort((a, b) =>
    String(a.dueDateKey || "").localeCompare(String(b.dueDateKey || ""))
  );
}

/**
 * Piece-level merge for a bottleneck so concurrent edits to notes, title,
 * deadlines/milestones, photos, and overcome/archive status don't silently
 * overwrite each other.
 */
function mergeBottleneckPieces(prev, inc, editorEmail = null) {
  if (!prev) {
    const now = Number(inc.updatedAtMs || Date.now());
    const delMs = Array.isArray(inc.deletedMilestoneIds) ? inc.deletedMilestoneIds : [];
    return {
      ...inc,
      title: String(inc.title || "").trim(),
      solutionNotes: String(inc.solutionNotes ?? inc.solution ?? ""),
      photoPaths: Array.isArray(inc.photoPaths) ? inc.photoPaths.filter(Boolean) : [],
      milestones: mergeMilestones([], inc.milestones, delMs),
      deletedMilestoneIds: delMs,
      isOvercome: Boolean(inc.isOvercome),
      isArchived: Boolean(inc.isArchived),
      createdAtMs: Number(inc.createdAtMs || now),
      updatedAtMs: now,
      titleUpdatedAtMs: Number(inc.titleUpdatedAtMs || now),
      notesUpdatedAtMs: Number(inc.notesUpdatedAtMs || now),
      photosUpdatedAtMs: Number(inc.photosUpdatedAtMs || now),
      statusUpdatedAtMs: Number(inc.statusUpdatedAtMs || now),
      ...(editorEmail
        ? { lastEditedBy: editorEmail, lastEditedAtMs: Date.now() }
        : inc.lastEditedBy
          ? { lastEditedBy: String(inc.lastEditedBy), lastEditedAtMs: Number(inc.lastEditedAtMs || now) }
          : {}),
    };
  }

  const prevUpdated = Number(prev.updatedAtMs || 0);
  const incUpdated = Number(inc.updatedAtMs || 0);

  const prevTitleTs = Number(prev.titleUpdatedAtMs || prevUpdated);
  const incTitleTs = Number(inc.titleUpdatedAtMs || incUpdated);
  const useIncTitle = inc.title !== undefined && incTitleTs >= prevTitleTs;

  const prevNotesTs = Number(prev.notesUpdatedAtMs || prevUpdated);
  const incNotesTs = Number(inc.notesUpdatedAtMs || incUpdated);
  const incNotesRaw = inc.solutionNotes !== undefined ? inc.solutionNotes : inc.solution;
  const useIncNotes = incNotesRaw !== undefined && incNotesTs >= prevNotesTs;

  const prevPhotosTs = Number(prev.photosUpdatedAtMs || prevUpdated);
  const incPhotosTs = Number(inc.photosUpdatedAtMs || incUpdated);
  const useIncPhotos = Array.isArray(inc.photoPaths) && incPhotosTs >= prevPhotosTs;

  const prevStatusTs = Number(prev.statusUpdatedAtMs || prevUpdated);
  const incStatusTs = Number(inc.statusUpdatedAtMs || incUpdated);
  const useIncStatus = incStatusTs >= prevStatusTs;

  const deletedMilestoneIds = Array.from(
    new Set([
      ...(Array.isArray(prev.deletedMilestoneIds) ? prev.deletedMilestoneIds : []),
      ...(Array.isArray(inc.deletedMilestoneIds) ? inc.deletedMilestoneIds : []),
    ])
  );

  // If the incoming client had the same or newer full-list edit, detect removed milestone IDs
  // explicitly sent via deletedMilestoneIds (preserving additions from both sides).
  const milestones = mergeMilestones(prev.milestones, inc.milestones, deletedMilestoneIds);

  const nextOvercome = useIncStatus && inc.isOvercome !== undefined
    ? Boolean(inc.isOvercome)
    : Boolean(prev.isOvercome);
  const nextArchived = useIncStatus && inc.isArchived !== undefined
    ? Boolean(inc.isArchived)
    : Boolean(prev.isArchived);

  const nextUpdated = Math.max(prevUpdated, incUpdated, Date.now());
  const nextEditor = editorEmail || (incUpdated >= prevUpdated ? inc.lastEditedBy || prev.lastEditedBy : prev.lastEditedBy);

  return {
    ...prev,
    id: String(prev.id || inc.id),
    habitId: String(prev.habitId || inc.habitId || ""),
    title: useIncTitle ? String(inc.title || "").trim() : String(prev.title || ""),
    solutionNotes: useIncNotes ? String(incNotesRaw || "") : String(prev.solutionNotes || ""),
    photoPaths: useIncPhotos
      ? inc.photoPaths.filter(Boolean)
      : (Array.isArray(prev.photoPaths) ? prev.photoPaths.filter(Boolean) : []),
    milestones,
    deletedMilestoneIds,
    isOvercome: nextOvercome,
    isArchived: nextArchived,
    createdAtMs: Math.min(
      Number(prev.createdAtMs || nextUpdated),
      Number(inc.createdAtMs || nextUpdated)
    ),
    updatedAtMs: nextUpdated,
    titleUpdatedAtMs: useIncTitle ? incTitleTs : prevTitleTs,
    notesUpdatedAtMs: useIncNotes ? incNotesTs : prevNotesTs,
    photosUpdatedAtMs: useIncPhotos ? incPhotosTs : prevPhotosTs,
    statusUpdatedAtMs: useIncStatus ? incStatusTs : prevStatusTs,
    ...(nextOvercome ? { overcomeAtMs: Number(inc.overcomeAtMs || prev.overcomeAtMs || nextUpdated) } : {}),
    ...(nextArchived ? { archivedAtMs: Number(inc.archivedAtMs || prev.archivedAtMs || nextUpdated) } : {}),
    ...(nextEditor ? { lastEditedBy: String(nextEditor), lastEditedAtMs: nextUpdated } : {}),
  };
}

function mergeSyncData(existing, incoming) {
  const base = existing && typeof existing === "object" ? existing : {};
  const inc = incoming && typeof incoming === "object" ? incoming : {};

  // Defense in depth: never let an untouched 4-starter-chat browser/device
  // overwrite an existing cloud account that already has real user data.
  const existingHasRealData =
    (Array.isArray(base.habits) && base.habits.length > 0 && !isUntouchedStarterPayload(base)) ||
    (Array.isArray(base.sessions) && base.sessions.length > 0) ||
    (Array.isArray(base.bottlenecks) && base.bottlenecks.length > 0);
  if (existingHasRealData && isUntouchedStarterPayload(inc)) {
    return base;
  }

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

  // Merge habits by id using updatedAtMs so a stale tab never overwrites newer edits.
  const habitsMap = new Map();
  for (const h of Array.isArray(base.habits) ? base.habits : []) {
    if (h && h.id && !deletedSet.has(h.id)) habitsMap.set(h.id, h);
  }
  for (const h of Array.isArray(inc.habits) ? inc.habits : []) {
    if (!h || !h.id || deletedSet.has(h.id)) continue;
    const prev = habitsMap.get(h.id);
    if (!prev) {
      habitsMap.set(h.id, h);
      continue;
    }
    const prevTs = Number(prev.updatedAtMs || prev.createdAt || 0);
    const nextTs = Number(h.updatedAtMs || h.createdAt || 0);
    if (nextTs >= prevTs) {
      habitsMap.set(h.id, { ...prev, ...h, updatedAtMs: nextTs || Date.now() });
    }
  }

  // Merge sessions by id: completed > awaiting_keep_going > running, then higher blockCount/totalMinutes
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

  // Piece-level merge for bottlenecks by id (honors deletedBottleneckIds tombstones)
  const bnsMap = new Map();
  for (const bn of Array.isArray(base.bottlenecks) ? base.bottlenecks : []) {
    if (!bn || !bn.id || deletedSet.has(bn.habitId) || deletedBnSet.has(bn.id)) continue;
    bnsMap.set(bn.id, mergeBottleneckPieces(null, bn));
  }
  for (const bn of Array.isArray(inc.bottlenecks) ? inc.bottlenecks : []) {
    if (!bn || !bn.id || deletedSet.has(bn.habitId) || deletedBnSet.has(bn.id)) continue;
    bnsMap.set(bn.id, mergeBottleneckPieces(bnsMap.get(bn.id) || null, bn));
  }

  const sessionBottlenecks = {
    ...(base.sessionBottlenecks || {}),
    ...(inc.sessionBottlenecks || {}),
  };

  const sessionBottleneckNotes = {
    ...(base.sessionBottleneckNotes || {}),
    ...(inc.sessionBottleneckNotes || {}),
  };

  for (const delSid of deletedSessionSet) {
    delete sessionBottlenecks[delSid];
    delete sessionBottleneckNotes[delSid];
  }

  const lastBottlenecks = {
    ...(base.lastBottlenecks || {}),
    ...(inc.lastBottlenecks || {}),
  };

  const pinnedBottlenecks = {
    ...(base.pinnedBottlenecks || {}),
    ...(inc.pinnedBottlenecks || {}),
  };

  const obsessionHabitId =
    inc.obsessionHabitId !== undefined && inc.obsessionHabitId !== ""
      ? inc.obsessionHabitId
      : (inc.obsessionHabitId === "" && base.obsessionHabitId && Number(inc.updatedAtMs || 0) >= Number(base.updatedAtMs || 0))
        ? ""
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

// ---------------------------------------------------------------------------
// Shared Invitation-Based Chats Helpers (v5.0.0)
// ---------------------------------------------------------------------------

async function getUserSpaceIds(sharedStore, userId) {
  const list = await sharedStore.get(`user_spaces:${userId}`, { type: "json" });
  return Array.isArray(list) ? list.filter(Boolean) : [];
}

async function addUserSpaceId(sharedStore, userId, spaceId) {
  const list = await getUserSpaceIds(sharedStore, userId);
  if (!list.includes(spaceId)) {
    list.push(spaceId);
    await sharedStore.setJSON(`user_spaces:${userId}`, list);
  }
}

async function removeUserSpaceId(sharedStore, userId, spaceId) {
  const list = await getUserSpaceIds(sharedStore, userId);
  const next = list.filter((id) => id !== spaceId);
  await sharedStore.setJSON(`user_spaces:${userId}`, next);
}

/**
 * Strictly filters a shared space for [userId] on the server so members NEVER
 * receive bottlenecks they weren't granted access to.
 */
function filterSpaceForUser(space, userId) {
  if (!space || typeof space !== "object") return null;
  const members = Array.isArray(space.members) ? space.members : [];
  const member = members.find((m) => m.userId === userId);
  if (!member) return null;

  const isAdmin = space.ownerUserId === userId || member.role === "admin";
  const allowedSet = new Set(Array.isArray(member.allowedBottleneckIds) ? member.allowedBottleneckIds : []);
  const allBns = space.bottlenecks && typeof space.bottlenecks === "object"
    ? Object.values(space.bottlenecks)
    : [];

  const visibleBottlenecks = isAdmin
    ? allBns
    : allBns.filter((bn) => bn && bn.id && allowedSet.has(bn.id) && !bn.isArchived);

  return {
    id: space.id,
    ownerUserId: space.ownerUserId,
    ownerEmail: space.ownerEmail,
    ownerHabitId: space.ownerHabitId,
    chatName: space.chatName,
    chatPurpose: space.chatPurpose || "",
    calendarColorId: space.calendarColorId || "9",
    role: isAdmin ? "admin" : "member",
    allowedBottleneckIds: isAdmin
      ? allBns.map((b) => b.id)
      : Array.from(allowedSet),
    members: members.map((m) => ({
      userId: m.userId,
      email: m.email,
      role: m.role,
      joinedAtMs: m.joinedAtMs,
      bottleneckCount:
        m.role === "admin"
          ? allBns.filter((b) => b && !b.isArchived).length
          : (Array.isArray(m.allowedBottleneckIds) ? m.allowedBottleneckIds.length : 0),
      ...(isAdmin ? { allowedBottleneckIds: m.allowedBottleneckIds || [] } : {}),
    })),
    bottlenecks: visibleBottlenecks.sort((a, b) => (b.createdAtMs || 0) - (a.createdAtMs || 0)),
    updatedAtMs: space.updatedAtMs || Date.now(),
  };
}

async function listFilteredSpacesForUser(sharedStore, userId) {
  const spaceIds = await getUserSpaceIds(sharedStore, userId);
  const out = [];
  for (const sid of spaceIds) {
    const space = await sharedStore.get(`space:${sid}`, { type: "json" });
    const filtered = filterSpaceForUser(space, userId);
    if (filtered) out.push(filtered);
  }
  return out;
}

/**
 * When the owner syncs their personal data via POST /api/sync, propagate any
 * edited bottlenecks belonging to their shared spaces via piece-level merge so
 * members receive updates automatically.
 */
async function syncOwnerSharedSpacesFromPersonalData(sharedStore, userId, email, mergedPersonal) {
  const spaceIds = await getUserSpaceIds(sharedStore, userId);
  if (!spaceIds.length) return;
  const personalBns = Array.isArray(mergedPersonal.bottlenecks) ? mergedPersonal.bottlenecks : [];
  const personalHabits = Array.isArray(mergedPersonal.habits) ? mergedPersonal.habits : [];
  const deletedBnSet = new Set(Array.isArray(mergedPersonal.deletedBottleneckIds) ? mergedPersonal.deletedBottleneckIds : []);

  for (const sid of spaceIds) {
    const space = await sharedStore.get(`space:${sid}`, { type: "json" });
    if (!space || space.ownerUserId !== userId) continue;

    let changed = false;
    const habit = personalHabits.find((h) => h.id === space.ownerHabitId);
    if (habit && habit.name && habit.name !== space.chatName) {
      space.chatName = habit.name;
      space.chatPurpose = habit.purpose || "";
      changed = true;
    }

    space.bottlenecks = space.bottlenecks || {};
    for (const bn of personalBns) {
      if (bn.habitId !== space.ownerHabitId) continue;
      const existing = space.bottlenecks[bn.id] || null;
      // Only sync if bottleneck is already in space OR add newly created owner bottlenecks
      // (members only ever see bottlenecks in their allowedBottleneckIds, so new ones stay hidden until assigned).
      const mergedBn = mergeBottleneckPieces(existing, bn, existing ? email : null);
      if (!existing || JSON.stringify(existing) !== JSON.stringify(mergedBn)) {
        space.bottlenecks[bn.id] = mergedBn;
        changed = true;
      }
    }

    for (const delId of deletedBnSet) {
      if (space.bottlenecks[delId]) {
        delete space.bottlenecks[delId];
        for (const m of space.members || []) {
          if (Array.isArray(m.allowedBottleneckIds)) {
            m.allowedBottleneckIds = m.allowedBottleneckIds.filter((id) => id !== delId);
          }
        }
        changed = true;
      }
    }

    if (changed) {
      space.updatedAtMs = Date.now();
      await sharedStore.setJSON(`space:${sid}`, space);
    }
  }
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
        version: "6.0.0",
        otpEnabled: Boolean(getEnv("RESEND_API_KEY")),
        sharedChatsEnabled: true,
      });
    }

    const releasesStore = getStore("zen-releases");

    // Latest Android release manifest (?channel=zen | personal | generalized | now)
    if (path === "/api/release" && req.method === "GET") {
      const rawChannel = (url.searchParams.get("channel") || "zen").toLowerCase();
      const channel = rawChannel === "now" ? "now" : "zen";

      const stored = await releasesStore.get(`channel:${channel}`, {
        type: "json",
      });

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
          const apk =
            channel === "now"
              ? assets.find((a) => {
                  const n = String(a.name || "").toLowerCase();
                  return n.endsWith(".apk") && (n === "now.apk" || n.includes("now"));
                })
              : assets.find((a) => String(a.name || "").toLowerCase() === "zen.apk") ||
                assets.find((a) => {
                  const n = String(a.name || "").toLowerCase();
                  return n.endsWith(".apk") && n.includes("zen") && !n.includes("now");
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
        version: "6.0.0",
        notes: "Zen 6.0.0 — Galerie Chroma",
        downloadUrl: "",
        channel,
        source: "netlify",
      });
    }

    // Admin endpoint to publish/update a direct release manifest
    if (path === "/api/admin/release" && req.method === "POST") {
      const providedKey =
        req.headers.get("x-admin-key") || url.searchParams.get("key") || "";
      const expectedKey = getEnv("ZEN_ADMIN_KEY");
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
    const sharedStore = getStore("zen-shared");
    const mediaStore = getStore("zen-media");

    // -----------------------------------------------------------------------
    // Shared Media Upload & Serve (photos + voice audio sync across devices/members)
    // -----------------------------------------------------------------------
    if (path === "/api/media/upload" && req.method === "POST") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      const body = await req.json();
      const rawB64 = String(body.dataBase64 || "").trim();
      const contentType = String(body.contentType || "image/jpeg").trim();
      if (!rawB64) return json({ error: "Missing media data." }, 400);
      const cleanB64 = rawB64.includes(",") ? rawB64.split(",").pop() : rawB64;
      const buf = Buffer.from(cleanB64, "base64");
      if (buf.length === 0 || buf.length > 6 * 1024 * 1024) {
        return json({ error: "Media file must be under 6 MB." }, 400);
      }
      const mediaId = crypto.randomBytes(12).toString("hex");
      await mediaStore.set(`img:${mediaId}`, buf, {
        metadata: { contentType, uploadedBy: claims.sub },
      });
      return json({
        ok: true,
        id: mediaId,
        url: `${url.origin}/api/media/${mediaId}`,
      }, 201);
    }

    const mediaMatch = path.match(/^\/api\/media\/([a-zA-Z0-9_-]+)$/);
    if (mediaMatch && (req.method === "GET" || req.method === "HEAD")) {
      const mediaId = mediaMatch[1];
      const entry = await mediaStore.getWithMetadata(`img:${mediaId}`, {
        type: "arrayBuffer",
      });
      if (!entry || !entry.data) {
        return new Response("Not found", { status: 404, headers: CORS_HEADERS });
      }
      const contentType = entry.metadata?.contentType || "image/jpeg";
      const total = entry.data.byteLength;
      const rangeHeader = req.headers.get("range");
      if (rangeHeader && rangeHeader.startsWith("bytes=")) {
        const [startStr, endStr] = rangeHeader.replace("bytes=", "").split("-");
        const start = Math.max(0, parseInt(startStr, 10) || 0);
        const end = endStr ? Math.min(total - 1, parseInt(endStr, 10)) : total - 1;
        if (start >= total || end < start) {
          return new Response(null, {
            status: 416,
            headers: {
              "Content-Range": `bytes */${total}`,
              "Access-Control-Allow-Origin": "*",
            },
          });
        }
        const chunk = entry.data.slice(start, end + 1);
        return new Response(req.method === "HEAD" ? null : chunk, {
          status: 206,
          headers: {
            "Content-Type": contentType,
            "Content-Length": String(chunk.byteLength),
            "Content-Range": `bytes ${start}-${end}/${total}`,
            "Accept-Ranges": "bytes",
            "Cache-Control": "public, max-age=31536000, immutable",
            "Access-Control-Allow-Origin": "*",
          },
        });
      }
      return new Response(req.method === "HEAD" ? null : entry.data, {
        status: 200,
        headers: {
          "Content-Type": contentType,
          "Content-Length": String(total),
          "Accept-Ranges": "bytes",
          "Cache-Control": "public, max-age=31536000, immutable",
          "Access-Control-Allow-Origin": "*",
        },
      });
    }

    // -----------------------------------------------------------------------
    // Authentication (Email + Password & 6-digit OTP)
    // -----------------------------------------------------------------------
    if (path === "/api/auth/continue" && req.method === "POST") {
      const body = await req.json();
      const email = normalizeEmail(body.email);
      const password = String(body.password || "");
      const displayName = String(body.name || "").trim().slice(0, 80);
      if (!isValidEmail(email)) return json({ error: "Enter a valid email address." }, 400);
      if (password.length < 6) {
        return json({ error: "Password must be at least 6 characters." }, 400);
      }

      const existing = await usersStore.get(`email:${email}`, { type: "json" });
      if (existing) {
        if (!verifyPassword(password, existing.passwordHash)) {
          return json({ error: "Incorrect password for this account." }, 401);
        }
        if (displayName && !existing.name) {
          existing.name = displayName;
          await usersStore.setJSON(`email:${email}`, existing);
        }
        await recordUserInIndex(usersStore, existing);
        const token = signToken({ sub: existing.id, email: existing.email });
        return json({
          token,
          isNewUser: false,
          user: { id: existing.id, email: existing.email, name: existing.name || "", createdAt: existing.createdAt },
        });
      }

      const user = {
        id: crypto.randomUUID(),
        email,
        name: displayName,
        passwordHash: hashPassword(password),
        createdAt: new Date().toISOString(),
      };
      await usersStore.setJSON(`email:${email}`, user);
      await recordUserInIndex(usersStore, user);

      const token = signToken({ sub: user.id, email: user.email });
      return json({
        token,
        isNewUser: true,
        user: { id: user.id, email: user.email, name: user.name || "", createdAt: user.createdAt },
      }, 201);
    }

    if (path === "/api/auth/signup" && req.method === "POST") {
      const body = await req.json();
      const email = normalizeEmail(body.email);
      const password = String(body.password || "");
      const displayName = String(body.name || "").trim().slice(0, 80);
      if (!isValidEmail(email)) return json({ error: "Enter a valid email address." }, 400);
      if (password.length < 6) {
        return json({ error: "Password must be at least 6 characters." }, 400);
      }

      const existing = await usersStore.get(`email:${email}`, { type: "json" });
      if (existing) {
        if (verifyPassword(password, existing.passwordHash)) {
          if (displayName && !existing.name) {
            existing.name = displayName;
            await usersStore.setJSON(`email:${email}`, existing);
          }
          await recordUserInIndex(usersStore, existing);
          const token = signToken({ sub: existing.id, email: existing.email });
          return json({
            token,
            isNewUser: false,
            user: { id: existing.id, email: existing.email, name: existing.name || "", createdAt: existing.createdAt },
          });
        }
        return json({ error: "Incorrect password for this account." }, 401);
      }

      const user = {
        id: crypto.randomUUID(),
        email,
        name: displayName,
        passwordHash: hashPassword(password),
        createdAt: new Date().toISOString(),
      };
      await usersStore.setJSON(`email:${email}`, user);
      await recordUserInIndex(usersStore, user);

      const token = signToken({ sub: user.id, email: user.email });
      return json({
        token,
        isNewUser: true,
        user: { id: user.id, email: user.email, name: user.name || "", createdAt: user.createdAt },
      }, 201);
    }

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
        user: { id: user.id, email: user.email, name: user.name || "", createdAt: user.createdAt },
      });
    }

    if (path === "/api/auth/otp/request" && req.method === "POST") {
      const body = await req.json();
      const email = normalizeEmail(body.email);
      if (!isValidEmail(email)) return json({ error: "Enter a valid email address." }, 400);
      if (!getEnv("RESEND_API_KEY")) {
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

    if (path === "/api/auth/me" && req.method === "GET") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      return json({ id: claims.sub, email: claims.email });
    }

    // -----------------------------------------------------------------------
    // Two-Way Lossless Sync (Android <-> Web <-> iOS PWA) + Shared Spaces
    // -----------------------------------------------------------------------
    if (path === "/api/sync") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      const key = `user:${claims.sub}`;

      if (req.method === "GET") {
        const existing = await dataStore.get(key, { type: "json" });
        const sharedSpaces = await listFilteredSpacesForUser(sharedStore, claims.sub);
        return json({ ok: true, data: existing || null, sharedSpaces });
      }

      if (req.method === "POST") {
        const incoming = await req.json();
        const existing = await dataStore.get(key, { type: "json" });
        const merged = mergeSyncData(existing, incoming);
        await dataStore.setJSON(key, merged);
        await syncOwnerSharedSpacesFromPersonalData(sharedStore, claims.sub, claims.email, merged);
        const sharedSpaces = await listFilteredSpacesForUser(sharedStore, claims.sub);
        return json({ ok: true, data: merged, sharedSpaces });
      }
    }

    // -----------------------------------------------------------------------
    // Shared Invitation-Based Chats API (v5.0.0 — One-Time Selective Links)
    // -----------------------------------------------------------------------

    // 1. Admin creates a ONE-TIME invitation link with selected bottlenecks
    if (path === "/api/shared/invite" && req.method === "POST") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Sign in to create an invite link." }, 401);

      const body = await req.json();
      const habitId = String(body.habitId || "").trim();
      const chatName = String(body.chatName || "Shared Chat").trim();
      const chatPurpose = String(body.chatPurpose || "").trim();
      const calendarColorId = String(body.calendarColorId || "9").trim();
      const selectedIds = Array.isArray(body.bottleneckIds)
        ? Array.from(new Set(body.bottleneckIds.map((x) => String(x).trim()).filter(Boolean)))
        : [];
      const incomingBns = Array.isArray(body.bottlenecks) ? body.bottlenecks : [];

      if (!habitId) return json({ error: "habitId is required." }, 400);
      if (selectedIds.length === 0) {
        return json({ error: "Select at least one bottleneck to share." }, 400);
      }

      // Deterministic space ID per (ownerUserId, habitId) so multiple one-time
      // links for Person X and Person Y belong to the exact same shared chat!
      const spaceId = `sp_${crypto
        .createHash("sha256")
        .update(`${claims.sub}:${habitId}`)
        .digest("hex")
        .slice(0, 16)}`;

      const existingSpace = await sharedStore.get(`space:${spaceId}`, { type: "json" });
      const now = Date.now();
      const space = existingSpace || {
        id: spaceId,
        ownerUserId: claims.sub,
        ownerEmail: claims.email,
        ownerHabitId: habitId,
        chatName,
        chatPurpose,
        calendarColorId,
        createdAtMs: now,
        updatedAtMs: now,
        members: [
          {
            userId: claims.sub,
            email: claims.email,
            role: "admin",
            joinedAtMs: now,
            allowedBottleneckIds: ["*"],
          },
        ],
        bottlenecks: {},
      };

      if (space.ownerUserId !== claims.sub) {
        return json({ error: "Only the chat admin can create invite links." }, 403);
      }

      space.chatName = chatName;
      space.chatPurpose = chatPurpose;
      space.calendarColorId = calendarColorId;
      space.bottlenecks = space.bottlenecks || {};

      for (const rawBn of incomingBns) {
        if (!rawBn || !rawBn.id) continue;
        const bnId = String(rawBn.id);
        space.bottlenecks[bnId] = mergeBottleneckPieces(
          space.bottlenecks[bnId] || null,
          { ...rawBn, habitId },
          claims.email
        );
      }

      const validSelectedIds = selectedIds.filter((id) => Boolean(space.bottlenecks[id]));
      if (validSelectedIds.length === 0) {
        return json({ error: "Selected bottlenecks were not included in request." }, 400);
      }

      space.updatedAtMs = now;
      await sharedStore.setJSON(`space:${spaceId}`, space);
      await addUserSpaceId(sharedStore, claims.sub, spaceId);

      // Generate cryptographically random ONE-TIME invite token
      const token = `z5_${crypto.randomBytes(12).toString("base64url")}`;
      const invite = {
        token,
        spaceId,
        chatName: space.chatName,
        ownerUserId: claims.sub,
        ownerEmail: claims.email,
        bottleneckIds: validSelectedIds,
        bottleneckCount: validSelectedIds.length,
        createdAtMs: now,
        usedAtMs: null,
        usedByUserId: null,
        usedByEmail: null,
      };
      await sharedStore.setJSON(`invite:${token}`, invite);

      return json({
        ok: true,
        spaceId,
        token,
        inviteUrl: `${url.origin}/?invite=${token}`,
        bottleneckCount: validSelectedIds.length,
        space: filterSpaceForUser(space, claims.sub),
      }, 201);
    }

    // 2. Preview a one-time invitation link (no private bottleneck contents leaked)
    const invitePreviewMatch = path.match(/^\/api\/shared\/invite\/([a-zA-Z0-9_-]+)$/);
    if (invitePreviewMatch && req.method === "GET") {
      const token = invitePreviewMatch[1];
      const inv = await sharedStore.get(`invite:${token}`, { type: "json" });
      if (!inv) {
        return json({ ok: false, error: "Invitation link not found or expired." }, 404);
      }
      if (inv.usedAtMs) {
        return json({
          ok: false,
          used: true,
          chatName: inv.chatName,
          error: "This one-time invitation link has already been used.",
        }, 410);
      }
      return json({
        ok: true,
        used: false,
        token: inv.token,
        spaceId: inv.spaceId,
        chatName: inv.chatName,
        ownerEmail: inv.ownerEmail,
        bottleneckCount: inv.bottleneckCount || (inv.bottleneckIds || []).length,
      });
    }

    // 3. Accept (redeem) a ONE-TIME invitation link
    const inviteAcceptMatch = path.match(/^\/api\/shared\/invite\/([a-zA-Z0-9_-]+)\/accept$/);
    if (inviteAcceptMatch && req.method === "POST") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Sign in to join this shared chat." }, 401);

      const token = inviteAcceptMatch[1];
      const inv = await sharedStore.get(`invite:${token}`, { type: "json" });
      if (!inv) {
        return json({ error: "Invitation link not found." }, 404);
      }
      if (inv.usedAtMs) {
        if (inv.usedByUserId === claims.sub) {
          const sp = await sharedStore.get(`space:${inv.spaceId}`, { type: "json" });
          return json({
            ok: true,
            alreadyJoined: true,
            space: filterSpaceForUser(sp, claims.sub),
          });
        }
        return json({
          error: "This one-time invitation link has already been used.",
        }, 410);
      }
      if (inv.ownerUserId === claims.sub) {
        return json({ error: "You are already the admin of this chat." }, 400);
      }

      const space = await sharedStore.get(`space:${inv.spaceId}`, { type: "json" });
      if (!space) {
        return json({ error: "This shared chat no longer exists." }, 404);
      }

      const now = Date.now();
      // Mark one-time invite as consumed immediately
      inv.usedAtMs = now;
      inv.usedByUserId = claims.sub;
      inv.usedByEmail = claims.email;
      await sharedStore.setJSON(`invite:${token}`, inv);

      // Add member (or union their allowed bottlenecks if re-invited with additional ones)
      space.members = Array.isArray(space.members) ? space.members : [];
      const existingMember = space.members.find((m) => m.userId === claims.sub);
      if (existingMember) {
        existingMember.allowedBottleneckIds = Array.from(
          new Set([
            ...(existingMember.allowedBottleneckIds || []),
            ...(inv.bottleneckIds || []),
          ])
        );
      } else {
        space.members.push({
          userId: claims.sub,
          email: claims.email,
          role: "member",
          joinedAtMs: now,
          allowedBottleneckIds: [...(inv.bottleneckIds || [])],
        });
      }
      space.updatedAtMs = now;
      await sharedStore.setJSON(`space:${space.id}`, space);
      await addUserSpaceId(sharedStore, claims.sub, space.id);

      return json({
        ok: true,
        space: filterSpaceForUser(space, claims.sub),
      });
    }

    // 4. List all shared spaces for the signed-in user (server-filtered)
    if (path === "/api/shared/spaces" && req.method === "GET") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      const spaces = await listFilteredSpacesForUser(sharedStore, claims.sub);
      return json({ ok: true, spaces });
    }

    // 4b. Fetch a single shared space for fast real-time collab polling
    const singleSpaceMatch = path.match(/^\/api\/shared\/spaces\/([a-zA-Z0-9_-]+)$/);
    if (singleSpaceMatch && req.method === "GET") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      const space = await sharedStore.get(`space:${singleSpaceMatch[1]}`, { type: "json" });
      if (!space) return json({ error: "Shared chat not found." }, 404);
      const filtered = filterSpaceForUser(space, claims.sub);
      if (!filtered) return json({ error: "Forbidden" }, 403);
      return json({ ok: true, space: filtered });
    }

    // 5. Piece-level update/create/delete a bottleneck in a shared space
    const bnMatch = path.match(/^\/api\/shared\/spaces\/([a-zA-Z0-9_-]+)\/bottlenecks\/([a-zA-Z0-9_-]+)$/);
    if (bnMatch) {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      const [, spaceId, bnId] = bnMatch;
      const space = await sharedStore.get(`space:${spaceId}`, { type: "json" });
      if (!space) return json({ error: "Shared chat not found." }, 404);

      const member = (space.members || []).find((m) => m.userId === claims.sub);
      if (!member) return json({ error: "You do not have access to this shared chat." }, 403);
      const isAdmin = space.ownerUserId === claims.sub || member.role === "admin";
      space.bottlenecks = space.bottlenecks || {};

      if (req.method === "DELETE") {
        if (!isAdmin) {
          return json({ error: "Only the chat admin can delete bottlenecks." }, 403);
        }
        delete space.bottlenecks[bnId];
        for (const m of space.members || []) {
          if (Array.isArray(m.allowedBottleneckIds)) {
            m.allowedBottleneckIds = m.allowedBottleneckIds.filter((id) => id !== bnId);
          }
        }
        space.updatedAtMs = Date.now();
        await sharedStore.setJSON(`space:${spaceId}`, space);
        return json({ ok: true, space: filterSpaceForUser(space, claims.sub) });
      }

      if (req.method === "POST") {
        const body = await req.json();
        const existing = space.bottlenecks[bnId] || null;
        if (!existing && !isAdmin) {
          return json({ error: "Only the chat admin can add new bottlenecks." }, 403);
        }
        if (!isAdmin) {
          const allowed = new Set(member.allowedBottleneckIds || []);
          if (!allowed.has(bnId)) {
            return json({ error: "You do not have access to this bottleneck." }, 403);
          }
          if (body.isArchived !== undefined && Boolean(body.isArchived) !== Boolean(existing?.isArchived)) {
            return json({ error: "Only the chat admin can archive bottlenecks." }, 403);
          }
        }

        const mergedBn = mergeBottleneckPieces(
          existing,
          { ...body, id: bnId, habitId: space.ownerHabitId },
          claims.email
        );
        space.bottlenecks[bnId] = mergedBn;
        space.updatedAtMs = Date.now();
        await sharedStore.setJSON(`space:${spaceId}`, space);

        // Also mirror into admin's personal cloud backup so admin's devices see member edits!
        const ownerData = await dataStore.get(`user:${space.ownerUserId}`, { type: "json" });
        if (ownerData && Array.isArray(ownerData.bottlenecks)) {
          const idx = ownerData.bottlenecks.findIndex((b) => b.id === bnId);
          if (idx >= 0) {
            ownerData.bottlenecks[idx] = mergeBottleneckPieces(
              ownerData.bottlenecks[idx],
              mergedBn,
              claims.email
            );
          } else {
            ownerData.bottlenecks.push(mergedBn);
          }
          ownerData.updatedAtMs = Date.now();
          await dataStore.setJSON(`user:${space.ownerUserId}`, ownerData);
        }

        return json({
          ok: true,
          bottleneck: mergedBn,
          space: filterSpaceForUser(space, claims.sub),
        });
      }
    }

    // 6. Admin edits a member's allowed bottlenecks or removes the member
    const memberMatch = path.match(/^\/api\/shared\/spaces\/([a-zA-Z0-9_-]+)\/members\/([a-zA-Z0-9_-]+)$/);
    if (memberMatch && req.method === "POST") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      const [, spaceId, targetUserId] = memberMatch;
      const space = await sharedStore.get(`space:${spaceId}`, { type: "json" });
      if (!space) return json({ error: "Shared chat not found." }, 404);
      if (space.ownerUserId !== claims.sub) {
        return json({ error: "Only the chat admin can manage member access." }, 403);
      }
      if (targetUserId === claims.sub) {
        return json({ error: "Admin permissions cannot be removed." }, 400);
      }

      const body = await req.json();
      if (body.remove === true) {
        space.members = (space.members || []).filter((m) => m.userId !== targetUserId);
        space.updatedAtMs = Date.now();
        await sharedStore.setJSON(`space:${spaceId}`, space);
        await removeUserSpaceId(sharedStore, targetUserId, spaceId);
        return json({ ok: true, space: filterSpaceForUser(space, claims.sub) });
      }

      const nextAllowed = Array.isArray(body.allowedBottleneckIds)
        ? Array.from(new Set(body.allowedBottleneckIds.map((x) => String(x).trim()).filter(Boolean)))
        : null;
      if (!nextAllowed) {
        return json({ error: "allowedBottleneckIds array is required." }, 400);
      }

      const target = (space.members || []).find((m) => m.userId === targetUserId);
      if (!target) return json({ error: "Member not found." }, 404);
      target.allowedBottleneckIds = nextAllowed;
      space.updatedAtMs = Date.now();
      await sharedStore.setJSON(`space:${spaceId}`, space);
      return json({ ok: true, space: filterSpaceForUser(space, claims.sub) });
    }

    // 7. Member leaves a shared chat
    const leaveMatch = path.match(/^\/api\/shared\/spaces\/([a-zA-Z0-9_-]+)\/leave$/);
    if (leaveMatch && req.method === "POST") {
      const claims = getAuthUser(req);
      if (!claims) return json({ error: "Unauthorized" }, 401);
      const spaceId = leaveMatch[1];
      const space = await sharedStore.get(`space:${spaceId}`, { type: "json" });
      if (!space) return json({ ok: true });
      if (space.ownerUserId === claims.sub) {
        return json({ error: "Admin cannot leave their own chat." }, 400);
      }
      space.members = (space.members || []).filter((m) => m.userId !== claims.sub);
      space.updatedAtMs = Date.now();
      await sharedStore.setJSON(`space:${spaceId}`, space);
      await removeUserSpaceId(sharedStore, claims.sub, spaceId);
      return json({ ok: true });
    }

    // -----------------------------------------------------------------------
    // Direct Feedback
    // -----------------------------------------------------------------------
    if (path === "/api/feedback" && req.method === "POST") {
      const body = await req.json();
      const message = String(body.message || "").trim();
      if (!message) return json({ error: "Please write a message first." }, 400);

      const claims = getAuthUser(req);
      const email = normalizeEmail(body.email || claims?.email || "");
      const category = String(body.category || "General").trim();
      const appVersion = String(body.appVersion || "5.0.0").trim();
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
        // Non-fatal
      }

      const targetEmail = getEnv("ZEN_FEEDBACK_EMAIL", "satyamp7092@gmail.com");
      await sendResendEmail({
        to: targetEmail,
        replyTo: isValidEmail(email) ? email : undefined,
        subject: `[Zen ${appVersion} · ${platform}] ${category} feedback`,
        text: `From: ${item.email}\nCategory: ${category}\nPlatform: ${platform} (${appVersion})\nTime: ${item.createdAt}\n\n${message}`,
      });

      return json({ ok: true, id: item.id }, 201);
    }

    // Admin endpoints
    if (path === "/api/admin/users" || path === "/api/admin/feedback") {
      const providedKey =
        req.headers.get("x-admin-key") || url.searchParams.get("key") || "";
      const expectedKey = getEnv("ZEN_ADMIN_KEY");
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
