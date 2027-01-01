(() => {
  const STORAGE_KEY = "zen_web_state_v1";
  const AUTH_KEY = "zen_web_auth_v1";
  const THEME_KEY = "zen_web_theme_v1";
  const TEXT_SCALE_KEY = "zen_web_text_scale_v1";
  const WRAPPED_VIEWED_KEY = "zen_web_last_wrapped_week_v1";

  function applyTextScale(scale) {
    const clamped = Math.min(1.3, Math.max(0.85, Number(scale) || 1));
    document.documentElement.style.setProperty("--text-scale", String(clamped));
    document.documentElement.style.zoom = clamped === 1 ? "" : String(clamped);
    try { localStorage.setItem(TEXT_SCALE_KEY, clamped.toFixed(2)); } catch {}
    return clamped;
  }
  applyTextScale(parseFloat(localStorage.getItem(TEXT_SCALE_KEY) || "1") || 1);

  function renderFormattedInline(raw) {
    return esc(String(raw || ""))
      .replace(/\*([^\s*](?:[^*\n]*?[^\s*])?)\*/g, "<strong>$1</strong>")
      .replace(/_([^\s_](?:[^_\n]*?[^\s_])?)_/g, "<em>$1</em>")
      .replace(/~([^\s~](?:[^~\n]*?[^\s~])?)~/g, "<s>$1</s>")
      .replace(/`([^`\n]+)`/g, "<code>$1</code>");
  }
  const KEEP_GOING_MS = 2 * 60 * 1000;
  const APK_DOWNLOAD_URL = "https://github.com/etreks/Zen-habit-/releases/latest/download/Zen.apk";
  const GITHUB_RELEASES_URL = "https://github.com/etreks/Zen-habit-/releases/latest";

  function isAndroidBrowser() {
    const standalone = window.matchMedia?.("(display-mode: standalone)")?.matches || navigator.standalone;
    return /Android/i.test(navigator.userAgent || "") && !standalone;
  }

  function buildAndroidAppIntentUrl(inviteToken = "") {
    const fallback = new URL(window.location.href);
    fallback.searchParams.set("web", "1");
    if (inviteToken) {
      fallback.searchParams.set("invite", inviteToken);
      return `intent://invite/${encodeURIComponent(inviteToken)}#Intent;scheme=zen;action=android.intent.action.VIEW;category=android.intent.category.BROWSABLE;S.browser_fallback_url=${encodeURIComponent(fallback.toString())};end`;
    }
    return `intent://open#Intent;scheme=zen;action=android.intent.action.VIEW;category=android.intent.category.BROWSABLE;S.browser_fallback_url=${encodeURIComponent(fallback.toString())};end`;
  }

  let androidBannerDismissed = false;
  let activeIncomingInviteToken = "";

  // Curated 24-color Zen palette (exact 1:1 match with Flutter mobile calendar_colors.dart)
  const CALENDAR_COLORS = [
    { id: "12", name: "Berry", hex: "#C94A74" },
    { id: "13", name: "Rose", hex: "#EF527C" },
    { id: "4", name: "Flamingo", hex: "#F99289" },
    { id: "11", name: "Tomato", hex: "#F24A2A" },
    { id: "6", name: "Tangerine", hex: "#FA7242" },
    { id: "14", name: "Pumpkin", hex: "#FB8534" },
    { id: "15", name: "Marigold", hex: "#FBA536" },
    { id: "16", name: "Mango", hex: "#FBCB49" },
    { id: "5", name: "Banana", hex: "#EFCF5C" },
    { id: "17", name: "Citron", hex: "#CED453" },
    { id: "18", name: "Pistachio", hex: "#8CC25E" },
    { id: "10", name: "Basil", hex: "#2D9861" },
    { id: "2", name: "Sage", hex: "#42C58F" },
    { id: "19", name: "Peacock", hex: "#25AC9A" },
    { id: "7", name: "Sky", hex: "#64ADE6" },
    { id: "20", name: "Cobalt", hex: "#789AF0" },
    { id: "1", name: "Lavender", hex: "#929ACE" },
    { id: "9", name: "Blueberry", hex: "#6B6EB5" },
    { id: "21", name: "Wisteria", hex: "#BDAFDB" },
    { id: "22", name: "Amethyst", hex: "#AA85B4" },
    { id: "3", name: "Grape", hex: "#9D59AF" },
    { id: "23", name: "Cocoa", hex: "#8F7166" },
    { id: "8", name: "Graphite", hex: "#7B7B7B" },
    { id: "24", name: "Birch", hex: "#B5AC9E" }
  ];

  const FLEX_PRESETS = [10, 20, 30, 40, -1];
  const DEEP_PRESETS = [25, 45, 60, 90, -1];

  const DEFAULT_HABITS = [
    { id: "deep_work", name: "Deep Work", type: "timed", purpose: "Focus in deliberate blocks without distraction.", goal: 60, goalUnit: "min", defaultSessionTitle: "Deep Work", calendarColorId: "9", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 1, createdAt: 1, isArchived: false },
    { id: "workout", name: "Workout", type: "timed", purpose: "Show up daily and move with intention.", goal: 60, goalUnit: "min", defaultSessionTitle: "Workout", calendarColorId: "10", presetsJson: JSON.stringify([15, 30, 45, 60, -1]), sortOrder: 2, createdAt: 1, isArchived: false },
    { id: "build", name: "Build", type: "timed", purpose: "Create, design, and make things worth being proud of.", goal: 60, goalUnit: "min", defaultSessionTitle: "Build", calendarColorId: "3", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 3, createdAt: 1, isArchived: false },
    { id: "reading", name: "Reading", type: "timed", purpose: "Read steadily every day at a calm pace.", goal: 30, goalUnit: "min", defaultSessionTitle: "Reading", calendarColorId: "5", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 4, createdAt: 1, isArchived: false }
  ];

  const STARTER_HABIT_IDS = new Set(["deep_work", "workout", "build", "reading"]);

  const colorById = (id) => CALENDAR_COLORS.find((c) => c.id === String(id)) || CALENDAR_COLORS[14];
  const uid = (prefix = "id") => `${prefix}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 8)}`;

  function hexToRgb(hex) {
    const clean = String(hex || "#64ADE6").replace("#", "");
    const n = parseInt(clean.length === 3 ? clean.split("").map((c) => c + c).join("") : clean, 16);
    return { r: (n >> 16) & 255, g: (n >> 8) & 255, b: n & 255 };
  }

  function luminance(hex) {
    const { r, g, b } = hexToRgb(hex);
    const toLin = (c) => {
      const s = c / 255;
      return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
    };
    return 0.2126 * toLin(r) + 0.7152 * toLin(g) + 0.0722 * toLin(b);
  }

  function mixHex(hex, targetRgb, t) {
    const { r, g, b } = hexToRgb(hex);
    const nr = Math.round(r + (targetRgb.r - r) * t);
    const ng = Math.round(g + (targetRgb.g - g) * t);
    const nb = Math.round(b + (targetRgb.b - b) * t);
    return `rgb(${nr},${ng},${nb})`;
  }

  function frostedGradient(hex, useDarkInk) {
    const top = mixHex(hex, { r: 255, g: 255, b: 255 }, useDarkInk ? 0.05 : 0.065);
    const bottom = mixHex(hex, { r: 0, g: 0, b: 0 }, 0.14);
    return `linear-gradient(145deg, ${top} 0%, ${hex} 44%, ${bottom} 100%)`;
  }

  function localDateKey(d = new Date()) {
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, "0");
    const day = String(d.getDate()).padStart(2, "0");
    return `${y}-${m}-${day}`;
  }

  function daysUntilDateKey(dateKey) {
    try {
      const [y, m, d] = String(dateKey || "").split("-").map(Number);
      if (!y || !m || !d) return 9999;
      const now = new Date();
      const todayUtc = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
      const dueUtc = Date.UTC(y, m - 1, d);
      return Math.round((dueUtc - todayUtc) / 86400000);
    } catch {
      return 9999;
    }
  }

  function formatDaysLabel(days) {
    if (days < 0) return `Overdue ${Math.abs(days)}d`;
    if (days === 0) return "Today";
    if (days === 1) return "Tomorrow";
    return `${days}d`;
  }

  function formatDateShort(dateKey) {
    const parts = String(dateKey || "").split("-").map(Number);
    if (parts.length !== 3) return dateKey || "";
    const dt = new Date(parts[0], parts[1] - 1, parts[2]);
    return dt.toLocaleDateString([], { month: "short", day: "numeric" });
  }

  function formatHHMM(minutes) {
    const safe = Math.max(0, Math.round(minutes || 0));
    const h = String(Math.floor(safe / 60)).padStart(2, "0");
    const m = String(safe % 60).padStart(2, "0");
    return `${h}:${m} hr`;
  }

  function formatCompact(minutes) {
    const safe = Math.max(0, Math.round(minutes || 0));
    if (safe <= 0) return "0m";
    if (safe >= 60) {
      const h = Math.floor(safe / 60);
      const m = safe % 60;
      return m === 0 ? `${h}h` : `${h}h ${m}m`;
    }
    return `${safe}m`;
  }

  function toIntHours(mins) {
    if (!mins || mins <= 0) return 0;
    return Math.max(1, Math.round(mins / 60));
  }

  function parsePresets(json) {
    try {
      const arr = JSON.parse(json);
      return Array.isArray(arr) && arr.length ? arr : FLEX_PRESETS;
    } catch {
      return FLEX_PRESETS;
    }
  }

  function esc(str) {
    return String(str ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  function extractInviteToken(raw) {
    const trimmed = String(raw || "").trim();
    if (!trimmed) return "";
    try {
      const u = new URL(trimmed);
      const q = u.searchParams.get("invite");
      if (q) return q.trim();
    } catch {}
    const m = trimmed.match(/z5_[A-Za-z0-9_-]+/);
    return m ? m[0] : trimmed;
  }

  function weekKeysFor(ref = new Date()) {
    const d = new Date(ref.getFullYear(), ref.getMonth(), ref.getDate());
    const day = (d.getDay() + 6) % 7;
    d.setDate(d.getDate() - day);
    const keys = [];
    for (let i = 0; i < 7; i++) {
      const x = new Date(d.getFullYear(), d.getMonth(), d.getDate() + i);
      keys.push(localDateKey(x));
    }
    return keys;
  }

  function latestCompletedWeekKeys(now = new Date()) {
    const isSundayEvening = now.getDay() === 0 && now.getHours() >= 20;
    if (isSundayEvening) return weekKeysFor(now);
    const prev = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 7);
    return weekKeysFor(prev);
  }

  function playSubtleChime() {
    try {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (!AudioCtx) return;
      const ctx = new AudioCtx();
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = "sine";
      osc.frequency.setValueAtTime(528, ctx.currentTime);
      gain.gain.setValueAtTime(0.001, ctx.currentTime);
      gain.gain.exponentialRampToValueAtTime(0.14, ctx.currentTime + 0.04);
      gain.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + 0.7);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start();
      osc.stop(ctx.currentTime + 0.75);
    } catch {}
  }

  function createFreshState() {
    return {
      ownerUserId: null,
      updatedAtMs: Date.now(),
      deletedHabitIds: [],
      deletedBottleneckIds: [],
      deletedSessionIds: [],
      habits: DEFAULT_HABITS.map((h) => ({ ...h })),
      sessions: [],
      sessionBlocks: [],
      bottlenecks: [],
      sessionBottlenecks: {},
      sessionBottleneckNotes: {},
      lastBottlenecks: {},
      pinnedBottlenecks: {},
      obsessionHabitId: "",
      dailyZenTargetMinutes: 240,
      sharedLinks: {}
    };
  }

  function normalizeState(st) {
    const base = createFreshState();
    const s = st && typeof st === "object" ? st : {};
    return {
      ...base,
      ...s,
      deletedHabitIds: Array.isArray(s.deletedHabitIds) ? s.deletedHabitIds : [],
      deletedBottleneckIds: Array.isArray(s.deletedBottleneckIds) ? s.deletedBottleneckIds : [],
      deletedSessionIds: Array.isArray(s.deletedSessionIds) ? s.deletedSessionIds : [],
      habits: Array.isArray(s.habits) ? s.habits : base.habits,
      sessions: Array.isArray(s.sessions) ? s.sessions : [],
      sessionBlocks: Array.isArray(s.sessionBlocks) ? s.sessionBlocks : [],
      bottlenecks: Array.isArray(s.bottlenecks) ? s.bottlenecks : [],
      sessionBottlenecks: s.sessionBottlenecks || {},
      sessionBottleneckNotes: s.sessionBottleneckNotes || {},
      lastBottlenecks: s.lastBottlenecks || {},
      pinnedBottlenecks: s.pinnedBottlenecks || {},
      obsessionHabitId: s.obsessionHabitId || "",
      dailyZenTargetMinutes: typeof s.dailyZenTargetMinutes === "number" ? s.dailyZenTargetMinutes : 240,
      sharedLinks: s.sharedLinks && typeof s.sharedLinks === "object" ? s.sharedLinks : {}
    };
  }

  function isUntouchedStarterState(st) {
    if (!st) return true;
    if ((st.sessions || []).length > 0) return false;
    if ((st.bottlenecks || []).length > 0) return false;
    if ((st.deletedHabitIds || []).length > 0) return false;
    if ((st.deletedBottleneckIds || []).length > 0) return false;
    if (st.sharedLinks && Object.keys(st.sharedLinks).length > 0) return false;
    const habits = st.habits || [];
    if (habits.length === 0) return true;
    return habits.every((h) => STARTER_HABIT_IDS.has(h.id));
  }

  function loadState() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (parsed && Array.isArray(parsed.habits)) return normalizeState(parsed);
      }
    } catch {}
    return createFreshState();
  }

  function loadAuth() {
    try {
      const raw = localStorage.getItem(AUTH_KEY);
      return raw ? JSON.parse(raw) : null;
    } catch {
      return null;
    }
  }

  let state = loadState();
  let auth = loadAuth();
  let theme = localStorage.getItem(THEME_KEY) || "dark";
  let route = { name: "home" }; // home | chat | stats | settings | wrapped | archive
  let chatTab = "tracker"; // tracker | bottlenecks
  let selectedPresetByHabit = {};
  let expandedBnIds = new Set();
  let expandedSessionIds = new Set();
  let pendingScrollToToday = true;
  let lastScrolledChatId = null;
  let statsWeekOffset = 0;
  let posterDark = true;
  let syncing = false;
  let syncQueued = false;
  let localDirty = false;
  let lastSyncIso = null;
  let lastAutoSyncMs = 0;
  let lastActiveHabitId = state.habits[0]?.id || null;

  const isDesktop = () => window.innerWidth >= 860;

  function applyTheme() {
    document.documentElement.setAttribute("data-theme", theme);
    const meta = document.getElementById("meta-theme-color");
    if (meta) meta.setAttribute("content", theme === "dark" ? "#000000" : "#F7F7F5");
  }

  function saveState(shouldSync = true) {
    state.updatedAtMs = Date.now();
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    if (shouldSync) {
      localDirty = true;
      if (auth?.token) {
        syncWithServer({ showFeedback: false, forcePush: true });
      }
    }
  }

  function showToast(msg) {
    const root = document.getElementById("toast-root");
    root.innerHTML = `<div class="toast">${esc(msg)}</div>`;
    clearTimeout(showToast._t);
    showToast._t = setTimeout(() => {
      root.innerHTML = "";
    }, 2600);
  }

  function isBnActive(bn) {
    return bn && !bn.isOvercome && !bn.isArchived;
  }

  function getSharedLink(habitId) {
    return state.sharedLinks?.[habitId] || null;
  }

  function isMemberSharedChat(habitId) {
    const link = getSharedLink(habitId);
    return Boolean(link && link.role !== "admin");
  }

  /**
   * Reconciles server-filtered sharedSpaces into local web state:
   * - Admin spaces update member lists & piece-merged bottlenecks.
   * - Member spaces get their own local chat (personal tracker, goal, color)
   *   showing ONLY assigned bottlenecks; revoked bottlenecks are removed cleanly.
   */
  function reconcileSharedSpaces(spaces) {
    if (!Array.isArray(spaces)) return;
    state.sharedLinks = state.sharedLinks || {};
    const activeSpaceIds = new Set();

    for (const sp of spaces) {
      if (!sp || !sp.id) continue;
      activeSpaceIds.add(sp.id);

      if (sp.role === "admin") {
        const hid = sp.ownerHabitId;
        if (!state.habits.some((h) => h.id === hid)) continue;
        state.sharedLinks[hid] = {
          spaceId: sp.id,
          role: "admin",
          ownerUserId: sp.ownerUserId,
          ownerEmail: sp.ownerEmail,
          chatName: sp.chatName,
          members: sp.members || [],
          allowedBottleneckIds: sp.allowedBottleneckIds || [],
          updatedAtMs: sp.updatedAtMs || Date.now()
        };
        for (const sbn of sp.bottlenecks || []) {
          const idx = state.bottlenecks.findIndex((b) => b.id === sbn.id);
          if (idx >= 0) {
            if ((sbn.updatedAtMs || 0) >= (state.bottlenecks[idx].updatedAtMs || 0)) {
              state.bottlenecks[idx] = { ...sbn, habitId: hid };
            }
          } else {
            state.bottlenecks.push({ ...sbn, habitId: hid });
          }
        }
      } else {
        // Member space
        let localHabitId = Object.keys(state.sharedLinks).find(
          (hid) => state.sharedLinks[hid]?.spaceId === sp.id
        );
        if (!localHabitId) localHabitId = `shared_${sp.id}`;
        let existingHabit = state.habits.find((h) => h.id === localHabitId);
        if (!existingHabit) {
          const maxOrder = state.habits.reduce((m, h) => Math.max(m, h.sortOrder || 0), 0);
          existingHabit = {
            id: localHabitId,
            name: sp.chatName || "Shared Chat",
            type: "timed",
            purpose: sp.chatPurpose || "",
            goal: 60,
            goalUnit: "min",
            defaultSessionTitle: sp.chatName || "Shared Chat",
            calendarColorId: sp.calendarColorId || "9",
            presetsJson: JSON.stringify(FLEX_PRESETS),
            sortOrder: maxOrder + 1,
            createdAt: Date.now(),
            updatedAtMs: Date.now(),
            isArchived: false
          };
          state.habits.push(existingHabit);
        } else if (sp.chatName && existingHabit.name !== sp.chatName) {
          existingHabit.name = sp.chatName;
          existingHabit.defaultSessionTitle = sp.chatName;
        }

        state.sharedLinks[localHabitId] = {
          spaceId: sp.id,
          role: "member",
          ownerUserId: sp.ownerUserId,
          ownerEmail: sp.ownerEmail,
          chatName: sp.chatName,
          members: sp.members || [],
          allowedBottleneckIds: sp.allowedBottleneckIds || [],
          updatedAtMs: sp.updatedAtMs || Date.now()
        };

        const allowedSet = new Set((sp.bottlenecks || []).map((b) => b.id));
        state.bottlenecks = state.bottlenecks.filter(
          (b) => b.habitId !== localHabitId || allowedSet.has(b.id)
        );
        for (const sbn of sp.bottlenecks || []) {
          const mapped = { ...sbn, habitId: localHabitId };
          const idx = state.bottlenecks.findIndex((b) => b.id === mapped.id);
          if (idx >= 0) state.bottlenecks[idx] = mapped;
          else state.bottlenecks.push(mapped);
        }
      }
    }

    // Revoke any local member chats whose space is no longer accessible
    for (const [hid, link] of Object.entries({ ...state.sharedLinks })) {
      if (!activeSpaceIds.has(link.spaceId)) {
        if (link.role !== "admin") {
          state.bottlenecks = state.bottlenecks.filter((b) => b.habitId !== hid);
        }
        delete state.sharedLinks[hid];
      }
    }
  }

  function buildSyncPayloadForServer() {
    // Exclude member-role shared bottlenecks from personal backup bottlenecks array
    // so they always live cleanly inside their shared space.
    const filteredBottlenecks = (state.bottlenecks || []).filter(
      (b) => !isMemberSharedChat(b.habitId)
    );
    return {
      ...state,
      bottlenecks: filteredBottlenecks
    };
  }

  async function syncWithServer(opts = {}) {
    const showFeedback = typeof opts === "boolean" ? opts : Boolean(opts.showFeedback);
    const forcePullFirst = typeof opts === "object" && Boolean(opts.forcePullFirst);
    const forcePush = typeof opts === "object" && Boolean(opts.forcePush);

    if (!auth?.token) return;
    if (syncing) {
      syncQueued = true;
      return;
    }
    syncing = true;
    try {
      const userId = auth?.user?.id || null;
      const switchedAccount = Boolean(userId && state.ownerUserId && state.ownerUserId !== userId);
      const shouldPullOnly =
        forcePullFirst ||
        switchedAccount ||
        (!state.ownerUserId && isUntouchedStarterState(state)) ||
        (!localDirty && !forcePush);

      if (shouldPullOnly) {
        const pullRes = await fetch("/api/sync", {
          method: "GET",
          headers: { Authorization: `Bearer ${auth.token}` }
        });
        if (pullRes.status === 401) {
          auth = null;
          localStorage.removeItem(AUTH_KEY);
          if (showFeedback) showToast("Session expired — please sign in again.");
          render();
          return;
        }
        if (pullRes.ok) {
          const pullJson = await pullRes.json();
          const remote = pullJson?.data;
          const remoteSpaces = pullJson?.sharedSpaces || [];
          const hasRemoteData =
            remote &&
            ((remote.habits && remote.habits.length > 0) ||
              (remote.sessions && remote.sessions.length > 0) ||
              (remote.bottlenecks && remote.bottlenecks.length > 0));

          if (hasRemoteData || switchedAccount || remoteSpaces.length > 0) {
            const preservedLinks = switchedAccount ? {} : (state.sharedLinks || {});
            state = normalizeState(
              hasRemoteData
                ? { ...remote, ownerUserId: userId, sharedLinks: preservedLinks }
                : { ...createFreshState(), ownerUserId: userId, sharedLinks: preservedLinks }
            );
            reconcileSharedSpaces(remoteSpaces);
            localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
            localDirty = false;
            if (!state.habits.some((h) => h.id === lastActiveHabitId)) {
              lastActiveHabitId = state.habits[0]?.id || null;
            }
            lastSyncIso = new Date().toISOString();
            lastAutoSyncMs = Date.now();
            if (showFeedback) showToast("Synced with your Zen account.");
            render();
            return;
          }
        }
      }

      const res = await fetch("/api/sync", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${auth.token}`
        },
        body: JSON.stringify(buildSyncPayloadForServer())
      });
      if (res.status === 401) {
        auth = null;
        localStorage.removeItem(AUTH_KEY);
        if (showFeedback) showToast("Session expired — please sign in again.");
        render();
        return;
      }
      if (res.ok) {
        const json = await res.json();
        const preservedLinks = state.sharedLinks || {};
        if (json?.data) {
          state = normalizeState({ ...json.data, ownerUserId: userId, sharedLinks: preservedLinks });
        }
        if (Array.isArray(json?.sharedSpaces)) {
          reconcileSharedSpaces(json.sharedSpaces);
        }
        localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
        localDirty = false;
        if (!state.habits.some((h) => h.id === lastActiveHabitId)) {
          lastActiveHabitId = state.habits[0]?.id || null;
        }
        lastSyncIso = new Date().toISOString();
        lastAutoSyncMs = Date.now();
        if (showFeedback) showToast("Synced across your devices.");
        render();
      }
    } catch {
      if (showFeedback) showToast("Offline — changes saved locally.");
    } finally {
      syncing = false;
      if (syncQueued) {
        syncQueued = false;
        syncWithServer({ showFeedback: false, forcePush: localDirty });
      }
    }
  }

  async function pushSharedBottleneck(habitId, bn) {
    const link = getSharedLink(habitId);
    if (!link || !auth?.token) return;
    try {
      const res = await fetch(
        `/api/shared/spaces/${encodeURIComponent(link.spaceId)}/bottlenecks/${encodeURIComponent(bn.id)}`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${auth.token}`
          },
          body: JSON.stringify(bn)
        }
      );
      if (res.ok) {
        const data = await res.json();
        if (data?.bottleneck) {
          const idx = state.bottlenecks.findIndex((b) => b.id === bn.id);
          if (idx >= 0) state.bottlenecks[idx] = { ...data.bottleneck, habitId };
        }
        if (data?.space) reconcileSharedSpaces([data.space]);
        localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
        render();
      }
    } catch {}
  }

  async function uploadWebPhotoFile(file) {
    if (!auth?.token) {
      showToast("Sign in to upload synced photos.");
      return null;
    }
    const b64 = await new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(String(reader.result || ""));
      reader.onerror = reject;
      reader.readAsDataURL(file);
    });
    const res = await fetch("/api/media/upload", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${auth.token}`
      },
      body: JSON.stringify({ dataBase64: b64, contentType: file.type || "image/jpeg" })
    });
    const data = await res.json();
    if (!res.ok) throw new Error(data.error || "Upload failed");
    return data.url;
  }

  // Timer reconciliation
  function reconcileTimers() {
    const now = Date.now();
    let changed = false;
    for (const s of state.sessions) {
      if (s.status === "running" && !s.isStopwatch && s.activeBlockEndAt && now >= s.activeBlockEndAt) {
        const expiredKeep = now - s.activeBlockEndAt > KEEP_GOING_MS;
        s.status = expiredKeep ? "completed" : "awaiting_keep_going";
        s.endedAt = s.activeBlockEndAt;
        s.activeBlockEndAt = null;
        changed = true;
        playSubtleChime();
      } else if (s.status === "awaiting_keep_going" && s.endedAt && now - s.endedAt > KEEP_GOING_MS) {
        s.status = "completed";
        changed = true;
      }
    }
    if (changed) saveState(true);
    return changed;
  }

  function activeSessionFor(habitId) {
    return state.sessions.find(
      (s) => s.habitId === habitId && (s.status === "running" || s.status === "awaiting_keep_going")
    );
  }

  function bottlenecksFor(habitId) {
    return state.bottlenecks
      .filter((b) => b.habitId === habitId)
      .sort((a, b) => (b.createdAtMs || 0) - (a.createdAtMs || 0));
  }

  function bnMinutesForHabit(habitId) {
    const map = {};
    for (const s of state.sessions) {
      if (s.habitId !== habitId) continue;
      const bnId = state.sessionBottlenecks[s.id];
      if (!bnId) continue;
      map[bnId] = (map[bnId] || 0) + (s.totalMinutes || 0);
    }
    return map;
  }

  function hasUnreadWrapped() {
    const keys = latestCompletedWeekKeys();
    const set = new Set(keys);
    const hasData = state.sessions.some((s) => (s.totalMinutes || 0) > 0 && set.has(s.localDate));
    if (!hasData) return false;
    return localStorage.getItem(WRAPPED_VIEWED_KEY) !== keys[0];
  }

  // Session actions
  function startTimedSession(habit, presetMinutes) {
    if (activeSessionFor(habit.id)) return;
    const now = Date.now();
    const isStopwatch = presetMinutes === -1;
    const duration = isStopwatch ? 0 : presetMinutes;
    const bnId = state.lastBottlenecks[habit.id];
    const bn = bnId ? state.bottlenecks.find((b) => b.id === bnId && isBnActive(b)) : null;
    const title = bn ? bn.title : (habit.defaultSessionTitle || habit.name);
    const s = {
      id: uid("sess"),
      habitId: habit.id,
      title,
      startedAt: now,
      endedAt: null,
      activeBlockEndAt: isStopwatch ? null : now + duration * 60000,
      isStopwatch,
      status: "running",
      totalMinutes: duration,
      blockCount: 1,
      localDate: localDateKey(new Date(now))
    };
    state.sessions.push(s);
    state.sessionBottleneckNotes = state.sessionBottleneckNotes || {};
    if (bn) {
      state.sessionBottlenecks[s.id] = bn.id;
    }
    state.sessionBlocks.push({
      id: uid("blk"),
      sessionId: s.id,
      habitId: habit.id,
      blockIndex: 1,
      durationMinutes: duration,
      isStopwatch,
      startedAt: now,
      targetEndAt: isStopwatch ? now : now + duration * 60000,
      completedAt: null,
      localDate: s.localDate
    });
    pendingScrollToToday = true;
    saveState(true);
    render();
  }

  function finishStopwatch(session) {
    const now = Date.now();
    const elapsedMin = Math.max(1, Math.round((now - session.startedAt) / 60000));
    session.totalMinutes = elapsedMin;
    session.endedAt = now;
    session.status = "awaiting_keep_going";
    saveState(true);
    render();
  }

  function keepGoing(session, addMins) {
    const now = Date.now();
    session.isStopwatch = false;
    session.status = "running";
    session.endedAt = null;
    session.activeBlockEndAt = now + addMins * 60000;
    session.totalMinutes = (session.totalMinutes || 0) + addMins;
    session.blockCount = (session.blockCount || 1) + 1;
    state.sessionBottleneckNotes = state.sessionBottleneckNotes || {};
    state.sessionBlocks.push({
      id: uid("blk"),
      sessionId: session.id,
      habitId: session.habitId,
      blockIndex: session.blockCount,
      durationMinutes: addMins,
      isStopwatch: false,
      startedAt: now,
      targetEndAt: session.activeBlockEndAt,
      completedAt: null,
      localDate: session.localDate
    });
    saveState(true);
    render();
  }

  function closeSession(session) {
    session.status = "completed";
    session.endedAt = session.endedAt || Date.now();
    session.activeBlockEndAt = null;
    saveState(true);
    render();
  }

  function closeModal() {
    document.getElementById("modal-root").innerHTML = "";
  }

  // ---------------------------------------------------------------------------
  // Modals: Chat Editor, Bottleneck Editor, Shared Invites & Member Access
  // ---------------------------------------------------------------------------

  function openChatEditor(existing = null) {
    const isEdit = Boolean(existing);
    const isSharedMember = isEdit && isMemberSharedChat(existing.id);
    const occupied = new Set(
      state.habits.filter((h) => !existing || h.id !== existing.id).map((h) => String(h.calendarColorId))
    );
    let colorId = existing ? String(existing.calendarColorId) : (CALENDAR_COLORS.find((c) => !occupied.has(c.id))?.id || "7");
    let goal = existing ? existing.goal : 45;
    const existingPresets = existing ? parsePresets(existing.presetsJson) : FLEX_PRESETS;
    let style = existingPresets.includes(45) || existingPresets.includes(90) ? "deep" : "flexible";
    const goals = [15, 30, 45, 60, 90, 120];

    const renderSheet = () => {
      const root = document.getElementById("modal-root");
      const curName = root.querySelector("#ce-name")?.value ?? (existing?.name || "");
      const curBio = root.querySelector("#ce-bio")?.value ?? (existing?.purpose || "");
      root.innerHTML = `
        <div class="sheet-backdrop" id="sheet-bg">
          <div class="sheet" onclick="event.stopPropagation()">
            <div class="sheet-handle"></div>
            <div class="sheet-head">
              <div class="sheet-title">${isEdit ? "Edit chat" : "New chat"}</div>
              <button class="sheet-save" id="ce-save">${isEdit ? "Save" : "Create"}</button>
            </div>
            <div style="display:flex;align-items:center;gap:14px;">
              <div style="width:28px;height:28px;border-radius:50%;background:${frostedGradient(colorById(colorId).hex, luminance(colorById(colorId).hex) > 0.44)};flex-shrink:0;border:0.8px solid rgba(255,255,255,0.2);"></div>
              <input id="ce-name" class="input-borderless" ${isSharedMember ? "disabled" : ""} placeholder="Study, Running, Piano…" value="${esc(curName)}" />
            </div>
            ${isSharedMember ? `<div style="padding-left:42px;margin-top:4px;font-size:12px;color:var(--ink2);">Chat name is managed by the admin. You can customize your color &amp; daily goal.</div>` : ""}
            <div style="padding-left:42px;margin-top:10px;">
              <textarea id="ce-bio" class="bio-borderless" rows="2" placeholder="Add a short description or bio…">${esc(curBio)}</textarea>
            </div>
            <div class="hairline" style="margin:18px 0;"></div>
            <span class="field-label">Color</span>
            <div class="swatch-grid">
              ${CALENDAR_COLORS.map((c) => {
                const locked = occupied.has(c.id);
                return `
                  <button type="button" class="swatch ${c.id === colorId ? "selected" : ""}" ${locked ? "disabled style='opacity:0.22;cursor:not-allowed;'" : ""} data-cid="${c.id}" title="${esc(c.name)}">
                    <div class="swatch-inner" style="background:${frostedGradient(c.hex, luminance(c.hex) > 0.44)};"></div>
                  </button>
                `;
              }).join("")}
            </div>
            <span class="field-label" style="margin-top:20px;">Daily goal</span>
            <div class="preset-row">
              ${goals.map((g) => `<button type="button" class="preset-chip tabular ${goal === g ? "selected" : ""}" data-goal="${g}">${formatCompact(g)}</button>`).join("")}
            </div>
            <span class="field-label" style="margin-top:18px;">Timer blocks</span>
            <div style="display:flex;flex-direction:column;gap:8px;">
              <button type="button" class="m3-tile" data-style="flexible" style="border-radius:16px;border:1.5px solid ${style === "flexible" ? "var(--ink)" : "var(--border)"};">
                <div class="m3-tile-text">
                  <div class="m3-tile-title" style="font-size:14.5px;">Short blocks + Stopwatch</div>
                  <div class="m3-tile-sub">10m · 20m · 30m · 40m · Stopwatch</div>
                </div>
              </button>
              <button type="button" class="m3-tile" data-style="deep" style="border-radius:16px;border:1.5px solid ${style === "deep" ? "var(--ink)" : "var(--border)"};">
                <div class="m3-tile-text">
                  <div class="m3-tile-title" style="font-size:14.5px;">Deep blocks + Stopwatch</div>
                  <div class="m3-tile-sub">25m · 45m · 60m · 90m · Stopwatch</div>
                </div>
              </button>
            </div>
            ${isEdit && !isSharedMember ? `<button type="button" id="ce-delete" style="width:100%;margin-top:20px;padding:12px;border:none;background:transparent;color:var(--red);font-family:'ZenHeading',sans-serif;font-size:14px;cursor:pointer;">Delete chat</button>` : ""}
          </div>
        </div>
      `;

      root.querySelector("#sheet-bg").onclick = closeModal;
      root.querySelectorAll("[data-cid]").forEach((b) => {
        b.onclick = () => { if (!b.disabled) { colorId = b.dataset.cid; renderSheet(); } };
      });
      root.querySelectorAll("[data-goal]").forEach((b) => {
        b.onclick = () => { goal = Number(b.dataset.goal); renderSheet(); };
      });
      root.querySelectorAll("[data-style]").forEach((b) => {
        b.onclick = () => { style = b.dataset.style; renderSheet(); };
      });
      root.querySelector("#ce-save").onclick = () => {
        const name = isSharedMember ? existing.name : root.querySelector("#ce-name").value.trim();
        const bio = root.querySelector("#ce-bio").value.trim();
        if (!name) return showToast("Give this chat a name.");
        const presets = style === "deep" ? DEEP_PRESETS : FLEX_PRESETS;
        const now = Date.now();
        if (isEdit) {
          existing.name = name;
          existing.purpose = bio;
          existing.calendarColorId = colorId;
          existing.goal = goal;
          existing.defaultSessionTitle = name;
          existing.presetsJson = JSON.stringify(presets);
          existing.updatedAtMs = now;
        } else {
          const maxOrder = state.habits.reduce((m, h) => Math.max(m, h.sortOrder || 0), 0);
          state.habits.push({
            id: uid("chat"),
            name,
            type: "timed",
            purpose: bio,
            goal,
            goalUnit: "min",
            defaultSessionTitle: name,
            calendarColorId: colorId,
            presetsJson: JSON.stringify(presets),
            sortOrder: maxOrder + 1,
            createdAt: now,
            updatedAtMs: now,
            isArchived: false
          });
        }
        saveState(true);
        closeModal();
        render();
      };
      if (isEdit && !isSharedMember) {
        root.querySelector("#ce-delete").onclick = () => {
          if (!confirm(`Delete "${existing.name}" and its sessions?`)) return;
          state.deletedHabitIds = Array.from(new Set([...(state.deletedHabitIds || []), existing.id]));
          state.habits = state.habits.filter((h) => h.id !== existing.id);
          state.sessions = state.sessions.filter((s) => s.habitId !== existing.id);
          state.sessionBlocks = state.sessionBlocks.filter((b) => b.habitId !== existing.id);
          state.bottlenecks = state.bottlenecks.filter((b) => b.habitId !== existing.id);
          saveState(true);
          closeModal();
          route = { name: "home" };
          render();
        };
      }
    };
    renderSheet();
  }

  function openPhotoOverlay(url, onDelete = null) {
    const root = document.getElementById("modal-root");
    const overlay = document.createElement("div");
    overlay.className = "sheet-backdrop";
    overlay.style.cssText = "align-items:center;justify-content:center;padding:24px;z-index:9999;";
    overlay.innerHTML = `
      <div style="display:flex;flex-direction:column;align-items:center;gap:14px;max-width:92vw;" onclick="event.stopPropagation()">
        <img src="${esc(url)}" style="max-width:90vw;max-height:70vh;border-radius:16px;object-fit:contain;" />
        ${onDelete ? `<button type="button" id="overlay-del-photo" style="border:none;background:transparent;color:rgba(255,255,255,0.88);font-size:14px;padding:8px 16px;cursor:pointer;">Delete</button>` : ""}
      </div>
    `;
    overlay.onclick = () => overlay.remove();
    if (onDelete) {
      overlay.querySelector("#overlay-del-photo").onclick = () => {
        overlay.remove();
        onDelete();
      };
    }
    root.appendChild(overlay);
  }

  function getTrackerCompletedEntriesForBottleneck(habitId, bn) {
    if (!bn) return [];
    const bnLower = String(bn.title || "").trim().toLowerCase();
    const bnNotes = String(bn.solutionNotes || "").trim();
    const entries = [];
    for (const s of state.sessions || []) {
      if (s.habitId !== habitId) continue;
      const linkedId = state.sessionBottlenecks?.[s.id];
      const matches = linkedId === bn.id || (!linkedId && String(s.title || "").trim().toLowerCase() === bnLower);
      if (!matches) continue;
      const noteText = String(state.sessionBottleneckNotes?.[s.id] || "").trim();
      if (!noteText) continue;
      const explicitTs = Number(state.sessionBottleneckNoteTimes?.[s.id] || 0);
      if (!explicitTs && noteText === bnNotes) continue;
      entries.push({
        id: `tracker_${s.id}`,
        kind: "trackerNote",
        text: noteText,
        timestampMs: explicitTs || Number(s.endedAt || s.startedAt || 0),
        durationMinutes: s.totalMinutes > 0 ? s.totalMinutes : null
      });
    }
    return entries;
  }

  function attachAutoListBehavior(ta) {
    if (!ta || ta.dataset.autoListBound) return;
    ta.dataset.autoListBound = "1";
    ta.addEventListener("keydown", (e) => {
      if (e.key !== "Enter" || e.shiftKey || e.metaKey || e.ctrlKey || e.altKey) return;
      const start = ta.selectionStart;
      const end = ta.selectionEnd;
      if (start !== end) return;
      const val = ta.value;
      const lineStart = val.lastIndexOf("\n", start - 1) + 1;
      const prevLine = val.slice(lineStart, start);

      if (/^([ \t]*)(\d+)[.)][ \t]*$/.test(prevLine) ||
          /^([ \t]*)([-•*])[ \t]*$/.test(prevLine) ||
          /^([ \t]*)\[[ xX]\][ \t]*$/.test(prevLine)) {
        e.preventDefault();
        ta.value = val.slice(0, lineStart) + val.slice(end);
        ta.selectionStart = ta.selectionEnd = lineStart;
        return;
      }

      let nextPrefix = null;
      const nm = prevLine.match(/^([ \t]*)(\d+)([.)])([ \t]+)(.*)$/);
      if (nm) {
        if (!nm[5].trim()) {
          e.preventDefault();
          ta.value = val.slice(0, lineStart) + val.slice(end);
          ta.selectionStart = ta.selectionEnd = lineStart;
          return;
        }
        nextPrefix = `${nm[1]}${Number(nm[2]) + 1}${nm[3]} `;
      } else {
        const cm = prevLine.match(/^([ \t]*)\[[ xX]\]([ \t]+)(.*)$/);
        if (cm) {
          nextPrefix = `${cm[1]}[ ] `;
        } else {
          const bm = prevLine.match(/^([ \t]*)([-•*])([ \t]+)(.*)$/);
          if (bm) nextPrefix = `${bm[1]}${bm[2]} `;
        }
      }
      if (!nextPrefix) return;
      e.preventDefault();
      const insert = `\n${nextPrefix}`;
      ta.value = val.slice(0, start) + insert + val.slice(end);
      ta.selectionStart = ta.selectionEnd = start + insert.length;
    });
  }

  function openBottleneckEditor(habitId, existing = null) {
    const isMember = isMemberSharedChat(habitId);
    if (!existing && isMember) {
      return showToast("Only the chat admin can add new bottlenecks.");
    }
    let milestones = Array.isArray(existing?.milestones)
      ? existing.milestones.map((m) => ({ ...m }))
      : [];
    let deletedMilestoneIds = Array.isArray(existing?.deletedMilestoneIds)
      ? [...existing.deletedMilestoneIds]
      : [];
    let photoPaths = Array.isArray(existing?.photoPaths)
      ? [...existing.photoPaths]
      : [];
    let uploadingPhoto = false;
    let showDeadlineForm = false;
    let webRec = null;
    let webRecTarget = null; // "notes" | "deadline"
    let pendingDeadlineAudio = null; // { path, durationSec }

    async function toggleWebVoiceRecord(target) {
      if (webRec && webRec.state === "recording") {
        webRec.stop();
        return;
      }
      if (!navigator.mediaDevices?.getUserMedia || typeof MediaRecorder === "undefined") {
        return showToast("Voice recording is not supported in this browser.");
      }
      try {
        const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
        const chunks = [];
        const startedAt = Date.now();
        const mr = new MediaRecorder(stream);
        webRec = mr;
        webRecTarget = target;
        mr.ondataavailable = (ev) => { if (ev.data?.size) chunks.push(ev.data); };
        mr.onstop = () => {
          stream.getTracks().forEach((t) => t.stop());
          const dur = Math.max(1, Math.round((Date.now() - startedAt) / 1000));
          const blob = new Blob(chunks, { type: mr.mimeType || "audio/webm" });
          const reader = new FileReader();
          reader.onload = async () => {
            const dataUrl = String(reader.result || "");
            const recTarget = webRecTarget;
            webRec = null;
            webRecTarget = null;
            if (!dataUrl) { renderEd(); return; }
            if (recTarget === "deadline") {
              pendingDeadlineAudio = { path: dataUrl, durationSec: dur };
              renderEd();
            } else {
              const ta = document.querySelector("#bn-notes");
              const marker = `[voice:${dur}:${dataUrl}]`;
              if (ta) {
                const pos = ta.selectionStart ?? ta.value.length;
                const before = ta.value.slice(0, pos).trimEnd();
                const after = ta.value.slice(pos).trimStart();
                ta.value = [before, marker, after].filter(Boolean).join("\n");
              }
              await persistDraft(true);
              renderEd();
            }
          };
          reader.readAsDataURL(blob);
        };
        mr.start();
        renderEd();
      } catch {
        webRec = null;
        webRecTarget = null;
        showToast("Allow microphone access to record voice messages.");
      }
    }

    let liveBn = existing;
    let autoSaveTimer = null;

    const persistDraft = async (pushRemote = true) => {
      clearTimeout(autoSaveTimer);
      const root = document.getElementById("modal-root");
      const titleEl = root?.querySelector("#bn-title");
      const notesEl = root?.querySelector("#bn-notes");
      const title = (titleEl ? titleEl.value : (liveBn?.title || "")).trim();
      const notes = (notesEl ? notesEl.value : (liveBn?.solutionNotes || "")).trim();
      if (!title) return null;
      const now = Date.now();
      if (liveBn) {
        const titleChanged = title !== liveBn.title;
        const notesChanged = notes !== (liveBn.solutionNotes || "");
        liveBn.title = title;
        liveBn.solutionNotes = notes;
        liveBn.photoPaths = photoPaths;
        liveBn.milestones = milestones;
        liveBn.deletedMilestoneIds = deletedMilestoneIds;
        liveBn.updatedAtMs = now;
        if (titleChanged) liveBn.titleUpdatedAtMs = now;
        if (notesChanged) liveBn.notesUpdatedAtMs = now;
        liveBn.photosUpdatedAtMs = now;
      } else {
        liveBn = {
          id: uid("bn"),
          habitId,
          title,
          solutionNotes: notes,
          photoPaths,
          milestones,
          deletedMilestoneIds,
          isOvercome: false,
          isArchived: false,
          createdAtMs: now,
          updatedAtMs: now,
          titleUpdatedAtMs: now,
          notesUpdatedAtMs: now,
          photosUpdatedAtMs: now,
          statusUpdatedAtMs: now
        };
        state.bottlenecks.push(liveBn);
      }
      saveState(!isMember);
      if (pushRemote && getSharedLink(habitId)) {
        await pushSharedBottleneck(habitId, liveBn);
      }
      return liveBn;
    };

    const scheduleAutoSave = () => {
      clearTimeout(autoSaveTimer);
      autoSaveTimer = setTimeout(() => { persistDraft(true); }, 350);
    };

    const closeAndSave = async () => {
      await persistDraft(true);
      closeModal();
      render();
    };

    const buildCompletedDeadlines = () => {
      return milestones
        .filter((m) => m.isCompleted)
        .map((m) => ({
          id: m.id,
          note: m.note,
          dueDateKey: m.dueDateKey,
          timestampMs: Number(m.completedAtMs || m.updatedAtMs || Date.parse(`${m.dueDateKey}T12:00:00`) || 0)
        }))
        .sort((a, b) => a.timestampMs - b.timestampMs);
    };

    const renderEd = () => {
      const root = document.getElementById("modal-root");
      const curTitle = root.querySelector("#bn-title")?.value ?? (existing?.title || "");
      const curNotes = root.querySelector("#bn-notes")?.value ?? (existing?.solutionNotes || "");
      const activeMs = milestones
        .map((m, idx) => ({ m, idx }))
        .filter(({ m }) => !m.isCompleted)
        .sort((a, b) => String(a.m.dueDateKey || "").localeCompare(String(b.m.dueDateKey || "")));
      const completedDeadlines = buildCompletedDeadlines();

      root.innerHTML = `
        <div class="sheet-backdrop" id="sheet-bg">
          <div class="sheet" onclick="event.stopPropagation()">
            <div class="sheet-handle"></div>
            <div class="sheet-head">
              <div class="sheet-title">${liveBn ? "Bottleneck" : "New bottleneck"}</div>
              <button type="button" id="bn-close" style="border:none;background:transparent;color:var(--ink2);font-size:18px;cursor:pointer;padding:2px 6px;">✕</button>
            </div>
            <input id="bn-title" class="input-borderless" style="font-size:19px;" placeholder="Untitled bottleneck" value="${esc(curTitle)}" />
            ${existing?.lastEditedBy ? `<div style="font-size:12px;color:var(--ink2);margin-top:4px;">Last edited by ${esc(existing.lastEditedBy)}</div>` : ""}

            ${existing ? `
              <div style="margin-top:16px;padding:12px 0;border-top:0.5px solid var(--sep);border-bottom:0.5px solid var(--sep);">
                <button type="button" id="bn-focus" style="border:none;background:transparent;color:var(--ink);font-family:'ZenHeading',sans-serif;font-size:15px;font-weight:500;cursor:pointer;padding:2px 0;display:inline-flex;align-items:center;gap:8px;">▶ Focus</button>
              </div>
            ` : `<div style="margin-top:16px;border-top:0.5px solid var(--sep);"></div>`}

            <span class="field-label" style="margin-top:18px;">Notes</span>
            <textarea id="bn-notes" class="bio-borderless" rows="4" placeholder="Write freely. Start a line with [ ] for a checkpoint.">${esc(curNotes)}</textarea>
            ${photoPaths.length ? `
              <div class="bn-photo-strip">
                ${photoPaths.map((u, idx) => `<img src="${esc(u)}" class="bn-photo-thumb" data-photo-idx="${idx}" />`).join("")}
              </div>
            ` : ""}
            <div style="display:flex;align-items:center;gap:22px;margin-top:12px;">
              <button type="button" id="bn-add-check" style="border:none;background:transparent;color:var(--ink2);font-size:13.5px;cursor:pointer;padding:4px 0;">+ Checklist</button>
              <label style="color:var(--ink2);font-size:13.5px;cursor:pointer;padding:4px 0;">
                ${uploadingPhoto ? "Uploading…" : "+ Photo"}
                <input type="file" id="bn-photo-input" accept="image/*" style="display:none;" ${uploadingPhoto ? "disabled" : ""} />
              </label>
              <button type="button" id="bn-add-voice" style="border:none;background:transparent;color:${webRec && webRecTarget === "notes" ? "var(--red)" : "var(--ink2)"};font-size:13.5px;cursor:pointer;padding:4px 0;">${webRec && webRecTarget === "notes" ? "■ Stop voice" : "+ Voice"}</button>
            </div>
            ${(() => {
              const vMatches = String(curNotes).split("\n").map((l) => l.trim().match(/^\[voice:(\d+):(.+)\]$/)).filter(Boolean);
              if (!vMatches.length) return "";
              return `<div style="display:flex;flex-direction:column;gap:8px;margin-top:12px;">${vMatches.map((m) => `<audio controls src="${esc(m[2])}" style="width:100%;height:34px;"></audio>`).join("")}</div>`;
            })()}

            <div style="margin-top:20px;padding-top:16px;border-top:0.5px solid var(--sep);">
              <span class="field-label" style="margin-top:0;margin-bottom:8px;">Deadlines</span>
              <button type="button" id="bn-toggle-ms-form" style="border:none;background:transparent;color:var(--ink);font-family:'ZenHeading',sans-serif;font-size:14px;cursor:pointer;padding:4px 0;">+ Add deadline</button>
              ${showDeadlineForm ? `
                <div style="display:flex;flex-direction:column;gap:8px;margin-top:10px;">
                  <div style="display:flex;gap:8px;">
                    <input type="date" id="bn-ms-date" class="input" style="flex:1;padding:8px 10px;font-size:13px;" />
                    <input type="text" id="bn-ms-note" class="input" style="flex:1.6;padding:8px 10px;font-size:13px;" placeholder="Deadline note or voice…" />
                    <button type="button" id="bn-ms-add" class="mini-pill solid" style="padding:8px 12px;">Add</button>
                  </div>
                  <div style="display:flex;align-items:center;gap:10px;">
                    <button type="button" id="bn-ms-voice" style="border:none;background:transparent;color:${webRec && webRecTarget === "deadline" ? "var(--red)" : "var(--ink2)"};font-size:13px;cursor:pointer;padding:2px 0;">${webRec && webRecTarget === "deadline" ? "■ Stop recording" : "+ Voice message"}</button>
                    ${pendingDeadlineAudio ? `<audio controls src="${esc(pendingDeadlineAudio.path)}" style="height:30px;flex:1;"></audio>` : ""}
                  </div>
                </div>
              ` : ""}
              ${activeMs.map(({ m, idx }) => `
                <div style="display:flex;align-items:flex-start;gap:10px;padding:7px 0;">
                  <button type="button" data-ms-complete="${idx}" style="border:none;background:transparent;color:var(--ink2);cursor:pointer;font-size:15px;">○</button>
                  <div style="flex:1;min-width:0;">
                    ${m.note ? `<div style="font-size:14px;">${esc(m.note)}</div>` : ""}
                    ${m.audioPath ? `<audio controls src="${esc(m.audioPath)}" style="width:100%;height:32px;margin-top:4px;"></audio>` : ""}
                  </div>
                  <label style="position:relative;cursor:pointer;display:inline-flex;align-items:center;gap:4px;font-size:12.5px;color:var(--ink2);" class="tabular" title="Change deadline date">
                    <span>${esc(formatDateShort(m.dueDateKey))}</span>
                    <input type="date" data-ms-date-idx="${idx}" value="${esc(m.dueDateKey)}" style="position:absolute;inset:0;opacity:0;cursor:pointer;width:100%;height:100%;" />
                  </label>
                  <button type="button" data-ms-del="${idx}" style="border:none;background:transparent;color:var(--ink3);cursor:pointer;">✕</button>
                </div>
              `).join("")}
            </div>

            ${completedDeadlines.length ? `
              <div style="margin-top:26px;padding-top:16px;border-top:0.5px solid var(--sep);">
                <span class="field-label" style="margin-top:0;margin-bottom:10px;">Completed</span>
                ${completedDeadlines.map((m) => `
                  <div style="display:flex;align-items:flex-start;gap:10px;padding:6px 0;">
                    <span style="color:var(--ink2);font-size:13px;line-height:1.45;">✓</span>
                    <div style="flex:1;min-width:0;">
                      <div style="font-size:15px;line-height:1.4;color:var(--ink);opacity:0.8;">${esc(m.note)}</div>
                      <div class="tabular" style="font-size:12px;color:var(--ink3);margin-top:2px;">${esc(formatDateShort(m.dueDateKey))}</div>
                    </div>
                  </div>
                `).join("")}
              </div>
            ` : ""}

            ${existing ? `
              <div style="display:flex;gap:12px;margin-top:26px;padding-top:10px;">
                <button type="button" id="bn-overcome" class="bn-footer-btn">${existing.isOvercome ? "Reopen" : "Overcome"}</button>
                ${!isMember ? `<button type="button" id="bn-archive" class="bn-footer-btn">Archive</button>` : ""}
              </div>
            ` : ""}
          </div>
        </div>
      `;

      root.querySelector("#sheet-bg").onclick = closeAndSave;
      root.querySelector("#bn-close").onclick = closeAndSave;
      const titleInput = root.querySelector("#bn-title");
      const notesInput = root.querySelector("#bn-notes");
      titleInput.addEventListener("input", scheduleAutoSave);
      notesInput.addEventListener("input", scheduleAutoSave);
      attachAutoListBehavior(notesInput);
      root.querySelector("#bn-toggle-ms-form").onclick = () => {
        showDeadlineForm = !showDeadlineForm;
        renderEd();
      };
      root.querySelector("#bn-focus")?.addEventListener("click", async () => {
        await persistDraft(true);
        if (liveBn) {
          state.lastBottlenecks[habitId] = liveBn.id;
          saveState(true);
        }
        closeModal();
        chatTab = "tracker";
        render();
      });
      root.querySelector("#bn-add-check").onclick = () => {
        const ta = root.querySelector("#bn-notes");
        const val = ta.value;
        const pos = typeof ta.selectionStart === "number" ? ta.selectionStart : val.length;
        const before = val.slice(0, pos);
        const after = val.slice(pos);
        const prefix = before && !before.endsWith("\n") ? "\n[ ] " : "[ ] ";
        const suffix = after && !after.startsWith("\n") ? "\n" : "";
        ta.value = before + prefix + suffix + after;
        const nextPos = before.length + prefix.length;
        ta.focus();
        ta.setSelectionRange(nextPos, nextPos);
        scheduleAutoSave();
      };
      root.querySelector("#bn-add-voice")?.addEventListener("click", () => toggleWebVoiceRecord("notes"));
      root.querySelector("#bn-ms-voice")?.addEventListener("click", () => toggleWebVoiceRecord("deadline"));
      root.querySelector("#bn-photo-input").onchange = async (e) => {
        const file = e.target.files?.[0];
        if (!file) return;
        uploadingPhoto = true;
        renderEd();
        try {
          const url = await uploadWebPhotoFile(file);
          if (url) {
            photoPaths.push(url);
            await persistDraft(true);
          }
        } catch (err) {
          showToast(err?.message || "Could not upload photo.");
        } finally {
          uploadingPhoto = false;
          renderEd();
        }
      };
      root.querySelectorAll("[data-photo-idx]").forEach((img) => {
        img.onclick = () => {
          const idx = Number(img.dataset.photoIdx);
          openPhotoOverlay(photoPaths[idx], async () => {
            photoPaths.splice(idx, 1);
            await persistDraft(true);
            renderEd();
          });
        };
      });
      root.querySelectorAll("[data-ms-complete]").forEach((btn) => {
        btn.onclick = async () => {
          const idx = Number(btn.dataset.msComplete);
          const m = milestones[idx];
          if (!m) return;
          const now = Date.now();
          m.isCompleted = true;
          m.updatedAtMs = now;
          m.completedAtMs = now;
          await persistDraft(true);
          renderEd();
        };
      });
      root.querySelectorAll("[data-ms-date-idx]").forEach((inp) => {
        inp.onchange = async () => {
          const idx = Number(inp.dataset.msDateIdx);
          const m = milestones[idx];
          const nextDate = inp.value;
          if (!m || !nextDate || nextDate === m.dueDateKey) return;
          m.dueDateKey = nextDate;
          m.updatedAtMs = Date.now();
          milestones.sort((a, b) => String(a.dueDateKey || "").localeCompare(String(b.dueDateKey || "")));
          await persistDraft(true);
          renderEd();
        };
      });
      root.querySelectorAll("[data-ms-del]").forEach((btn) => {
        btn.onclick = async () => {
          const idx = Number(btn.dataset.msDel);
          const removed = milestones.splice(idx, 1)[0];
          if (removed?.id) deletedMilestoneIds.push(removed.id);
          await persistDraft(true);
          renderEd();
        };
      });
      root.querySelector("#bn-ms-add")?.addEventListener("click", async () => {
        const dateKey = root.querySelector("#bn-ms-date").value;
        const noteText = root.querySelector("#bn-ms-note").value.trim();
        if (!dateKey) return showToast("Pick a deadline date first.");
        const note = noteText || (pendingDeadlineAudio ? "" : "Checkpoint");
        milestones.push({
          id: uid("ms"),
          dueDateKey: dateKey,
          note,
          ...(pendingDeadlineAudio ? { audioPath: pendingDeadlineAudio.path, audioDurationSec: pendingDeadlineAudio.durationSec } : {}),
          isCompleted: false,
          updatedAtMs: Date.now()
        });
        pendingDeadlineAudio = null;
        milestones.sort((a, b) => a.dueDateKey.localeCompare(b.dueDateKey));
        showDeadlineForm = false;
        await persistDraft(true);
        renderEd();
      });
      if (existing) {
        root.querySelector("#bn-overcome").onclick = async () => {
          const now = Date.now();
          existing.isOvercome = !existing.isOvercome;
          existing.overcomeAtMs = existing.isOvercome ? now : null;
          existing.updatedAtMs = now;
          existing.statusUpdatedAtMs = now;
          saveState(!isMember);
          closeModal();
          showToast(existing.isOvercome ? "Marked overcome." : "Reopened.");
          render();
          if (getSharedLink(habitId)) await pushSharedBottleneck(habitId, existing);
        };
        const archBtn = root.querySelector("#bn-archive");
        if (archBtn) {
          archBtn.onclick = async () => {
            const now = Date.now();
            existing.isArchived = true;
            existing.archivedAtMs = now;
            existing.updatedAtMs = now;
            existing.statusUpdatedAtMs = now;
            saveState(true);
            closeModal();
            showToast("Moved to Settings → Archive.");
            render();
            if (getSharedLink(habitId)) await pushSharedBottleneck(habitId, existing);
          };
        }
      }
    };
    renderEd();
  }

  function openCreateInviteSheet(habit) {
    if (!auth?.token) {
      showToast("Sign in first to create an invite link.");
      return openAuthSheet(() => openCreateInviteSheet(habit));
    }
    const allBns = bottlenecksFor(habit.id);
    const activeBns = allBns.filter(isBnActive);
    const selected = new Set();
    let created = null;
    let busy = false;
    let error = "";

    const renderInv = () => {
      const root = document.getElementById("modal-root");
      root.innerHTML = `
        <div class="sheet-backdrop" id="sheet-bg">
          <div class="sheet" onclick="event.stopPropagation()">
            <div class="sheet-handle"></div>
            ${!created ? `
              <div class="sheet-head">
                <div class="sheet-title">Invite to ${esc(habit.name)}</div>
                <button class="sheet-save" id="inv-select-all">${selected.size === activeBns.length && activeBns.length ? "Clear" : "Select all"}</button>
              </div>
              <p style="font-size:13px;line-height:1.45;color:var(--ink2);margin-bottom:14px;">Select which bottlenecks this one-time link unlocks. Their focus tracker stays private.</p>
              ${activeBns.length === 0
                ? `<div style="padding:18px 0;color:var(--ink2);font-size:13.5px;">Add at least one bottleneck first.</div>`
                : `<div style="max-height:42vh;overflow-y:auto;">
                    ${activeBns.map((b) => `
                      <div class="invite-check-row" data-pick-inv="${esc(b.id)}">
                        <span style="font-size:16px;color:${selected.has(b.id) ? "var(--ink)" : "var(--ink3)"};">${selected.has(b.id) ? "●" : "○"}</span>
                        <span style="flex:1;">${esc(b.title)}</span>
                      </div>
                    `).join("")}
                  </div>`}
              ${error ? `<div style="color:var(--red);font-size:13px;margin-top:10px;">${esc(error)}</div>` : ""}
              <button class="primary-pill" id="inv-create" style="margin-top:18px;" ${busy || selected.size === 0 ? "disabled style='opacity:0.45;margin-top:18px;'" : ""}>
                ${busy ? "Creating…" : `Create one-time link (${selected.size})`}
              </button>
            ` : `
              <div class="sheet-head">
                <div class="sheet-title">One-time Invite link</div>
              </div>
              <div class="invite-url-box">${esc(created.inviteUrl)}</div>
              <div style="display:flex;gap:10px;">
                <button class="mini-pill" id="inv-copy" style="flex:1;padding:12px;">Copy link</button>
                <button class="primary-pill" id="inv-share" style="flex:1;">Share</button>
              </div>
            `}
          </div>
        </div>
      `;
      root.querySelector("#sheet-bg").onclick = closeModal;
      if (!created) {
        root.querySelector("#inv-select-all").onclick = () => {
          if (selected.size === activeBns.length) selected.clear();
          else activeBns.forEach((b) => selected.add(b.id));
          renderInv();
        };
        root.querySelectorAll("[data-pick-inv]").forEach((row) => {
          row.onclick = () => {
            const id = row.dataset.pickInv;
            if (selected.has(id)) selected.delete(id);
            else selected.add(id);
            error = "";
            renderInv();
          };
        });
        root.querySelector("#inv-create").onclick = async () => {
          if (busy || selected.size === 0) return;
          busy = true; error = ""; renderInv();
          try {
            const res = await fetch("/api/shared/invite", {
              method: "POST",
              headers: {
                "Content-Type": "application/json",
                Authorization: `Bearer ${auth.token}`
              },
              body: JSON.stringify({
                habitId: habit.id,
                chatName: habit.name,
                chatPurpose: habit.purpose || "",
                calendarColorId: habit.calendarColorId || "9",
                bottleneckIds: Array.from(selected),
                bottlenecks: allBns
              })
            });
            const data = await res.json();
            if (!res.ok) {
              error = data.error || "Could not create link.";
            } else {
              created = data;
              if (data.space) {
                reconcileSharedSpaces([data.space]);
                localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
              }
            }
          } catch {
            error = "Network error — try again.";
          }
          busy = false;
          renderInv();
        };
      } else {
        root.querySelector("#inv-copy").onclick = async () => {
          try { await navigator.clipboard.writeText(created.inviteUrl); } catch {}
          showToast("One-time invite link copied.");
          closeModal();
          render();
        };
        root.querySelector("#inv-share").onclick = async () => {
          if (navigator.share) {
            try {
              await navigator.share({
                title: `Zen invite — ${habit.name}`,
                text: `Join "${habit.name}" on Zen (one-time link):`,
                url: created.inviteUrl
              });
              closeModal();
              render();
              return;
            } catch {}
          }
          try { await navigator.clipboard.writeText(created.inviteUrl); } catch {}
          showToast("One-time invite link copied.");
          closeModal();
          render();
        };
      }
    };
    renderInv();
  }

  function openJoinInviteSheet(initialTokenOrUrl = "") {
    let tokenInput = initialTokenOrUrl;
    let preview = null;
    let loading = false;
    let joining = false;
    let error = "";

    const checkLink = async () => {
      const token = extractInviteToken(tokenInput);
      if (!token) { error = "Paste a valid Zen invite link."; return renderJoin(); }
      loading = true; error = ""; preview = null; renderJoin();
      try {
        const res = await fetch(`/api/shared/invite/${encodeURIComponent(token)}`);
        const data = await res.json();
        if (!res.ok || !data.ok) {
          error = data.error || "This invitation link is invalid or already used.";
        } else {
          preview = data;
        }
      } catch {
        error = "Network error — check your connection.";
      }
      loading = false;
      renderJoin();
    };

    const doAccept = async () => {
      if (!preview) return;
      if (!auth?.token) {
        return openAuthSheet(() => openJoinInviteSheet(preview.token));
      }
      joining = true; error = ""; renderJoin();
      try {
        const res = await fetch(`/api/shared/invite/${encodeURIComponent(preview.token)}/accept`, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${auth.token}`
          }
        });
        const data = await res.json();
        if (!res.ok || !data.ok) {
          error = data.error || "Could not join shared chat.";
        } else {
          if (data.space) {
            reconcileSharedSpaces([data.space]);
            localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
            const joinedHabitId = Object.keys(state.sharedLinks || {}).find(
              (hid) => state.sharedLinks[hid]?.spaceId === data.space.id
            );
            closeModal();
            showToast(`Joined ${data.space.chatName}`);
            if (joinedHabitId) {
              route = { name: "chat", habitId: joinedHabitId };
              chatTab = "bottlenecks";
            }
            render();
            syncWithServer({ showFeedback: false, forcePush: true });
            return;
          }
        }
      } catch {
        error = "Network error — try again.";
      }
      joining = false;
      renderJoin();
    };

    const renderJoin = () => {
      const root = document.getElementById("modal-root");
      root.innerHTML = `
        <div class="sheet-backdrop" id="sheet-bg">
          <div class="sheet" onclick="event.stopPropagation()">
            <div class="sheet-handle"></div>
            <div class="sheet-head">
              <div class="sheet-title">Join shared chat</div>
            </div>
            <p style="font-size:13px;line-height:1.45;color:var(--ink2);margin-bottom:12px;">Shared bottlenecks sync with the team while your focus tracker stays completely private.</p>
            <input id="join-url-input" class="input" placeholder="https://zen-focus-app.netlify.app/?invite=…" value="${esc(tokenInput)}" />
            ${loading ? `<div style="padding:14px 0;color:var(--ink2);font-size:13.5px;">Checking invitation…</div>` : ""}
            ${preview ? `
              <div style="margin-top:14px;padding:14px;border-radius:14px;background:var(--elevated);">
                <div class="h" style="font-size:16px;">${esc(preview.chatName)}</div>
                <div style="font-size:13px;color:var(--ink2);margin-top:4px;">Invited by ${esc(preview.ownerEmail)} · ${preview.bottleneckCount} shared ${preview.bottleneckCount === 1 ? "bottleneck" : "bottlenecks"}</div>
              </div>
            ` : ""}
            ${error ? `<div style="margin-top:12px;color:var(--red);font-size:13.5px;">${esc(error)}</div>` : ""}
            <div style="margin-top:16px;">
              ${!preview
                ? `<button class="primary-pill" id="btn-check-inv" ${loading ? "disabled" : ""}>Check link</button>`
                : `<button class="primary-pill" id="btn-accept-inv" ${joining ? "disabled" : ""}>${joining ? "Joining…" : (auth ? `Join ${esc(preview.chatName)}` : `Sign in & Join ${esc(preview.chatName)}`)}</button>`}
            </div>
            ${isAndroidBrowser() ? `
              <div style="display:flex;align-items:center;justify-content:center;gap:14px;margin-top:14px;font-size:12.5px;">
                <a href="${esc(buildAndroidAppIntentUrl(extractInviteToken(tokenInput) || preview?.token || ""))}" style="color:var(--ink);font-family:'ZenHeading',sans-serif;text-decoration:underline;">Open in Zen App</a>
                <span style="color:var(--ink3);">·</span>
                <a href="${APK_DOWNLOAD_URL}" download="Zen.apk" rel="noopener" style="color:var(--ink2);text-decoration:none;">Download APK</a>
              </div>
            ` : ""}
          </div>
        </div>
      `;
      root.querySelector("#sheet-bg").onclick = closeModal;
      root.querySelector("#join-url-input").oninput = (e) => {
        tokenInput = e.target.value;
        preview = null;
      };
      root.querySelector("#btn-check-inv")?.addEventListener("click", checkLink);
      root.querySelector("#btn-accept-inv")?.addEventListener("click", doAccept);
    };

    renderJoin();
    if (initialTokenOrUrl) checkLink();
  }

  function openManageMemberSheet(habit, link, member) {
    const activeBns = bottlenecksFor(habit.id).filter(isBnActive);
    const selected = new Set(member.allowedBottleneckIds || []);
    let busy = false;
    let error = "";

    const renderMem = () => {
      const root = document.getElementById("modal-root");
      root.innerHTML = `
        <div class="sheet-backdrop" id="sheet-bg">
          <div class="sheet" onclick="event.stopPropagation()">
            <div class="sheet-handle"></div>
            <div class="sheet-head">
              <div class="sheet-title" style="font-size:16.5px;">${esc(member.email)}</div>
            </div>
            <p style="font-size:13px;color:var(--ink2);margin-bottom:12px;">Choose which bottlenecks this member can view and edit.</p>
            <div style="max-height:42vh;overflow-y:auto;">
              ${activeBns.map((b) => `
                <div class="invite-check-row" data-mem-bn="${esc(b.id)}">
                  <span style="font-size:16px;color:${selected.has(b.id) ? "var(--ink)" : "var(--ink3)"};">${selected.has(b.id) ? "●" : "○"}</span>
                  <span style="flex:1;">${esc(b.title)}</span>
                </div>
              `).join("")}
            </div>
            ${error ? `<div style="margin-top:10px;color:var(--red);font-size:13px;">${esc(error)}</div>` : ""}
            <button class="primary-pill" id="mem-save" style="margin-top:16px;" ${busy ? "disabled" : ""}>Save access (${selected.size})</button>
            <button type="button" id="mem-remove" style="width:100%;margin-top:10px;padding:10px;border:none;background:transparent;color:var(--red);font-family:'ZenHeading',sans-serif;font-size:13.5px;cursor:pointer;" ${busy ? "disabled" : ""}>Remove member</button>
          </div>
        </div>
      `;
      root.querySelector("#sheet-bg").onclick = closeModal;
      root.querySelectorAll("[data-mem-bn]").forEach((row) => {
        row.onclick = () => {
          const id = row.dataset.memBn;
          if (selected.has(id)) selected.delete(id);
          else selected.add(id);
          renderMem();
        };
      });
      const callUpdate = async (payload) => {
        busy = true; error = ""; renderMem();
        try {
          const res = await fetch(
            `/api/shared/spaces/${encodeURIComponent(link.spaceId)}/members/${encodeURIComponent(member.userId)}`,
            {
              method: "POST",
              headers: {
                "Content-Type": "application/json",
                Authorization: `Bearer ${auth.token}`
              },
              body: JSON.stringify(payload)
            }
          );
          const data = await res.json();
          if (!res.ok) {
            error = data.error || "Could not update member.";
          } else {
            if (data.space) {
              reconcileSharedSpaces([data.space]);
              localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
            }
            closeModal();
            showToast(payload.remove ? "Member removed." : "Access updated.");
            render();
            return;
          }
        } catch {
          error = "Network error — try again.";
        }
        busy = false;
        renderMem();
      };
      root.querySelector("#mem-save").onclick = () => callUpdate({ allowedBottleneckIds: Array.from(selected) });
      root.querySelector("#mem-remove").onclick = () => callUpdate({ remove: true });
    };
    renderMem();
  }

  function openBottleneckPicker(habit) {
    const activeBns = bottlenecksFor(habit.id).filter(isBnActive);
    const curId = state.lastBottlenecks[habit.id] || "";
    const bnMins = bnMinutesForHabit(habit.id);
    const col = colorById(habit.calendarColorId).hex;
    const root = document.getElementById("modal-root");
    root.innerHTML = `
      <div class="sheet-backdrop" id="sheet-bg">
        <div class="sheet" onclick="event.stopPropagation()">
          <div class="sheet-handle"></div>
          <div class="sheet-head"><div class="sheet-title">Choose Bottleneck</div></div>
          <div class="m3-stack">
            ${activeBns.map((b) => `
              <button class="m3-tile" data-pick="${esc(b.id)}">
                <span style="width:7px;height:7px;border-radius:50%;background:${col};flex-shrink:0;"></span>
                <div class="m3-tile-text"><div class="m3-tile-title">${esc(b.title)}</div></div>
                ${curId === b.id ? `<span style="margin-right:6px;">✓</span>` : ""}
                <span class="tabular" style="font-size:12.5px;color:var(--ink2);">${formatCompact(bnMins[b.id] || 0)}</span>
              </button>
            `).join("")}
          </div>
        </div>
      </div>
    `;
    root.querySelector("#sheet-bg").onclick = closeModal;
    root.querySelectorAll("[data-pick]").forEach((btn) => {
      btn.onclick = () => {
        if (btn.dataset.pick) state.lastBottlenecks[habit.id] = btn.dataset.pick;
        else delete state.lastBottlenecks[habit.id];
        saveState(true);
        closeModal();
        render();
      };
    });
  }

  function openAuthSheet(onSuccess = null) {
    let error = "";
    let busy = false;

    const renderAuth = () => {
      const root = document.getElementById("modal-root");
      const emailVal = root.querySelector("#auth-email")?.value || "";
      const passVal = root.querySelector("#auth-pass")?.value || "";
      root.innerHTML = `
        <div class="sheet-backdrop" id="sheet-bg">
          <div class="sheet" onclick="event.stopPropagation()">
            <div class="sheet-handle"></div>
            <div class="sheet-head">
              <div class="sheet-title">Zen Account</div>
              <button class="sheet-save" id="auth-go" ${busy ? "disabled" : ""}>${busy ? "…" : "Continue"}</button>
            </div>
            <p style="font-size:13.5px;line-height:1.45;color:var(--ink2);margin-bottom:14px;">One account across Android, iOS &amp; Web. Sign in with the same email from your phone to load all your chats, notes, deadlines, and shared spaces.</p>
            <label class="field-label">Email</label>
            <input id="auth-email" class="input" type="email" autocomplete="email" placeholder="you@example.com" value="${esc(emailVal)}" />
            <label class="field-label">Password</label>
            <input id="auth-pass" class="input" type="password" autocomplete="current-password" placeholder="At least 6 characters" value="${esc(passVal)}" />
            ${error ? `<div style="margin-top:14px;font-size:13.5px;line-height:1.4;color:var(--red);">${esc(error)}</div>` : ""}
          </div>
        </div>
      `;
      root.querySelector("#sheet-bg").onclick = closeModal;
      const submit = async () => {
        if (busy) return;
        const email = root.querySelector("#auth-email").value.trim().toLowerCase();
        const password = root.querySelector("#auth-pass")?.value || "";
        if (!email || !email.includes("@")) { error = "Enter a valid email address."; return renderAuth(); }
        if (password.length < 6) { error = "Password must be at least 6 characters."; return renderAuth(); }
        busy = true; error = ""; renderAuth();
        try {
          const res = await fetch("/api/auth/continue", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ email, password })
          });
          const data = await res.json();
          if (!res.ok) {
            error = data.error || "Sign in failed.";
          } else {
            auth = { token: data.token, user: data.user };
            localStorage.setItem(AUTH_KEY, JSON.stringify(auth));
            closeModal();
            showToast(data.isNewUser ? `Account created · ${auth.user.email}` : `Welcome back · ${auth.user.email}`);
            await syncWithServer({ showFeedback: true, forcePullFirst: !data.isNewUser });
            if (typeof onSuccess === "function") {
              onSuccess();
            } else {
              route = { name: "home" };
              render();
            }
            return;
          }
        } catch {
          error = "Network error — try again.";
        }
        busy = false;
        renderAuth();
      };
      root.querySelector("#auth-go").onclick = submit;
      root.querySelector("#auth-email").onkeydown = (e) => { if (e.key === "Enter") root.querySelector("#auth-pass").focus(); };
      root.querySelector("#auth-pass").onkeydown = (e) => { if (e.key === "Enter") submit(); };
    };
    renderAuth();
  }

  function openFeedbackSheet() {
    let category = "Bug";
    const cats = ["Bug", "Feature idea", "Design", "Other"];
    const renderFb = () => {
      const root = document.getElementById("modal-root");
      const msgVal = root.querySelector("#fb-msg")?.value || "";
      const emailVal = root.querySelector("#fb-email")?.value ?? (auth?.user?.email || "");
      root.innerHTML = `
        <div class="sheet-backdrop" id="sheet-bg">
          <div class="sheet" onclick="event.stopPropagation()">
            <div class="sheet-handle"></div>
            <div class="sheet-head">
              <div class="sheet-title">Send feedback</div>
              <button class="sheet-save" id="fb-send">Send</button>
            </div>
            <div class="preset-row">
              ${cats.map((c) => `<button type="button" class="preset-chip ${category === c ? "selected" : ""}" data-cat="${c}">${c}</button>`).join("")}
            </div>
            <input id="fb-email" class="input" type="email" placeholder="Your email (optional)" value="${esc(emailVal)}" style="margin-bottom:10px;" />
            <textarea id="fb-msg" class="textarea" rows="5" placeholder="Share what feels good or what should improve…">${esc(msgVal)}</textarea>
          </div>
        </div>
      `;
      root.querySelector("#sheet-bg").onclick = closeModal;
      root.querySelectorAll("[data-cat]").forEach((b) => {
        b.onclick = () => { category = b.dataset.cat; renderFb(); };
      });
      root.querySelector("#fb-send").onclick = async () => {
        const message = root.querySelector("#fb-msg").value.trim();
        const email = root.querySelector("#fb-email").value.trim();
        if (!message) return showToast("Write a message first.");
        try {
          const res = await fetch("/api/feedback", {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              ...(auth?.token ? { Authorization: `Bearer ${auth.token}` } : {})
            },
            body: JSON.stringify({
              email,
              category,
              message,
              appVersion: "5.0.0",
              platform: /iPhone|iPad|iPod/i.test(navigator.userAgent) ? "ios-pwa" : "web"
            })
          });
          if (res.ok) {
            closeModal();
            showToast("Sent. Thank you for helping shape Zen.");
          } else {
            showToast("Could not send feedback right now.");
          }
        } catch {
          showToast("Offline — try again when connected.");
        }
      };
    };
    renderFb();
  }

  // Wrapped Snapshot
  function buildWrappedSnapshot() {
    const valid = state.sessions.filter((s) => (s.totalMinutes || 0) > 0);
    const completedKeys = latestCompletedWeekKeys();
    const thisKeys = weekKeysFor();
    const completedSet = new Set(completedKeys);
    const useCompleted = valid.some((s) => completedSet.has(s.localDate));
    const targetKeys = useCompleted ? completedKeys : thisKeys;
    const targetSet = new Set(targetKeys);
    const targetStart = targetKeys[0];

    const prevRef = new Date(targetStart + "T12:00:00");
    prevRef.setDate(prevRef.getDate() - 7);
    const priorSet = new Set(weekKeysFor(prevRef));

    const totalAllMins = valid.reduce((a, s) => a + (s.totalMinutes || 0), 0);
    const weekMins = valid.filter((s) => targetSet.has(s.localDate)).reduce((a, s) => a + (s.totalMinutes || 0), 0);

    const sortedSessions = [...valid].sort((a, b) => (a.startedAt || 0) - (b.startedAt || 0));
    const earliest = sortedSessions[0] || null;
    const firstBnId = sortedSessions.map((s) => state.sessionBottlenecks[s.id]).find(Boolean);
    const firstBn = firstBnId ? state.bottlenecks.find((b) => b.id === firstBnId) : null;
    const firstChat = firstBn ? state.habits.find((h) => h.id === firstBn.habitId) : (earliest ? state.habits.find((h) => h.id === earliest.habitId) : null);

    const bnTotals = {};
    for (const s of valid) {
      const id = state.sessionBottlenecks[s.id];
      if (!id) continue;
      bnTotals[id] = (bnTotals[id] || 0) + (s.totalMinutes || 0);
    }
    const topBns = Object.entries(bnTotals)
      .map(([id, mins]) => {
        const bn = state.bottlenecks.find((b) => b.id === id);
        if (!bn) return null;
        const h = state.habits.find((x) => x.id === bn.habitId);
        return { id, title: bn.title, mins, hours: toIntHours(mins), color: colorById(h?.calendarColorId).hex };
      })
      .filter(Boolean)
      .sort((a, b) => b.mins - a.mins)
      .slice(0, 5);

    const periods = { morning: 0, afternoon: 0, evening: 0, night: 0 };
    for (const s of valid) {
      const hr = new Date(s.startedAt).getHours();
      if (hr >= 5 && hr < 12) periods.morning += s.totalMinutes;
      else if (hr >= 12 && hr < 17) periods.afternoon += s.totalMinutes;
      else if (hr >= 17 && hr < 21) periods.evening += s.totalMinutes;
      else periods.night += s.totalMinutes;
    }
    const rTot = Object.values(periods).reduce((a, b) => a + b, 0) || 1;
    const rhythmList = [
      { id: "morning", label: "Morning", win: "5 AM – 12 PM", mins: periods.morning, pct: Math.round((periods.morning / rTot) * 100) },
      { id: "afternoon", label: "Afternoon", win: "12 PM – 5 PM", mins: periods.afternoon, pct: Math.round((periods.afternoon / rTot) * 100) },
      { id: "evening", label: "Evening", win: "5 PM – 9 PM", mins: periods.evening, pct: Math.round((periods.evening / rTot) * 100) },
      { id: "night", label: "Night", win: "9 PM – 5 AM", mins: periods.night, pct: Math.round((periods.night / rTot) * 100) }
    ];
    const dominantRhythm = [...rhythmList].sort((a, b) => b.mins - a.mins)[0];

    const allByH = {}, weekByH = {}, priorByH = {};
    for (const h of state.habits) {
      allByH[h.id] = 0; weekByH[h.id] = 0; priorByH[h.id] = 0;
    }
    for (const s of valid) {
      if (allByH[s.habitId] === undefined) continue;
      allByH[s.habitId] += s.totalMinutes;
      if (targetSet.has(s.localDate)) weekByH[s.habitId] += s.totalMinutes;
      if (priorSet.has(s.localDate)) priorByH[s.habitId] += s.totalMinutes;
    }
    const orderBy = (map) => [...state.habits].map((h) => h.id).sort((a, b) => (map[b] || 0) - (map[a] || 0));
    const currOrder = orderBy(allByH);
    const currWeekOrder = orderBy(weekByH);
    const prevWeekOrder = orderBy(priorByH);
    const hasPrior = Object.values(priorByH).some((m) => m > 0);

    const rankedChats = currOrder.map((id) => {
      const h = state.habits.find((x) => x.id === id);
      const delta = hasPrior ? prevWeekOrder.indexOf(id) - currWeekOrder.indexOf(id) : 0;
      return {
        id,
        name: h.name,
        shortName: h.name.length <= 10 ? h.name : h.name.split(" ")[0],
        color: colorById(h.calendarColorId).hex,
        allTimeMins: allByH[id],
        allTimeHours: toIntHours(allByH[id]),
        rankDelta: delta
      };
    });

    const dayLabels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
    let runningMins = valid.filter((s) => s.localDate < targetStart).reduce((a, s) => a + s.totalMinutes, 0);
    const dailyPoints = targetKeys.map((k, idx) => {
      const inc = valid.filter((s) => s.localDate === k).reduce((a, s) => a + s.totalMinutes, 0);
      runningMins += inc;
      return { label: dayLabels[idx], incHours: +(inc / 60).toFixed(1), cumHours: toIntHours(runningMins) };
    });

    const weekBuckets = {};
    for (const s of valid) {
      const wk = weekKeysFor(new Date(s.localDate + "T12:00:00"))[0];
      weekBuckets[wk] = (weekBuckets[wk] || 0) + s.totalMinutes;
    }
    const sortedWeeks = Object.keys(weekBuckets).sort();
    let cumW = 0;
    const allTimeWeeks = sortedWeeks.map((wk, idx) => {
      cumW += weekBuckets[wk];
      return { tag: `W${idx + 1}`, incHours: +(weekBuckets[wk] / 60).toFixed(1), cumHours: toIntHours(cumW), isCurrent: wk === targetStart };
    });

    return {
      weekKey: targetStart,
      totalAllHours: toIntHours(totalAllMins),
      weekHours: toIntHours(weekMins),
      earliestAt: earliest ? new Date(earliest.startedAt) : null,
      firstTitle: firstBn?.title || earliest?.title || null,
      firstChatName: firstChat?.name || null,
      firstColor: colorById(firstChat?.calendarColorId).hex,
      distinctBnCount: Object.keys(bnTotals).length,
      topBns,
      rhythmList,
      dominantRhythm,
      rankedChats,
      dailyPoints,
      allTimeWeeks
    };
  }

  function renderSvgLineChart(points, valKey, labelKey, strokeColor) {
    if (!points.length) {
      return `<div style="height:180px;display:flex;align-items:center;justify-content:center;color:var(--ink3);font-size:13.5px;">Log a few focus blocks to see your trajectory.</div>`;
    }
    const w = 340, h = 180, padX = 24, padY = 22;
    const vals = points.map((p) => p[valKey] || 0);
    const maxV = Math.max(...vals, 1);
    const stepX = points.length > 1 ? (w - padX * 2) / (points.length - 1) : 0;
    const coords = points.map((p, i) => ({
      x: points.length > 1 ? padX + i * stepX : w / 2,
      y: h - padY - ((p[valKey] || 0) / maxV) * (h - padY * 2 - 14),
      label: p[labelKey]
    }));
    const pathD = coords.map((c, i) => `${i === 0 ? "M" : "L"} ${c.x.toFixed(1)} ${c.y.toFixed(1)}`).join(" ");
    return `
      <svg viewBox="0 0 ${w} ${h}" width="100%" height="190" style="overflow:visible;">
        <line x1="${padX}" y1="${h - padY}" x2="${w - padX}" y2="${h - padY}" stroke="var(--sep)" stroke-width="1"/>
        <path d="${pathD}" fill="none" stroke="${strokeColor}" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round"/>
        ${coords.map((c, i) => `
          <circle cx="${c.x.toFixed(1)}" cy="${c.y.toFixed(1)}" r="${i === coords.length - 1 ? 5 : 3.5}" fill="${i === coords.length - 1 ? "var(--green)" : strokeColor}"/>
          <text x="${c.x.toFixed(1)}" y="${h - 4}" fill="var(--ink3)" font-size="10.5" text-anchor="middle">${esc(c.label)}</text>
        `).join("")}
      </svg>
    `;
  }

  function renderNestedCirclesSvg(chats, size = 270) {
    const active = chats.filter((c) => c.allTimeMins > 0).slice(0, 5);
    if (!active.length) {
      return `
        <svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}">
          <circle cx="${size/2}" cy="${size/2}" r="${size*0.42}" fill="none" stroke="var(--sep)" stroke-width="1.5"/>
          <circle cx="${size/2}" cy="${size*0.64}" r="${size*0.28}" fill="none" stroke="var(--sep)" stroke-width="1.5"/>
          <circle cx="${size/2}" cy="${size*0.78}" r="${size*0.14}" fill="none" stroke="var(--sep)" stroke-width="1.5"/>
        </svg>
      `;
    }
    const maxMins = active[0].allTimeMins;
    const maxD = size - 16;
    const cx = size / 2;
    const bottom = size - 8;
    return `
      <svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}">
        ${active.map((c) => {
          const d = Math.max(26, maxD * (c.allTimeMins / maxMins));
          const r = d / 2;
          const cy = bottom - r;
          return `<circle cx="${cx}" cy="${cy.toFixed(1)}" r="${r.toFixed(1)}" fill="${c.color}" fill-opacity="0.22" stroke="${c.color}" stroke-width="1.8"/>`;
        }).join("")}
      </svg>
    `;
  }

  // Screen Renderers
  function renderHome() {
    const today = localDateKey();
    const todayTotalMins = state.sessions
      .filter((s) => s.localDate === today)
      .reduce((sum, s) => sum + (s.totalMinutes || 0), 0);
    const unread = hasUnreadWrapped();

    const orderedHabits = [...state.habits];
    if (state.obsessionHabitId) {
      const idx = orderedHabits.findIndex((h) => h.id === state.obsessionHabitId);
      if (idx > 0) {
        const [pin] = orderedHabits.splice(idx, 1);
        orderedHabits.unshift(pin);
      }
    }

    const cardsHtml = orderedHabits.length === 0
      ? `<div class="empty-goal"><div class="h" style="font-size:16px;color:var(--ink);">No chats yet</div><div style="font-size:13.5px;">Tap + to create your first focus chat.</div></div>`
      : orderedHabits.map((h) => {
          const active = activeSessionFor(h.id);
          const isRunning = active && active.status === "running";
          const hSessions = state.sessions.filter((s) => s.habitId === h.id);
          const todayMins = hSessions.filter((s) => s.localDate === today).reduce((a, s) => a + (s.totalMinutes || 0), 0);
          const col = colorById(h.calendarColorId).hex;
          const useDarkInk = luminance(col) > 0.44;
          const ink = useDarkInk ? "#111111" : "#FFFFFF";
          const mutedInk = useDarkInk ? "rgba(17,17,17,0.66)" : "rgba(255,255,255,0.76)";
          const progress = Math.min(100, Math.round((todayMins / Math.max(1, h.goal || 60)) * 100));
          const isPinned = state.obsessionHabitId === h.id;
          const isShared = Boolean(getSharedLink(h.id));
          const isSelected = isDesktop() &&
            ((route.name === "chat" || route.name === "stats") ? route.habitId === h.id : (route.name === "home" && (lastActiveHabitId || orderedHabits[0]?.id) === h.id));

          return `
            <div class="frosted-chat-card ${isSelected ? "is-active" : ""}" data-open-chat="${esc(h.id)}" style="background:${frostedGradient(col, useDarkInk)};color:${ink};">
              <div class="frosted-card-inner">
                <div class="frosted-card-top">
                  <div class="frosted-card-title">${esc(h.name)}</div>
                  <div class="frosted-card-badges">
                    ${isRunning ? `<span style="width:8px;height:8px;border-radius:50%;background:#4ADE80;border:1.5px solid ${ink};"></span>` : ""}
                    ${isShared ? `<span title="Shared chat" style="font-size:13px;opacity:0.82;">👥</span>` : ""}
                    ${isPinned ? `<span title="Pinned" style="font-size:13px;opacity:0.9;">📌</span>` : ""}
                  </div>
                </div>
                <div class="frosted-card-footer">
                  <div>
                    <div class="frosted-card-label" style="color:${mutedInk};">Goal</div>
                    <div class="frosted-card-val tabular">${esc(formatCompact(h.goal || 60))}</div>
                  </div>
                  <div style="text-align:right;">
                    <div class="frosted-card-label" style="color:${mutedInk};">Today</div>
                    <div class="frosted-card-val tabular">${esc(formatCompact(todayMins))}${!isPinned && todayMins >= (h.goal || 60) ? " ✓" : ""}</div>
                  </div>
                </div>
              </div>
              <div class="frosted-card-progress" style="background:${useDarkInk ? "rgba(17,17,17,0.12)" : "rgba(255,255,255,0.14)"};">
                <div class="frosted-card-progress-fill" style="width:${progress}%;background:${useDarkInk ? "rgba(17,17,17,0.65)" : "rgba(255,255,255,0.68)"};"></div>
              </div>
            </div>
          `;
        }).join("");

    return `
      <div class="home-frosted-stage">
      <header class="home-header">
        <div class="brand-group">
          <img class="zen-wordmark" src="/assets/images/zen_wordmark.png" alt="Zen" style="height:22px;" />
          <span class="daily-hours tabular">${formatHHMM(todayTotalMins)}</span>
        </div>
        <div class="header-actions">
          <a class="apk-download-pill" id="btn-home-apk" href="${APK_DOWNLOAD_URL}" download="Zen.apk" rel="noopener" title="Download Zen Android APK">
            <svg width="12" height="12" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
              <path d="M8 2.5v8.2"/><path d="M4.6 7.5 8 10.9l3.4-3.4"/><path d="M3 13.5h10"/>
            </svg>
            <span class="apk-label-short">APK</span>
            <span class="apk-label-full">Download APK</span>
          </a>
          ${!auth ? `<button class="mini-pill" id="btn-home-signin" style="padding:6px 12px;font-size:12.5px;">Sign in</button>` : ""}
          <button class="icon-btn" id="btn-wrapped" aria-label="Weekly Wrap-Up" style="border:none;background:transparent;">
            <svg width="17" height="17" viewBox="0 0 18 18" fill="none">
              <circle cx="9" cy="9" r="7.5" stroke="currentColor" stroke-width="1.25"/>
              <circle cx="9" cy="11.5" r="5" stroke="currentColor" stroke-width="1.25"/>
              <circle cx="9" cy="13.9" r="2.6" stroke="currentColor" stroke-width="1.25"/>
            </svg>
            ${unread ? `<span class="unread-dot"></span>` : ""}
          </button>
          <button class="icon-btn" id="btn-settings" aria-label="Settings" style="border:none;background:transparent;">
            <svg width="15" height="15" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.35" stroke-linecap="round">
              <line x1="2" y1="4" x2="14" y2="4"/><circle cx="5.5" cy="4" r="1.4" fill="var(--bg)"/>
              <line x1="2" y1="8" x2="14" y2="8"/><circle cx="10.5" cy="8" r="1.4" fill="var(--bg)"/>
              <line x1="2" y1="12" x2="14" y2="12"/><circle cx="6.5" cy="12" r="1.4" fill="var(--bg)"/>
            </svg>
          </button>
        </div>
      </header>
      ${isAndroidBrowser() && !androidBannerDismissed ? `
        <div class="android-app-bar">
          <span style="color:var(--ink2);">Use Zen on Android</span>
          <div class="android-app-bar-actions">
            <a class="android-open-btn" href="${esc(buildAndroidAppIntentUrl(activeIncomingInviteToken))}">Open App</a>
            <button type="button" class="android-bar-dismiss" id="btn-dismiss-android-bar" aria-label="Dismiss">✕</button>
          </div>
        </div>
      ` : ""}
      <main class="frosted-cards-list">${cardsHtml}</main>
      <button class="fab" id="btn-add-chat" aria-label="New chat">+</button>
      </div>
    `;
  }

  function formatDayHeader(dateKey) {
    const todayKey = localDateKey();
    if (dateKey === todayKey) return "Today";
    const y = new Date();
    y.setDate(y.getDate() - 1);
    if (dateKey === localDateKey(y)) return "Yesterday";
    return formatDateShort(dateKey);
  }

  function resolveSessionNote(session) {
    const direct = String(state.sessionBottleneckNotes?.[session.id] || "").trim();
    if (!direct) return "";
    if (state.sessionBottleneckNoteTimes?.[session.id]) return direct;
    const bnId = state.sessionBottlenecks?.[session.id];
    const bn =
      (bnId ? state.bottlenecks.find((b) => b.id === bnId) : null) ||
      state.bottlenecks.find(
        (b) =>
          b.habitId === session.habitId &&
          String(b.title || "").trim().toLowerCase() === String(session.title || "").trim().toLowerCase()
      );
    const bnNotes = String(bn?.solutionNotes || bn?.solution || "").trim();
    if (bnNotes && direct === bnNotes) return "";
    return direct;
  }

  function renderSessionBubble(s, col) {
    const note = resolveSessionNote(s);
    const hasNote = Boolean(note);
    const durLabel = s.isStopwatch && s.status === "running"
      ? "Stopwatch running"
      : `${s.totalMinutes || 0} min`;
    const timeLabel = new Date(s.startedAt).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
    return `
      <div class="session-bubble ${hasNote ? "has-note expanded" : ""}" data-sess-id="${esc(s.id)}" style="${s.status === "running" ? `border-color:${col}77;` : ""}">
        <div class="session-bubble-head">
          <div class="session-bubble-title">${esc(s.title)}</div>
        </div>
        <div class="session-bubble-sub tabular">
          <span>${esc(durLabel)}</span>
          <span style="color:var(--ink3);">${esc(timeLabel)}</span>
        </div>
        ${hasNote ? `<div class="session-bubble-note">${renderFormattedInline(note)}</div>` : ""}
      </div>
    `;
  }

  function openSessionActionsSheet(session) {
    const durLabel = session.isStopwatch && session.status === "running"
      ? "Stopwatch"
      : formatCompact(session.totalMinutes || 0);
    const timeLabel = new Date(session.startedAt).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
    const root = document.getElementById("modal-root");
    root.innerHTML = `
      <div class="sheet-backdrop" id="sheet-bg">
        <div class="sheet" onclick="event.stopPropagation()">
          <div class="sheet-handle"></div>
          <div style="display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:14px;">
            <div class="h" style="font-size:15.5px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${esc(session.title)}</div>
            <span class="tabular" style="font-size:12.5px;color:var(--ink2);flex-shrink:0;">${esc(durLabel)} · ${esc(timeLabel)}</span>
          </div>
          <button type="button" id="sess-act-edit" style="width:100%;text-align:left;padding:13px 4px;border:none;background:transparent;color:var(--ink);font-size:15.5px;cursor:pointer;">Edit Note</button>
          <div class="hairline"></div>
          <button type="button" id="sess-act-del" style="width:100%;text-align:left;padding:13px 4px;border:none;background:transparent;color:var(--red);font-size:15.5px;cursor:pointer;">Delete</button>
        </div>
      </div>
    `;
    root.querySelector("#sheet-bg").onclick = closeModal;
    root.querySelector("#sess-act-edit").onclick = () => openSessionNoteEditorSheet(session);
    root.querySelector("#sess-act-del").onclick = () => {
      state.deletedSessionIds = Array.from(new Set([...(state.deletedSessionIds || []), session.id]));
      state.sessions = (state.sessions || []).filter((x) => x.id !== session.id);
      state.sessionBlocks = (state.sessionBlocks || []).filter((b) => b.sessionId !== session.id);
      delete state.sessionBottlenecks?.[session.id];
      delete state.sessionBottleneckNotes?.[session.id];
      delete state.sessionBottleneckNoteTimes?.[session.id];
      expandedSessionIds.delete(session.id);
      saveState(true);
      closeModal();
      showToast("Block deleted.");
      render();
    };
  }

  function openSessionNoteEditorSheet(session) {
    const linkedBnId = state.sessionBottlenecks?.[session.id];
    const linkedBn = linkedBnId ? state.bottlenecks.find((b) => b.id === linkedBnId) : null;
    const hasExplicit = Boolean(state.sessionBottleneckNoteTimes?.[session.id]);
    let initialNote = String(state.sessionBottleneckNotes?.[session.id] || "");
    if (!hasExplicit && linkedBn && initialNote.trim() === String(linkedBn.solutionNotes || "").trim()) {
      initialNote = "";
    }
    const root = document.getElementById("modal-root");
    root.innerHTML = `
      <div class="sheet-backdrop" id="sheet-bg">
        <div class="sheet" onclick="event.stopPropagation()">
          <div class="sheet-handle"></div>
          <div class="sheet-head">
            <div class="sheet-title" style="font-size:15.5px;">${esc(session.title)}</div>
            <button class="sheet-save" id="sess-note-save">Save</button>
          </div>
          <textarea id="sess-note-ta" class="bio-borderless" rows="5" placeholder="Write notes for this focus session…">${esc(initialNote)}</textarea>
        </div>
      </div>
    `;
    root.querySelector("#sheet-bg").onclick = closeModal;
    const ta = root.querySelector("#sess-note-ta");
    attachAutoListBehavior(ta);
    ta.focus();
    root.querySelector("#sess-note-save").onclick = () => {
      const trimmed = ta.value.trim();
      state.sessionBottleneckNotes = state.sessionBottleneckNotes || {};
      state.sessionBottleneckNoteTimes = state.sessionBottleneckNoteTimes || {};
      if (trimmed) {
        state.sessionBottleneckNotes[session.id] = trimmed;
        if (!state.sessionBottleneckNoteTimes[session.id]) {
          state.sessionBottleneckNoteTimes[session.id] = Date.now();
        }
        expandedSessionIds.add(session.id);
      } else {
        delete state.sessionBottleneckNotes[session.id];
        delete state.sessionBottleneckNoteTimes[session.id];
        expandedSessionIds.delete(session.id);
      }
      saveState(true);
      closeModal();
      render();
    };
  }

  function renderInteractiveNotesHtml(bn) {
    const raw = String(bn.solutionNotes || "");
    if (!raw.trim()) {
      return `<div class="bn-notes" data-edit-bn="${esc(bn.id)}" style="color:var(--ink2);cursor:pointer;">Tap here to write notes or add deadlines.</div>`;
    }
    return raw.split("\n").map((line, idx) => {
      const trimmed = line.trimStart();
      if (trimmed.startsWith("[ ] ") || trimmed.startsWith("[x] ") || trimmed.startsWith("[X] ")) {
        const done = !trimmed.startsWith("[ ] ");
        const text = trimmed.slice(4);
        return `
          <div class="bn-checklist-row ${done ? "done" : ""}" data-check-bn="${esc(bn.id)}" data-check-line="${idx}">
            <span>${done ? "●" : "○"}</span>
            <span>${esc(text)}</span>
          </div>
        `;
      }
      if (!line) return `<div style="height:8px;"></div>`;
      return `<div class="bn-notes" data-edit-bn="${esc(bn.id)}" style="cursor:pointer;margin-bottom:6px;">${esc(line)}</div>`;
    }).join("");
  }

  function renderChat(habitId) {
    const habit = state.habits.find((h) => h.id === habitId);
    if (!habit) { route = { name: "home" }; return renderHome(); }
    const col = colorById(habit.calendarColorId).hex;
    const today = localDateKey();
    const isMember = isMemberSharedChat(habit.id);
    const habitSessions = state.sessions
      .filter((s) => s.habitId === habit.id)
      .sort((a, b) => (a.startedAt || 0) - (b.startedAt || 0));
    const pastSessions = habitSessions.filter((s) => s.localDate !== today);
    const todaySessions = habitSessions.filter((s) => s.localDate === today);
    const pastByDate = {};
    for (const s of pastSessions) {
      if (!pastByDate[s.localDate]) pastByDate[s.localDate] = [];
      pastByDate[s.localDate].push(s);
    }
    const sortedPastDates = Object.keys(pastByDate).sort();
    const active = activeSessionFor(habit.id);
    const activeBns = bottlenecksFor(habit.id).filter(isBnActive);
    const bnMins = bnMinutesForHabit(habit.id);
    const presets = parsePresets(habit.presetsJson);
    if (selectedPresetByHabit[habit.id] === undefined) selectedPresetByHabit[habit.id] = presets[0];
    const selPreset = selectedPresetByHabit[habit.id];
    const pinnedBnId = state.lastBottlenecks[habit.id];
    const pinnedBn = pinnedBnId ? activeBns.find((b) => b.id === pinnedBnId) : null;

    let dockHtml = "";
    if (chatTab === "tracker") {
      if (active && active.status === "running") {
        const now = Date.now();
        if (active.isStopwatch) {
          const sec = Math.max(0, Math.floor((now - active.startedAt) / 1000));
          const mm = String(Math.floor(sec / 60)).padStart(2, "0");
          const ss = String(sec % 60).padStart(2, "0");
          dockHtml = `
            <div class="timer-dock">
              <div class="timer-dock-inner" style="display:flex;align-items:center;justify-content:space-between;gap:12px;">
                <div>
                  <div style="font-size:12.5px;color:var(--ink2);margin-bottom:4px;">${esc(active.title)}</div>
                  <div class="timer-display tabular" id="live-timer">${mm}:${ss}</div>
                </div>
                <button class="mini-pill solid" id="btn-finish-sw" style="padding:10px 18px;font-size:13.5px;">Finish</button>
              </div>
            </div>
          `;
        } else {
          const totalMs = Math.max(1, active.activeBlockEndAt - active.startedAt);
          const pct = Math.min(100, Math.max(0, ((now - active.startedAt) / totalMs) * 100));
          const rem = Math.max(0, Math.ceil((active.activeBlockEndAt - now) / 1000));
          const mm = String(Math.floor(rem / 60)).padStart(2, "0");
          const ss = String(rem % 60).padStart(2, "0");
          dockHtml = `
            <div class="timer-dock">
              <div class="timer-progress-bar" style="width:${pct.toFixed(1)}%;background:${col};"></div>
              <div class="timer-dock-inner">
                <div style="font-size:12.5px;color:var(--ink2);margin-bottom:4px;">${esc(active.title)}</div>
                <div class="timer-display tabular" id="live-timer">${mm}:${ss}</div>
              </div>
            </div>
          `;
        }
      } else if (active && active.status === "awaiting_keep_going") {
        dockHtml = `
          <div class="timer-dock">
            <div class="timer-dock-inner">
              <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:10px;">
                <span class="h" style="font-size:15px;">Total this session: ${active.totalMinutes} min</span>
                <button class="mini-pill" id="btn-close-kg">Done</button>
              </div>
              <div class="preset-row" style="margin-bottom:0;">
                ${[10, 20, 30, 40].map((m) => `<button class="preset-chip tabular" data-kg="${m}">+${m}m</button>`).join("")}
              </div>
            </div>
          </div>
        `;
      } else {
        dockHtml = `
          <div class="timer-dock">
            <div class="timer-dock-inner">
              <button class="bn-chip" id="btn-pick-bn">
                <span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${pinnedBn ? esc(pinnedBn.title) : "Choose bottleneck"}</span>
                <span style="color:var(--ink3);">▾</span>
              </button>
              <div class="preset-row">
                ${presets.map((p) => `<button class="preset-chip tabular ${selPreset === p ? "selected" : ""}" data-preset="${p}">${p === -1 ? "Stopwatch" : formatCompact(p)}</button>`).join("")}
              </div>
              <button class="primary-pill" id="btn-start-timer">Start ${selPreset === -1 ? "Stopwatch" : formatCompact(selPreset)}</button>
            </div>
          </div>
        `;
      }
    }

    const bodyHtml = chatTab === "tracker"
      ? `
          ${sortedPastDates.length > 0 ? `
            <div class="chat-history-section">
              ${sortedPastDates.map((dk) => `
                <div class="chat-date-chip">${esc(formatDayHeader(dk))}</div>
                ${pastByDate[dk].map((s) => renderSessionBubble(s, col)).join("")}
              `).join("")}
            </div>
          ` : ""}
          <div class="chat-today-stage">
            ${todaySessions.length === 0
              ? `<div class="empty-goal"><div class="h" style="font-size:16px;color:var(--ink);">Ready when you are</div><div style="font-size:14px;color:var(--ink2);" class="tabular">Goal: ${habit.goal} min</div></div>`
              : `<div class="chat-date-chip">Today</div>${todaySessions.map((s) => renderSessionBubble(s, col)).join("")}`}
          </div>
        `
      : `
          ${activeBns.length === 0
            ? `<div style="padding:16px 0;color:var(--ink2);font-size:14px;">${isMember ? "No bottlenecks shared with you yet." : "No bottlenecks yet."}</div>`
            : activeBns.map((bn, idx) => {
                const mins = bnMins[bn.id] || 0;
                return `
                  ${idx > 0 ? `<div class="bn-sep-subtle"></div>` : ""}
                  <div class="bn-item" style="border:none;padding:13px 0;">
                    <div class="bn-header" data-open-bn="${esc(bn.id)}">
                      <span class="bn-title">${esc(bn.title)}</span>
                      <span class="bn-time tabular" style="color:${mins > 0 ? "var(--ink)" : "var(--ink3)"};">${esc(formatCompact(mins))}</span>
                    </div>
                  </div>
                `;
              }).join("")}
          ${!isMember ? `
            <div style="display:flex;align-items:center;justify-content:space-between;padding:18px 0;">
              <button id="btn-add-bn" style="border:none;background:transparent;color:var(--ink2);font-size:14px;cursor:pointer;padding:0;">+ Add new bottleneck</button>
              <button id="btn-invite-bn" style="border:none;background:transparent;color:var(--ink2);font-size:13.5px;cursor:pointer;padding:0;">Invite</button>
            </div>
          ` : ""}
        `;

    const todayMins = todaySessions.reduce((sum, s) => {
      if (s.isStopwatch && s.status === "running") {
        const elapsed = Math.floor((Date.now() - s.startedAt) / 60000);
        return sum + Math.max(elapsed, s.totalMinutes || 0);
      }
      return sum + (s.totalMinutes || 0);
    }, 0);
    const goalMins = Math.max(1, habit.goal || 60);
    const ratio = Math.min(1, Math.max(0, todayMins / goalMins));
    const fillPct = todayMins > 0 ? Math.max(2.5, ratio * 100) : 0;
    const remMins = Math.max(0, goalMins - todayMins);
    const goalMet = todayMins >= goalMins;
    const progressStripHtml = chatTab === "tracker"
      ? `
          <div class="goal-progress-strip">
            <div class="goal-progress-top">
              <div class="goal-progress-left tabular"><strong>${esc(formatCompact(todayMins))}</strong></div>
              ${goalMet
                ? `<div class="goal-progress-right met">✓ Goal met</div>`
                : `<div class="goal-progress-right ${todayMins === 0 ? "zero" : ""} tabular">${esc(formatCompact(remMins))} left</div>`}
            </div>
            <div class="goal-progress-track">
              <div class="goal-progress-fill" style="width:${fillPct.toFixed(1)}%;background:${col};"></div>
            </div>
          </div>
        `
      : "";

    return `
      <header class="sub-header">
        <div class="sub-header-left">
          <button class="back-btn desktop-hide-back" id="btn-back" aria-label="Back">‹</button>
          <span class="h" style="font-size:17px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(habit.name)}</span>
        </div>
        <button class="icon-btn" id="btn-chat-stats" aria-label="Info and Stats" style="border:none;background:transparent;">
          <svg width="15" height="15" viewBox="0 0 16 16" fill="currentColor">
            <rect x="2" y="8" width="2.2" height="6" rx="1"/>
            <rect x="6.9" y="4" width="2.2" height="10" rx="1"/>
            <rect x="11.8" y="2" width="2.2" height="12" rx="1"/>
          </svg>
        </button>
      </header>
      <div class="switcher-wrap">
        <div class="switcher" data-tab="${chatTab}">
          <div class="switcher-pill"></div>
          <button class="switcher-btn ${chatTab === "tracker" ? "active" : ""}" data-sw="tracker">Tracker</button>
          <button class="switcher-btn ${chatTab === "bottlenecks" ? "active" : ""}" data-sw="bottlenecks">Bottlenecks</button>
        </div>
      </div>
      ${progressStripHtml}
      <div class="chat-body ${chatTab === "tracker" ? "tracker-feed" : ""}">${bodyHtml}</div>
      ${dockHtml}
    `;
  }

  function renderStats(habitId) {
    const habit = state.habits.find((h) => h.id === habitId);
    if (!habit) { route = { name: "home" }; return renderHome(); }
    const col = colorById(habit.calendarColorId).hex;
    const link = getSharedLink(habit.id);
    const isAdmin = !link || link.role === "admin";
    const members = link?.members || [];
    const hSessions = state.sessions.filter((s) => s.habitId === habit.id && (s.totalMinutes || 0) > 0);
    const refDate = new Date();
    refDate.setDate(refDate.getDate() + statsWeekOffset * 7);
    const wKeys = weekKeysFor(refDate);
    const wSet = new Set(wKeys);
    const weekMins = hSessions.filter((s) => wSet.has(s.localDate)).reduce((a, s) => a + s.totalMinutes, 0);
    const allMins = hSessions.reduce((a, s) => a + s.totalMinutes, 0);
    const overcome = bottlenecksFor(habit.id).filter((b) => b.isOvercome && !b.isArchived);
    const bnMins = bnMinutesForHabit(habit.id);

    const byWeek = {};
    for (const s of hSessions) {
      const wk = weekKeysFor(new Date(s.localDate + "T12:00:00"))[0];
      byWeek[wk] = (byWeek[wk] || 0) + s.totalMinutes;
    }
    const wkPts = Object.keys(byWeek).sort().map((wk, idx) => ({
      tag: `W${idx + 1}`,
      avg: Math.round(byWeek[wk] / 7)
    }));

    return `
      <header class="sub-header">
        <div class="sub-header-left">
          <button class="back-btn" id="btn-stats-back">‹</button>
          <span class="h" style="font-size:17px;">Info &amp; Stats</span>
        </div>
        <button class="mini-pill" id="btn-edit-this-chat">Edit</button>
      </header>
      <div class="settings-wrap" style="padding-top:18px;">
        <div class="stats-card">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:14px;">
            <div>
              <div style="font-size:12.5px;color:var(--ink2);">${statsWeekOffset === 0 ? "This week" : `${Math.abs(statsWeekOffset)}w ago`}</div>
              <div class="h tabular" style="font-size:28px;margin-top:2px;">${formatCompact(weekMins)}</div>
            </div>
            <div style="display:flex;gap:6px;">
              <button class="icon-btn" id="btn-wk-prev">‹</button>
              <button class="icon-btn" id="btn-wk-next" ${statsWeekOffset >= 0 ? "disabled style='opacity:0.35'" : ""}>›</button>
            </div>
          </div>
          <div style="display:flex;justify-content:space-between;font-size:13px;color:var(--ink2);">
            <span>Daily avg: <strong style="color:var(--ink);" class="tabular">${Math.round(weekMins / 7)} min</strong></span>
            <span>All-time: <strong style="color:var(--ink);" class="tabular">${formatCompact(allMins)}</strong></span>
          </div>
        </div>

        <div class="stats-card">
          <div class="h" style="font-size:14.5px;margin-bottom:4px;">All-time weekly progression</div>
          <div style="font-size:12px;color:var(--ink2);margin-bottom:12px;">Each week avg (min/day)</div>
          ${renderSvgLineChart(wkPts, "avg", "tag", col)}
        </div>

        <div class="stats-card">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
            <div class="h" style="font-size:14.5px;">People${members.length ? ` · ${members.length}` : ""}</div>
            ${isAdmin ? `<button class="mini-pill" id="btn-stats-invite" style="padding:5px 12px;font-size:12.5px;">+ Invite</button>` : ""}
          </div>
          ${members.length === 0
            ? `<div style="font-size:13px;color:var(--ink2);line-height:1.45;">Private chat. Create a one-time invite link to share selected bottlenecks with someone while keeping trackers separate.</div>`
            : `
              <div>
                ${members.map((m) => `
                  <div class="people-row" ${isAdmin && m.role !== "admin" ? `data-manage-member="${esc(m.userId)}" style="cursor:pointer;"` : ""}>
                    <div>
                      <div style="font-size:14px;${m.role === "admin" ? "font-family:'ZenHeading',sans-serif;" : ""}">${esc(m.email)}</div>
                      <div style="font-size:12px;color:var(--ink2);margin-top:2px;">${m.role === "admin" ? "Admin · all bottlenecks" : `Member · ${m.bottleneckCount || 0} shared ${(m.bottleneckCount || 0) === 1 ? "bottleneck" : "bottlenecks"}`}</div>
                    </div>
                    ${isAdmin && m.role !== "admin" ? `<span style="color:var(--ink3);">›</span>` : ""}
                  </div>
                `).join("")}
              </div>
              ${!isAdmin ? `<button type="button" id="btn-leave-shared" style="margin-top:12px;border:none;background:transparent;color:var(--red);font-family:'ZenHeading',sans-serif;font-size:13px;cursor:pointer;padding:0;">Leave shared chat</button>` : ""}
            `}
        </div>

        <div class="stats-card">
          <div class="h" style="font-size:14.5px;margin-bottom:10px;">Overcome · ${overcome.length}</div>
          ${overcome.length === 0
            ? `<div style="font-size:13px;color:var(--ink3);">No overcome bottlenecks yet.</div>`
            : overcome.map((b) => `
                <div style="display:flex;justify-content:space-between;align-items:center;padding:8px 0;border-top:0.5px solid var(--sep);">
                  <span style="font-size:14px;">${esc(b.title)}</span>
                  <span class="tabular" style="font-size:12.5px;color:var(--ink2);">${formatCompact(bnMins[b.id] || 0)}</span>
                </div>
              `).join("")}
        </div>
      </div>
    `;
  }

  function renderArchive() {
    const archived = state.bottlenecks
      .filter((b) => b.isArchived)
      .sort((a, b) => (b.archivedAtMs || b.updatedAtMs || 0) - (a.archivedAtMs || a.updatedAtMs || 0));
    return `
      <header class="sub-header">
        <div class="sub-header-left">
          <button class="back-btn" id="btn-archive-back">‹</button>
          <span class="h" style="font-size:17px;">Archive</span>
        </div>
        <span class="tabular" style="font-size:12.5px;color:var(--ink2);">${archived.length || ""}</span>
      </header>
      <div class="settings-wrap" style="padding-top:14px;">
        ${archived.length === 0
          ? `<div style="padding:48px 16px;text-align:center;color:var(--ink2);font-size:14px;">No archived bottlenecks.</div>`
          : archived.map((bn, idx) => {
              const h = state.habits.find((x) => x.id === bn.habitId);
              const col = colorById(h?.calendarColorId).hex;
              return `
                ${idx > 0 ? `<div class="bn-sep-subtle"></div>` : ""}
                <div style="padding:14px 0;">
                  <div style="display:flex;align-items:center;gap:8px;font-size:12.5px;color:var(--ink2);margin-bottom:5px;">
                    <span style="width:7px;height:7px;border-radius:50%;background:${col};"></span>
                    <span>${esc(h?.name || "Chat")}</span>
                  </div>
                  <div class="h" style="font-size:15.5px;">${esc(bn.title)}</div>
                  ${bn.solutionNotes ? `<div style="font-size:13.5px;color:var(--ink2);margin-top:5px;">${esc(bn.solutionNotes.slice(0, 140))}</div>` : ""}
                  <div style="display:flex;gap:22px;margin-top:12px;">
                    <button type="button" data-arch-restore="${esc(bn.id)}" style="border:none;background:transparent;color:var(--ink);font-family:'ZenHeading',sans-serif;font-size:13.5px;cursor:pointer;padding:0;">Restore</button>
                    <button type="button" data-arch-delete="${esc(bn.id)}" style="border:none;background:transparent;color:var(--red);font-family:'ZenHeading',sans-serif;font-size:13.5px;cursor:pointer;padding:0;">Delete</button>
                  </div>
                </div>
              `;
            }).join("")}
      </div>
    `;
  }

  function renderSettings() {
    const isIOS = /iPhone|iPad|iPod/i.test(navigator.userAgent);
    const isStandalone = window.matchMedia("(display-mode: standalone)").matches || navigator.standalone;
    const archivedCount = state.bottlenecks.filter((b) => b.isArchived).length;

    const customEmblemImg = localStorage.getItem("zen_settings_emblem_img") || "";
    const customEmblemLbl = localStorage.getItem("zen_settings_emblem_lbl") || "";
    const emblemSrc = customEmblemImg || "/assets/images/zen_settings_emblem.png";

    return `
      <header class="sub-header">
        <button class="back-btn" id="btn-settings-back">‹</button>
        <span class="tabular" style="font-size:13.5px;color:var(--ink2);">5.1.0</span>
      </header>
      <div class="settings-wrap">
        <div class="settings-title-lg">Settings</div>

        <div style="display:flex;flex-direction:column;align-items:center;margin:8px 0 28px 0;">
          <button type="button" id="btn-settings-emblem" aria-label="Edit emblem" style="position:relative;width:88px;height:88px;padding:0;border:0.8px solid rgba(255,255,255,0.14);border-radius:24px;background:transparent;cursor:pointer;box-shadow:0 8px 20px rgba(0,0,0,0.35);">
            <img src="${esc(emblemSrc)}" alt="Zen" style="width:100%;height:100%;object-fit:cover;border-radius:23px;display:block;" />
            <span style="position:absolute;right:-4px;bottom:-4px;width:24px;height:24px;border-radius:50%;background:var(--elevated);border:2px solid var(--bg);color:var(--ink);font-size:11px;display:flex;align-items:center;justify-content:center;">✎</span>
          </button>
          ${customEmblemLbl ? `<div class="h" style="margin-top:12px;font-size:15.5px;">${esc(customEmblemLbl)}</div>` : ""}
        </div>

        <div class="m3-group">
          <div class="m3-group-title">Account &amp; Sync</div>
          <div class="m3-stack">
            <button class="m3-tile" id="btn-auth-action">
              <div class="m3-tile-text">
                <div class="m3-tile-title">${auth ? "Zen Account" : "Sign in to Zen"}</div>
                <div class="m3-tile-sub">${auth ? esc(auth.user.email) : "Sync across Android, iOS & Web"}</div>
              </div>
              <span class="m3-status-pill ${auth ? "red" : ""}">${auth ? "Sign out" : "Sign in"}</span>
            </button>
            ${auth ? `
              <button class="m3-tile" id="btn-sync-now">
                <div class="m3-tile-text">
                  <div class="m3-tile-title">Sync now</div>
                  <div class="m3-tile-sub">${lastSyncIso ? "Synced with your devices" : "Tap to pull/push latest data"}</div>
                </div>
                <span style="color:var(--ink3);">›</span>
              </button>
            ` : ""}
          </div>
          <div class="m3-footer">Sign in with the same email on Android and Web to keep all chats, bottlenecks, and shared spaces synced.</div>
        </div>

        <div class="m3-group">
          <div class="m3-group-title">Chats</div>
          <div class="m3-stack">
            ${state.habits.map((h) => {
              const c = colorById(h.calendarColorId);
              return `
                <button class="m3-tile" data-edit-habit="${esc(h.id)}">
                  <div style="width:12px;height:12px;border-radius:50%;background:${c.hex};flex-shrink:0;"></div>
                  <div class="m3-tile-text">
                    <div class="m3-tile-title">${esc(h.name)}</div>
                    <div class="m3-tile-sub">${h.goal} min/day · ${c.name}</div>
                  </div>
                  <span style="color:var(--ink3);">›</span>
                </button>
              `;
            }).join("")}
            <button class="m3-tile" id="btn-settings-add-chat">
              <div class="m3-tile-text">
                <div class="m3-tile-title">Add new chat</div>
                <div class="m3-tile-sub">Create a custom focus chat</div>
              </div>
              <span style="color:var(--ink);">+</span>
            </button>
            <button class="m3-tile" id="btn-settings-join-shared">
              <div class="m3-tile-text">
                <div class="m3-tile-title">Join shared chat</div>
                <div class="m3-tile-sub">Paste a one-time invitation link</div>
              </div>
              <span style="color:var(--ink3);">›</span>
            </button>
          </div>
        </div>

        <div class="m3-group">
          <div class="m3-group-title">Archive</div>
          <div class="m3-stack">
            <button class="m3-tile" id="btn-open-archive">
              <div class="m3-tile-text">
                <div class="m3-tile-title">Archived bottlenecks</div>
              </div>
              <span style="color:var(--ink3);">›</span>
            </button>
          </div>
        </div>

        ${isIOS && !isStandalone ? `
          <div class="m3-group">
            <div class="m3-group-title">Install on iPhone</div>
            <div class="m3-stack">
              <div class="m3-tile" style="cursor:default;">
                <div class="m3-tile-text">
                  <div class="m3-tile-title">Add to Home Screen</div>
                  <div class="m3-tile-sub">Tap Safari Share → Add to Home Screen for the full Zen app.</div>
                </div>
              </div>
            </div>
          </div>
        ` : ""}

        <div class="m3-group">
          <div class="m3-group-title">Backup &amp; restore</div>
          <div class="m3-stack">
            <button class="m3-tile" id="btn-export-json">
              <div class="m3-tile-text">
                <div class="m3-tile-title">Export all data as JSON</div>
                <div class="m3-tile-sub">Download or copy a complete local backup</div>
              </div>
              <span style="color:var(--ink3);">›</span>
            </button>
            <button class="m3-tile" id="btn-import-json">
              <div class="m3-tile-text">
                <div class="m3-tile-title">Import from JSON</div>
                <div class="m3-tile-sub">Restore from Android, iOS, or Web JSON backup</div>
              </div>
              <span style="color:var(--ink3);">›</span>
            </button>
          </div>
        </div>

        <div class="m3-group">
          <div class="m3-group-title">Android App</div>
          <div class="m3-stack">
            <a class="m3-tile" href="${APK_DOWNLOAD_URL}" download="Zen.apk" rel="noopener" style="text-decoration:none;color:inherit;">
              <div class="m3-tile-text">
                <div class="m3-tile-title">Download Android APK</div>
                <div class="m3-tile-sub">Latest Zen.apk directly from GitHub Releases</div>
              </div>
              <span class="m3-status-pill">APK</span>
            </a>
            ${isAndroidBrowser() ? `
              <a class="m3-tile" href="${esc(buildAndroidAppIntentUrl(""))}" style="text-decoration:none;color:inherit;">
                <div class="m3-tile-text">
                  <div class="m3-tile-title">Open in Zen App</div>
                  <div class="m3-tile-sub">Switch directly to your installed Android app</div>
                </div>
                <span style="color:var(--ink3);">›</span>
              </a>
            ` : ""}
            <a class="m3-tile" href="${GITHUB_RELEASES_URL}" target="_blank" rel="noopener" style="text-decoration:none;color:inherit;">
              <div class="m3-tile-text">
                <div class="m3-tile-title">GitHub Releases</div>
                <div class="m3-tile-sub">View release notes and all APK downloads</div>
              </div>
              <span style="color:var(--ink3);">›</span>
            </a>
          </div>
        </div>

        <div class="m3-group">
          <div class="m3-group-title">Accessibility</div>
          <div class="m3-stack" style="padding:14px 16px;">
            <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:10px;">
              <span class="m3-tile-title">Text size</span>
              <span class="tabular" id="settings-text-scale-label" style="font-size:14px;color:var(--ink2);">${(() => {
                const s = parseFloat(localStorage.getItem(TEXT_SCALE_KEY) || "1") || 1;
                const p = Math.round(s * 100);
                return p === 100 ? "Default (100%)" : `${p}%`;
              })()}</span>
            </div>
            <div style="display:flex;align-items:center;gap:12px;">
              <span style="font-size:13px;color:var(--ink2);">A</span>
              <input type="range" id="settings-text-scale-slider" min="0" max="5" step="1" value="${(() => {
                const stops = [0.85, 0.92, 1.0, 1.1, 1.2, 1.3];
                const cur = parseFloat(localStorage.getItem(TEXT_SCALE_KEY) || "1") || 1;
                let bi = 2, bd = 99;
                stops.forEach((v, idx) => { const d = Math.abs(v - cur); if (d < bd) { bd = d; bi = idx; } });
                return bi;
              })()}" style="flex:1;accent-color:var(--ink);cursor:pointer;" />
              <span style="font-size:20px;font-weight:500;color:var(--ink);">A</span>
            </div>
          </div>
        </div>

        <div class="m3-group">
          <div class="m3-group-title">About</div>
          <div class="m3-stack">
            <div class="m3-tile" style="cursor:default;">
              <div class="m3-tile-text">
                <div class="m3-tile-title">App version</div>
                <div class="m3-tile-sub">Zen 5.1.0 (Web &amp; Desktop)</div>
              </div>
            </div>
            <button class="m3-tile" id="btn-send-feedback">
              <div class="m3-tile-text">
                <div class="m3-tile-title">Send feedback</div>
              </div>
              <span style="color:var(--ink3);">›</span>
            </button>
          </div>
        </div>
      </div>
    `;
  }

  function renderWrapped() {
    const snap = buildWrappedSnapshot();
    localStorage.setItem(WRAPPED_VIEWED_KEY, snap.weekKey);
    const pDark = posterDark;
    const pInk = pDark ? "#F4F4F6" : "#111114";
    const pSub = pDark ? "#94949E" : "#63636B";

    return `
      <div class="wrapped-overlay" id="wrapped-scroll">
        <button class="icon-btn wrapped-close" id="btn-wrapped-close" aria-label="Close">✕</button>
        <section class="wrapped-page">
          <div>
            <div class="wrapped-hero tabular">${snap.totalAllHours} <span style="font-size:32px;color:var(--ink2);letter-spacing:-0.8px;">${snap.totalAllHours === 1 ? "hour" : "hours"}</span></div>
            <div style="font-size:17px;color:var(--ink2);margin-top:8px;">of conscious time accumulated.</div>
          </div>
          <div style="display:flex;justify-content:center;padding:18px 0;">
            ${renderNestedCirclesSvg(snap.rankedChats, 276)}
          </div>
          <div style="display:flex;flex-wrap:wrap;gap:14px;font-size:13px;color:var(--ink2);">
            ${snap.rankedChats.slice(0, 5).map((c) => `
              <span style="display:inline-flex;align-items:center;gap:6px;">
                <span style="width:8px;height:8px;border-radius:50%;background:${c.color};"></span>
                <span>${esc(c.shortName)} · <strong style="color:var(--ink);" class="tabular">${c.allTimeHours}h</strong></span>
              </span>
            `).join("")}
          </div>
        </section>
        <section class="wrapped-page" style="justify-content:center;gap:18px;">
          <div style="font-size:20px;color:var(--ink2);">This week's conscious time.</div>
          <div class="wrapped-hero tabular">${snap.weekHours} <span style="font-size:32px;color:var(--ink2);letter-spacing:-0.8px;">${snap.weekHours === 1 ? "hour" : "hours"}</span></div>
        </section>
        <section class="wrapped-page" style="justify-content:center;gap:24px;">
          <div class="wrapped-title">Top things you dedicated your time.</div>
          <div>
            ${snap.rankedChats.map((c, idx) => `
              <div style="display:flex;align-items:center;gap:14px;padding:18px 0;${idx > 0 ? "border-top:0.75px solid var(--sep);" : ""}">
                <span class="tabular" style="font-size:14px;color:var(--ink3);width:24px;">${String(idx + 1).padStart(2, "0")}</span>
                <span style="width:12px;height:12px;border-radius:50%;background:${c.color};"></span>
                <span class="h" style="flex:1;font-size:20px;">${esc(c.name)}</span>
                <span class="h tabular" style="font-size:26px;">${c.allTimeHours}h</span>
              </div>
            `).join("")}
          </div>
        </section>
        <section class="wrapped-page" style="justify-content:center;gap:20px;">
          <div class="poster-card ${pDark ? "dark-poster" : "light-poster"}">
            <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:22px;">
              <div style="display:flex;align-items:center;gap:10px;">
                <img src="/assets/images/zen_lotus.png" style="width:26px;height:26px;object-fit:contain;filter:${pDark ? "invert(1)" : "none"};" />
                <img src="/assets/images/zen_wordmark.png" style="height:20px;object-fit:contain;filter:${pDark ? "none" : "brightness(0)"};" />
              </div>
              <span style="font-size:12px;color:${pSub};">Weekly Wrap-Up</span>
            </div>
            <div style="display:flex;justify-content:center;padding:10px 0 18px 0;">
              ${renderNestedCirclesSvg(snap.rankedChats, 190)}
            </div>
            <div style="display:grid;grid-template-columns:1fr 1fr;gap:14px;padding-top:16px;border-top:0.75px solid ${pDark ? "rgba(255,255,255,0.10)" : "rgba(0,0,0,0.09)"};">
              <div><div style="font-size:11.5px;color:${pSub};">Conscious time</div><div class="h tabular" style="font-size:28px;color:${pInk};margin-top:2px;">${snap.totalAllHours}h</div></div>
              <div><div style="font-size:11.5px;color:${pSub};">This week</div><div class="h tabular" style="font-size:28px;color:${pInk};margin-top:2px;">+${snap.weekHours}h</div></div>
              <div><div style="font-size:11.5px;color:${pSub};">Top chat</div><div class="h" style="font-size:17px;color:${pInk};margin-top:4px;">${esc(snap.rankedChats[0]?.name || "—")}</div></div>
              <div><div style="font-size:11.5px;color:${pSub};">Rhythm</div><div class="h" style="font-size:17px;color:${pInk};margin-top:4px;">${snap.dominantRhythm.label}</div></div>
            </div>
          </div>
          <div style="display:flex;gap:10px;">
            <button class="mini-pill" id="btn-poster-theme" style="flex:1;padding:12px;">${pDark ? "Light poster" : "Dark poster"}</button>
            <button class="primary-pill" id="btn-poster-share" style="flex:2;">Share summary</button>
          </div>
        </section>
      </div>
    `;
  }

  function buildAiAnalysisContextWeb(now, sortedSessions, sortedBlocks) {
    const round1 = (n) => Math.round(n * 10) / 10;
    const fmtLocal = (ms) => {
      const d = new Date(ms);
      return `${localDateKey(d)} ${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}`;
    };
    const dailyTarget = Number(state.dailyZenTargetMinutes || 240);
    const habitById = Object.fromEntries((state.habits || []).map((h) => [h.id, h]));
    const bnById = Object.fromEntries((state.bottlenecks || []).map((b) => [b.id, b]));
    const today0 = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const last7 = new Set(Array.from({ length: 7 }, (_, i) => { const d = new Date(today0); d.setDate(d.getDate() - i); return localDateKey(d); }));
    const last30 = new Set(Array.from({ length: 30 }, (_, i) => { const d = new Date(today0); d.setDate(d.getDate() - i); return localDateKey(d); }));

    let allMins = 0, last7Mins = 0, last30Mins = 0;
    const byHour = Array(24).fill(0);
    const byChatAll = {}, byChat7 = {}, byChat30 = {}, byBn = {}, byDay = {}, byDayChat = {}, byDaySessions = {};

    for (const s of sortedSessions) {
      const m = Number(s.totalMinutes || 0);
      allMins += m;
      const dk = s.localDate || localDateKey(new Date(s.startedAt || now.getTime()));
      const hName = habitById[s.habitId]?.name || s.habitId;
      byChatAll[s.habitId] = (byChatAll[s.habitId] || 0) + m;
      if (last7.has(dk)) { last7Mins += m; byChat7[s.habitId] = (byChat7[s.habitId] || 0) + m; }
      if (last30.has(dk)) { last30Mins += m; byChat30[s.habitId] = (byChat30[s.habitId] || 0) + m; }
      const bnId = state.sessionBottlenecks?.[s.id];
      if (bnId) byBn[bnId] = (byBn[bnId] || 0) + m;
      byDay[dk] = (byDay[dk] || 0) + m;
      byDayChat[dk] = byDayChat[dk] || {};
      byDayChat[dk][hName] = (byDayChat[dk][hName] || 0) + m;
      byDaySessions[dk] = byDaySessions[dk] || [];
      byDaySessions[dk].push(s);
      byHour[new Date(s.startedAt || now.getTime()).getHours()] += m;
    }

    const overdue = [], dueToday = [], upcoming = [];
    let completedDeadlinesCount = 0;
    const chatsDetailed = (state.habits || []).map((h) => {
      const hSessions = sortedSessions.filter((s) => s.habitId === h.id);
      const hBns = (state.bottlenecks || []).filter((b) => b.habitId === h.id).map((b) => {
        const prose = [], items = [];
        for (const line of String(b.solutionNotes || "").split("\n")) {
          const tr = line.trimLeft();
          if (tr.startsWith("[ ] ")) items.push({ text: tr.slice(4), done: false });
          else if (tr.startsWith("[x] ") || tr.startsWith("[X] ")) items.push({ text: tr.slice(4), done: true });
          else if (line.trim()) prose.push(line);
        }
        const deadlines = (b.milestones || []).map((ms) => {
          const dLeft = daysUntilDueKey(ms.dueDateKey);
          if (ms.isCompleted) completedDeadlinesCount++;
          else {
            const row = { chatName: h.name, bottleneckTitle: b.title, note: ms.note, dueDate: ms.dueDateKey, daysUntilDue: dLeft };
            if (dLeft < 0) overdue.push(row);
            else if (dLeft === 0) dueToday.push(row);
            else upcoming.push(row);
          }
          return { id: ms.id, note: ms.note, dueDate: ms.dueDateKey, isCompleted: Boolean(ms.isCompleted), daysUntilDue: ms.isCompleted ? null : dLeft };
        });
        const bm = byBn[b.id] || 0;
        return {
          id: b.id, title: b.title,
          status: b.isArchived ? "archived" : (b.isOvercome ? "overcome" : "active"),
          isPinned: state.pinnedBottlenecks?.[h.id] === b.id,
          dedicatedMinutes: bm, dedicatedHours: round1(bm / 60),
          notesProse: prose.join("\n"),
          checklist: { total: items.length, completed: items.filter((x) => x.done).length, items },
          deadlines, photoCount: (b.photoPaths || []).length
        };
      });
      const hm = byChatAll[h.id] || 0;
      return {
        id: h.id, name: h.name, bio: h.purpose || "", dailyGoal: h.goal || 60,
        isPrimaryObsession: state.obsessionHabitId === h.id,
        stats: { allTimeMinutes: hm, allTimeHours: round1(hm / 60), last7DaysMinutes: byChat7[h.id] || 0, last30DaysMinutes: byChat30[h.id] || 0, sessionCount: hSessions.length },
        bottlenecks: hBns,
        sessions: hSessions.map((s) => {
          const note = resolveSessionNote(s);
          const bn = state.sessionBottlenecks?.[s.id] ? bnById[state.sessionBottlenecks[s.id]] : null;
          return {
            id: s.id, localDate: s.localDate, startedAtLocal: fmtLocal(s.startedAt),
            ...(s.endedAt ? { endedAtLocal: fmtLocal(s.endedAt) } : {}),
            durationMinutes: s.totalMinutes || 0, blockCount: s.blockCount || 1,
            mode: s.isStopwatch ? "stopwatch" : "timed", status: s.status, title: s.title,
            ...(bn ? { bottleneckTitle: bn.title } : {}),
            ...(note ? { sessionNote: note } : {})
          };
        })
      };
    });

    const dailyLedger = Object.keys(byDay).sort((a, b) => b.localeCompare(a)).map((dk) => ({
      date: dk, totalMinutes: byDay[dk], totalHours: round1(byDay[dk] / 60),
      hitDailyTarget: byDay[dk] >= dailyTarget,
      minutesByChat: byDayChat[dk] || {},
      sessions: (byDaySessions[dk] || []).map((s) => {
        const note = resolveSessionNote(s);
        return { startTime: fmtLocal(s.startedAt).slice(11), chat: habitById[s.habitId]?.name || s.habitId, title: s.title, durationMinutes: s.totalMinutes || 0, ...(note ? { note } : {}) };
      })
    }));

    return {
      aboutZen: {
        description: "Complete personal focus, habit, bottleneck, note, deadline, and time-tracking export from Zen. Structured for direct AI coaching and behavioral analysis.",
        glossary: {
          chat: "A core life pillar with a daily focus goal in minutes.",
          primaryObsession: "The single chat prioritized for asymmetric deep work.",
          bottleneck: "A high-leverage project or obstacle with notes, checklists, and deadlines.",
          session: "A focus block logged under a chat and optionally a bottleneck."
        }
      },
      profileOverview: {
        exportedAtLocal: fmtLocal(now.getTime()),
        exportedLocalDate: localDateKey(now),
        dailyZenTargetMinutes: dailyTarget,
        primaryObsessionChat: state.obsessionHabitId ? (habitById[state.obsessionHabitId]?.name || state.obsessionHabitId) : null,
        allTimeTotalMinutes: allMins, allTimeTotalHours: round1(allMins / 60),
        totalFocusSessions: sortedSessions.length, totalFocusBlocks: sortedBlocks.length,
        totalActiveDays: Object.values(byDay).filter((v) => v > 0).length,
        last7DaysTotalMinutes: last7Mins, last30DaysTotalMinutes: last30Mins,
        averageDailyMinutesLast30Days: round1(last30Mins / 30),
        minutesByHour0To23: Object.fromEntries(byHour.map((v, h) => [`${String(h).padStart(2, "0")}:00`, v]))
      },
      deadlinesOverview: { overdueCount: overdue.length, dueTodayCount: dueToday.length, upcomingCount: upcoming.length, completedCount: completedDeadlinesCount, overdue, dueToday, upcoming },
      chats: chatsDetailed,
      dailyLedger
    };
  }

  async function exportBackupJson() {
    reconcileTimers();
    if (auth?.token) await syncWithServer({ showFeedback: false });
    const now = new Date();
    const sortedSessions = [...(state.sessions || [])].sort((a, b) => (b.startedAt || 0) - (a.startedAt || 0));
    const sortedBlocks = [...(state.sessionBlocks || [])].sort((a, b) => (b.startedAt || 0) - (a.startedAt || 0));
    const stamp = `${localDateKey(now)}_${String(now.getHours()).padStart(2, "0")}${String(now.getMinutes()).padStart(2, "0")}${String(now.getSeconds()).padStart(2, "0")}`;

    const jsonStr = JSON.stringify(
      {
        exportVersion: 1,
        schemaVersion: 3,
        exportedAt: now.toISOString(),
        exportedLocalDate: localDateKey(now),
        aiAnalysisContext: buildAiAnalysisContextWeb(now, sortedSessions, sortedBlocks),
        ...buildSyncPayloadForServer(),
        sessions: sortedSessions,
        sessionBlocks: sortedBlocks
      },
      null,
      2
    );
    try {
      const blob = new Blob([jsonStr], { type: "application/json" });
      const url = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = `zen_backup_${stamp}.json`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
    } catch {}
    showToast("Backup exported cleanly.");
  }

  function importBackupJson(rawText) {
    const parsed = JSON.parse(rawText);
    if (!parsed || typeof parsed !== "object") throw new Error("Invalid JSON");
    const habits = Array.isArray(parsed.habits)
      ? parsed.habits.filter((h) => h && h.id && (h.type === "timed" || !h.type) && !h.isGroup)
      : [];
    const sessions = Array.isArray(parsed.sessions) ? parsed.sessions : [];
    const sessionBlocks = Array.isArray(parsed.sessionBlocks)
      ? parsed.sessionBlocks
      : Array.isArray(parsed.session_blocks) ? parsed.session_blocks : [];
    const bottlenecks = Array.isArray(parsed.bottlenecks) ? [...parsed.bottlenecks] : [];
    const sessionBottlenecks = { ...(parsed.sessionBottlenecks || {}) };
    const sessionBottleneckNotes = { ...(parsed.sessionBottleneckNotes || {}) };
    const lastBottlenecks = { ...(parsed.lastBottlenecks || {}) };

    const settingsMap = parsed.settings && typeof parsed.settings === "object" && !Array.isArray(parsed.settings)
      ? parsed.settings : {};
    for (const [k, v] of Object.entries(settingsMap)) {
      if (k.startsWith("bottleneck:")) {
        try {
          const item = typeof v === "string" ? JSON.parse(v) : v;
          if (item && item.id && item.habitId && !bottlenecks.some((b) => b.id === item.id)) {
            bottlenecks.push(item);
          }
        } catch {}
      } else if (k.startsWith("session_bottleneck:")) {
        sessionBottlenecks[k.slice("session_bottleneck:".length)] = String(v);
      } else if (k.startsWith("session_bn_note:")) {
        sessionBottleneckNotes[k.slice("session_bn_note:".length)] = String(v);
      } else if (k.startsWith("last_bottleneck:")) {
        lastBottlenecks[k.slice("last_bottleneck:".length)] = String(v);
      }
    }

    if (habits.length === 0 && sessions.length === 0) {
      throw new Error("No Zen chats or sessions found in JSON.");
    }

    state = normalizeState({
      ownerUserId: auth?.user?.id || null,
      updatedAtMs: Date.now(),
      deletedHabitIds: Array.isArray(parsed.deletedHabitIds) ? parsed.deletedHabitIds : [],
      habits: habits.map((h, i) => ({
        id: String(h.id),
        name: String(h.name || "Focus"),
        type: "timed",
        purpose: String(h.purpose || ""),
        goal: Number(h.goal || 45),
        goalUnit: String(h.goalUnit || h.goal_unit || "min"),
        defaultSessionTitle: String(h.defaultSessionTitle || h.default_session_title || h.name || "Focus"),
        calendarColorId: String(h.calendarColorId || h.calendar_color_id || "9"),
        presetsJson: String(h.presetsJson || h.presets_json || JSON.stringify(FLEX_PRESETS)),
        sortOrder: Number(h.sortOrder ?? h.sort_order ?? i + 1),
        createdAt: Number(h.createdAt ?? h.created_at ?? Date.now()),
        updatedAtMs: Date.now(),
        isArchived: Boolean(h.isArchived ?? h.is_archived ?? false)
      })),
      sessions: sessions.map((s) => ({
        id: String(s.id),
        habitId: String(s.habitId || s.habit_id || ""),
        title: String(s.title || "Session"),
        startedAt: Number(s.startedAt ?? s.started_at ?? Date.now()),
        endedAt: s.endedAt ?? s.ended_at ?? null,
        activeBlockEndAt: s.activeBlockEndAt ?? s.active_block_end_at ?? null,
        isStopwatch: Boolean(s.isStopwatch ?? s.is_stopwatch ?? false),
        status: String(s.status || "completed"),
        totalMinutes: Number(s.totalMinutes ?? s.total_minutes ?? 0),
        blockCount: Number(s.blockCount ?? s.block_count ?? 1),
        localDate: String(s.localDate || s.local_date || localDateKey(new Date(Number(s.startedAt ?? s.started_at ?? Date.now()))))
      })),
      sessionBlocks,
      bottlenecks: bottlenecks.map((b) => ({ ...b, solutionNotes: String(b.solutionNotes ?? b.solution ?? "") })),
      sessionBottlenecks,
      sessionBottleneckNotes,
      lastBottlenecks
    });
    lastActiveHabitId = state.habits[0]?.id || null;
    saveState(true);
  }

  function openImportSheet() {
    const root = document.getElementById("modal-root");
    root.innerHTML = `
      <div class="sheet-backdrop" id="sheet-bg">
        <div class="sheet" onclick="event.stopPropagation()">
          <div class="sheet-handle"></div>
          <div class="sheet-head">
            <span class="sheet-title">Import backup</span>
            <button class="sheet-save" id="btn-do-import">Import</button>
          </div>
          <div style="font-size:13.5px;color:var(--ink2);margin-bottom:12px;">Choose a .json backup file or paste exported JSON below.</div>
          <label class="mini-pill" style="display:inline-flex;align-items:center;gap:6px;padding:9px 14px;cursor:pointer;margin-bottom:12px;">
            <span>Choose .json file</span>
            <input type="file" id="import-file-input" accept=".json,application/json" style="display:none;" />
          </label>
          <textarea class="textarea" id="import-json-text" rows="6" placeholder="Paste exported Zen JSON…"></textarea>
        </div>
      </div>
    `;
    document.getElementById("sheet-bg").onclick = closeModal;
    document.getElementById("import-file-input").onchange = async (e) => {
      const f = e.target.files?.[0];
      if (f) document.getElementById("import-json-text").value = await f.text();
    };
    document.getElementById("btn-do-import").onclick = () => {
      const raw = document.getElementById("import-json-text").value.trim();
      if (!raw) return;
      try {
        importBackupJson(raw);
        closeModal();
        showToast("Backup restored cleanly.");
        render();
      } catch (err) {
        showToast(err?.message || "Invalid JSON backup.");
      }
    };
  }

  function render() {
    applyTheme();
    const app = document.getElementById("app");
    if (route.name === "chat" || route.name === "stats") {
      lastActiveHabitId = route.habitId;
    }

    const prevChatBody = document.querySelector(".chat-body");
    const prevScrollTop = prevChatBody ? prevChatBody.scrollTop : null;
    if (route.name === "chat" && route.habitId !== lastScrolledChatId) {
      lastScrolledChatId = route.habitId;
      pendingScrollToToday = true;
    }

    if (isDesktop()) {
      const defaultHabitId =
        (lastActiveHabitId && state.habits.some((h) => h.id === lastActiveHabitId)
          ? lastActiveHabitId
          : state.habits[0]?.id) || null;
      let rightHtml = "";
      if (route.name === "settings") rightHtml = renderSettings();
      else if (route.name === "archive") rightHtml = renderArchive();
      else if (route.name === "stats" && route.habitId) rightHtml = renderStats(route.habitId);
      else if (route.name === "chat" && route.habitId) rightHtml = renderChat(route.habitId);
      else if (defaultHabitId) {
        route = { name: "chat", habitId: defaultHabitId };
        lastActiveHabitId = defaultHabitId;
        rightHtml = renderChat(defaultHabitId);
      } else {
        rightHtml = `<div class="empty-goal" style="margin:auto;"><div class="h" style="font-size:18px;color:var(--ink);">Create your first chat</div><div style="font-size:14px;margin-top:6px;">Click + in the sidebar to begin tracking conscious time.</div></div>`;
      }

      app.innerHTML = `
        <aside class="desktop-sidebar">${renderHome()}</aside>
        <section class="desktop-main">
          <div class="desktop-main-inner">${rightHtml}</div>
        </section>
        ${route.name === "wrapped" ? renderWrapped() : ""}
      `;
    } else {
      if (route.name === "home") app.innerHTML = renderHome();
      else if (route.name === "chat") app.innerHTML = renderChat(route.habitId);
      else if (route.name === "stats") app.innerHTML = renderStats(route.habitId);
      else if (route.name === "settings") app.innerHTML = renderSettings();
      else if (route.name === "archive") app.innerHTML = renderArchive();
      else if (route.name === "wrapped") app.innerHTML = renderWrapped();
    }
    bindEvents();
    const nextChatBody = document.querySelector(".chat-body");
    if (nextChatBody && route.name === "chat" && chatTab === "tracker") {
      if (pendingScrollToToday) {
        pendingScrollToToday = false;
        nextChatBody.scrollTop = nextChatBody.scrollHeight - nextChatBody.clientHeight;
      } else if (prevScrollTop !== null) {
        nextChatBody.scrollTop = prevScrollTop;
      }
    }
  }

  function bindEvents() {
    document.getElementById("btn-dismiss-android-bar")?.addEventListener("click", () => {
      androidBannerDismissed = true;
      render();
    });
    document.getElementById("btn-home-signin")?.addEventListener("click", () => openAuthSheet());
    document.getElementById("btn-settings")?.addEventListener("click", () => { route = { name: "settings" }; render(); });
    document.getElementById("btn-wrapped")?.addEventListener("click", () => { route = { name: "wrapped" }; render(); });
    document.getElementById("btn-add-chat")?.addEventListener("click", () => openChatEditor(null));
    document.querySelectorAll("[data-open-chat]").forEach((el) => {
      el.addEventListener("click", () => {
        chatTab = "tracker";
        pendingScrollToToday = true;
        route = { name: "chat", habitId: el.dataset.openChat };
        render();
      });
    });

    document.querySelectorAll("[data-sess-id]").forEach((el) => {
      const id = el.dataset.sessId;
      let pressTimer = null;
      let longPressed = false;
      const openActions = () => {
        const s = state.sessions.find((x) => x.id === id);
        if (s) openSessionActionsSheet(s);
      };
      el.addEventListener("pointerdown", () => {
        longPressed = false;
        pressTimer = setTimeout(() => {
          longPressed = true;
          openActions();
        }, 480);
      });
      const cancelPress = () => { if (pressTimer) { clearTimeout(pressTimer); pressTimer = null; } };
      el.addEventListener("pointerup", cancelPress);
      el.addEventListener("pointercancel", cancelPress);
      el.addEventListener("pointerleave", cancelPress);
      el.addEventListener("contextmenu", (e) => {
        e.preventDefault();
        cancelPress();
        openActions();
      });
      if (el.hasAttribute("data-toggle-sess")) {
        el.addEventListener("click", () => {
          if (longPressed) { longPressed = false; return; }
          if (expandedSessionIds.has(id)) expandedSessionIds.delete(id);
          else expandedSessionIds.add(id);
          render();
        });
      }
    });

    // Chat events
    document.getElementById("btn-back")?.addEventListener("click", () => { route = { name: "home" }; render(); });
    document.getElementById("btn-chat-stats")?.addEventListener("click", () => {
      statsWeekOffset = 0;
      route = { name: "stats", habitId: route.habitId };
      render();
    });
    document.querySelectorAll("[data-sw]").forEach((btn) => {
      btn.addEventListener("click", () => { chatTab = btn.dataset.sw; render(); });
    });
    document.querySelectorAll("[data-preset]").forEach((btn) => {
      btn.addEventListener("click", () => { selectedPresetByHabit[route.habitId] = Number(btn.dataset.preset); render(); });
    });
    document.getElementById("btn-pick-bn")?.addEventListener("click", () => {
      const h = state.habits.find((x) => x.id === route.habitId);
      if (h) openBottleneckPicker(h);
    });
    document.getElementById("btn-start-timer")?.addEventListener("click", () => {
      const h = state.habits.find((x) => x.id === route.habitId);
      if (h) startTimedSession(h, selectedPresetByHabit[h.id]);
    });
    document.getElementById("btn-finish-sw")?.addEventListener("click", () => {
      const a = activeSessionFor(route.habitId);
      if (a) finishStopwatch(a);
    });
    document.getElementById("btn-close-kg")?.addEventListener("click", () => {
      const a = activeSessionFor(route.habitId);
      if (a) closeSession(a);
    });
    document.querySelectorAll("[data-kg]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const a = activeSessionFor(route.habitId);
        if (a) keepGoing(a, Number(btn.dataset.kg));
      });
    });
    document.getElementById("btn-add-bn")?.addEventListener("click", () => openBottleneckEditor(route.habitId));
    document.getElementById("btn-invite-bn")?.addEventListener("click", () => {
      const h = state.habits.find((x) => x.id === route.habitId);
      if (h) openCreateInviteSheet(h);
    });
    document.querySelectorAll("[data-open-bn]").forEach((el) => {
      el.addEventListener("click", () => {
        const bn = state.bottlenecks.find((b) => b.id === el.dataset.openBn);
        if (bn) openBottleneckEditor(route.habitId, bn);
      });
    });
    document.querySelectorAll("[data-edit-bn]").forEach((el) => {
      el.addEventListener("click", () => {
        const bn = state.bottlenecks.find((b) => b.id === el.dataset.editBn);
        if (bn) openBottleneckEditor(route.habitId, bn);
      });
    });
    document.querySelectorAll("[data-check-bn]").forEach((el) => {
      el.addEventListener("click", async () => {
        const bn = state.bottlenecks.find((b) => b.id === el.dataset.checkBn);
        const lineIdx = Number(el.dataset.checkLine);
        if (!bn) return;
        const lines = String(bn.solutionNotes || "").split("\n");
        if (lineIdx < 0 || lineIdx >= lines.length) return;
        const raw = lines[lineIdx];
        const trimmed = raw.trimStart();
        const indent = raw.slice(0, raw.length - trimmed.length);
        if (trimmed.startsWith("[ ] ")) lines[lineIdx] = `${indent}[x] ${trimmed.slice(4)}`;
        else if (trimmed.startsWith("[x] ") || trimmed.startsWith("[X] ")) lines[lineIdx] = `${indent}[ ] ${trimmed.slice(4)}`;
        bn.solutionNotes = lines.join("\n");
        bn.updatedAtMs = Date.now();
        bn.notesUpdatedAtMs = bn.updatedAtMs;
        saveState(!isMemberSharedChat(bn.habitId));
        render();
        if (getSharedLink(bn.habitId)) await pushSharedBottleneck(bn.habitId, bn);
      });
    });
    document.querySelectorAll("[data-toggle-ms-bn]").forEach((el) => {
      el.addEventListener("click", async () => {
        const bn = state.bottlenecks.find((b) => b.id === el.dataset.toggleMsBn);
        const msId = el.dataset.toggleMsId;
        if (!bn || !Array.isArray(bn.milestones)) return;
        const m = bn.milestones.find((x) => x.id === msId);
        if (!m) return;
        m.isCompleted = !m.isCompleted;
        m.updatedAtMs = Date.now();
        m.completedAtMs = m.isCompleted ? Date.now() : null;
        bn.updatedAtMs = Date.now();
        saveState(!isMemberSharedChat(bn.habitId));
        render();
        if (getSharedLink(bn.habitId)) await pushSharedBottleneck(bn.habitId, bn);
      });
    });
    document.querySelectorAll("[data-view-photo]").forEach((img) => {
      img.addEventListener("click", () => openPhotoOverlay(img.dataset.viewPhoto));
    });
    document.querySelectorAll("[data-focus-bn]").forEach((btn) => {
      btn.addEventListener("click", () => {
        state.lastBottlenecks[route.habitId] = btn.dataset.focusBn;
        saveState(true);
        chatTab = "tracker";
        render();
      });
    });

    // Stats events
    document.getElementById("btn-stats-back")?.addEventListener("click", () => { route = { name: "chat", habitId: route.habitId }; render(); });
    document.getElementById("btn-edit-this-chat")?.addEventListener("click", () => {
      const h = state.habits.find((x) => x.id === route.habitId);
      if (h) openChatEditor(h);
    });
    document.getElementById("btn-stats-invite")?.addEventListener("click", () => {
      const h = state.habits.find((x) => x.id === route.habitId);
      if (h) openCreateInviteSheet(h);
    });
    document.querySelectorAll("[data-manage-member]").forEach((row) => {
      row.addEventListener("click", () => {
        const h = state.habits.find((x) => x.id === route.habitId);
        const link = getSharedLink(route.habitId);
        const m = (link?.members || []).find((x) => x.userId === row.dataset.manageMember);
        if (h && link && m) openManageMemberSheet(h, link, m);
      });
    });
    document.getElementById("btn-leave-shared")?.addEventListener("click", async () => {
      const link = getSharedLink(route.habitId);
      if (!link || !auth?.token) return;
      try {
        await fetch(`/api/shared/spaces/${encodeURIComponent(link.spaceId)}/leave`, {
          method: "POST",
          headers: { Authorization: `Bearer ${auth.token}` }
        });
      } catch {}
      const hid = route.habitId;
      state.deletedHabitIds = Array.from(new Set([...(state.deletedHabitIds || []), hid]));
      state.habits = state.habits.filter((h) => h.id !== hid);
      state.bottlenecks = state.bottlenecks.filter((b) => b.habitId !== hid);
      delete state.sharedLinks[hid];
      saveState(true);
      route = { name: "home" };
      showToast("Left shared chat.");
      render();
    });
    document.getElementById("btn-wk-prev")?.addEventListener("click", () => { statsWeekOffset--; render(); });
    document.getElementById("btn-wk-next")?.addEventListener("click", () => { if (statsWeekOffset < 0) { statsWeekOffset++; render(); } });

    // Archive events
    document.getElementById("btn-archive-back")?.addEventListener("click", () => { route = { name: "settings" }; render(); });
    document.querySelectorAll("[data-arch-restore]").forEach((btn) => {
      btn.addEventListener("click", async () => {
        const bn = state.bottlenecks.find((b) => b.id === btn.dataset.archRestore);
        if (!bn) return;
        const now = Date.now();
        bn.isArchived = false;
        bn.archivedAtMs = null;
        bn.updatedAtMs = now;
        bn.statusUpdatedAtMs = now;
        saveState(true);
        showToast("Restored bottleneck.");
        render();
        if (getSharedLink(bn.habitId)) await pushSharedBottleneck(bn.habitId, bn);
      });
    });
    document.querySelectorAll("[data-arch-delete]").forEach((btn) => {
      btn.addEventListener("click", async () => {
        const id = btn.dataset.archDelete;
        const bn = state.bottlenecks.find((b) => b.id === id);
        if (!bn) return;
        const link = getSharedLink(bn.habitId);
        if (link && link.role === "admin" && auth?.token) {
          try {
            await fetch(
              `/api/shared/spaces/${encodeURIComponent(link.spaceId)}/bottlenecks/${encodeURIComponent(id)}`,
              { method: "DELETE", headers: { Authorization: `Bearer ${auth.token}` } }
            );
          } catch {}
        }
        state.deletedBottleneckIds = Array.from(new Set([...(state.deletedBottleneckIds || []), id]));
        state.bottlenecks = state.bottlenecks.filter((b) => b.id !== id);
        saveState(true);
        showToast("Deleted permanently.");
        render();
      });
    });

    // Settings events
    document.getElementById("btn-settings-back")?.addEventListener("click", () => { route = { name: "home" }; render(); });
    document.getElementById("btn-settings-emblem")?.addEventListener("click", () => {
      const curLbl = localStorage.getItem("zen_settings_emblem_lbl") || "";
      const hasCustom = Boolean(localStorage.getItem("zen_settings_emblem_img") || curLbl);
      const root = document.getElementById("modal-root");
      root.innerHTML = `
        <div class="sheet-backdrop" id="sheet-bg">
          <div class="sheet" onclick="event.stopPropagation()">
            <div class="sheet-handle"></div>
            <div class="sheet-head"><div class="sheet-title">Edit button</div></div>
            <label style="display:block;padding:13px 4px;font-size:15.5px;cursor:pointer;color:var(--ink);">
              Change image
              <input type="file" id="emblem-file-input" accept="image/*" style="display:none;" />
            </label>
            <div class="hairline"></div>
            <div style="padding:12px 4px;">
              <input id="emblem-lbl-input" class="input" placeholder="Name or title…" value="${esc(curLbl)}" />
              <button type="button" id="emblem-lbl-save" class="primary-pill" style="margin-top:10px;">Save name</button>
            </div>
            ${hasCustom ? `<div class="hairline"></div><button type="button" id="emblem-reset" style="width:100%;text-align:left;padding:13px 4px;border:none;background:transparent;color:var(--red);font-size:15.5px;cursor:pointer;">Reset to default</button>` : ""}
          </div>
        </div>
      `;
      root.querySelector("#sheet-bg").onclick = closeModal;
      root.querySelector("#emblem-file-input").onchange = (e) => {
        const file = e.target.files?.[0];
        if (!file) return;
        const reader = new FileReader();
        reader.onload = () => {
          try {
            localStorage.setItem("zen_settings_emblem_img", String(reader.result || ""));
            closeModal();
            render();
          } catch { showToast("Image too large for browser storage."); }
        };
        reader.readAsDataURL(file);
      };
      root.querySelector("#emblem-lbl-save").onclick = () => {
        const v = root.querySelector("#emblem-lbl-input").value.trim();
        if (v) localStorage.setItem("zen_settings_emblem_lbl", v);
        else localStorage.removeItem("zen_settings_emblem_lbl");
        closeModal();
        render();
      };
      root.querySelector("#emblem-reset")?.addEventListener("click", () => {
        localStorage.removeItem("zen_settings_emblem_img");
        localStorage.removeItem("zen_settings_emblem_lbl");
        closeModal();
        render();
      });
    });
    document.getElementById("btn-auth-action")?.addEventListener("click", () => {
      if (auth) {
        auth = null;
        lastSyncIso = null;
        localDirty = false;
        localStorage.removeItem(AUTH_KEY);
        state = createFreshState();
        localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
        lastActiveHabitId = state.habits[0]?.id || null;
        showToast("Signed out. Sign back in anytime to load your data.");
        render();
      } else {
        openAuthSheet();
      }
    });
    document.getElementById("btn-sync-now")?.addEventListener("click", () => syncWithServer({ showFeedback: true, forcePush: localDirty }));
    document.querySelectorAll("[data-edit-habit]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const h = state.habits.find((x) => x.id === btn.dataset.editHabit);
        if (h) openChatEditor(h);
      });
    });
    document.getElementById("btn-settings-add-chat")?.addEventListener("click", () => openChatEditor(null));
    document.getElementById("btn-settings-join-shared")?.addEventListener("click", () => openJoinInviteSheet(""));
    document.getElementById("btn-open-archive")?.addEventListener("click", () => { route = { name: "archive" }; render(); });
    document.getElementById("btn-export-json")?.addEventListener("click", exportBackupJson);
    document.getElementById("btn-import-json")?.addEventListener("click", openImportSheet);
    document.getElementById("settings-text-scale-slider")?.addEventListener("input", (e) => {
      const stops = [0.85, 0.92, 1.0, 1.1, 1.2, 1.3];
      const next = stops[Number(e.target.value) || 2] || 1.0;
      applyTextScale(next);
      const lbl = document.getElementById("settings-text-scale-label");
      const pct = Math.round(next * 100);
      if (lbl) lbl.textContent = pct === 100 ? "Default (100%)" : `${pct}%`;
    });
    document.getElementById("btn-send-feedback")?.addEventListener("click", openFeedbackSheet);

    // Wrapped events
    document.getElementById("btn-wrapped-close")?.addEventListener("click", () => { route = { name: "home" }; render(); });
    document.getElementById("btn-poster-theme")?.addEventListener("click", () => {
      posterDark = !posterDark;
      const scrollEl = document.getElementById("wrapped-scroll");
      const top = scrollEl ? scrollEl.scrollTop : 0;
      render();
      const nextScroll = document.getElementById("wrapped-scroll");
      if (nextScroll) nextScroll.scrollTop = top;
    });
    document.getElementById("btn-poster-share")?.addEventListener("click", async () => {
      const snap = buildWrappedSnapshot();
      const text = `ZEN · Weekly Wrap-Up\n${snap.totalAllHours}h conscious time (+${snap.weekHours}h this week)`;
      if (navigator.share) {
        try { await navigator.share({ title: "Zen Weekly Wrap-Up", text }); return; } catch {}
      }
      try { await navigator.clipboard.writeText(text); showToast("Copied summary to clipboard."); } catch {}
    });
  }

  // Live 1-second ticker
  setInterval(() => {
    const changed = reconcileTimers();
    if (changed) { render(); return; }
    if (route.name === "chat" && chatTab === "tracker") {
      const active = activeSessionFor(route.habitId);
      const el = document.getElementById("live-timer");
      if (active && active.status === "running" && el) {
        const now = Date.now();
        if (active.isStopwatch) {
          const sec = Math.max(0, Math.floor((now - active.startedAt) / 1000));
          el.textContent = `${String(Math.floor(sec / 60)).padStart(2, "0")}:${String(sec % 60).padStart(2, "0")}`;
        } else {
          const rem = Math.max(0, Math.ceil((active.activeBlockEndAt - now) / 1000));
          el.textContent = `${String(Math.floor(rem / 60)).padStart(2, "0")}:${String(rem % 60).padStart(2, "0")}`;
        }
      }
    }
  }, 1000);

  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("/sw.js").catch(() => {});
  }

  let lastWasDesktop = isDesktop();
  window.addEventListener("resize", () => {
    const nowDesktop = isDesktop();
    if (nowDesktop !== lastWasDesktop) {
      lastWasDesktop = nowDesktop;
      render();
    }
  });

  // Auto-sync with Android/iOS when returning to tab or every 20s
  function maybeBackgroundSync() {
    if (!auth?.token || syncing || document.visibilityState === "hidden") return;
    if (Date.now() - lastAutoSyncMs < 8000) return;
    syncWithServer({ showFeedback: false, forcePush: localDirty });
  }
  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "visible") maybeBackgroundSync();
  });
  window.addEventListener("focus", maybeBackgroundSync);
  setInterval(maybeBackgroundSync, 20000);

  // If opened in an Android browser, immediately hand off to the installed Zen app.
  // If not installed, Chrome smoothly follows browser_fallback_url (?web=1) back here.
  function tryAutoOpenAndroidApp() {
    const params = new URLSearchParams(window.location.search);
    const inviteToken = (params.get("invite") || "").trim();
    if (inviteToken) activeIncomingInviteToken = inviteToken;

    if (params.get("web") === "1") {
      try {
        sessionStorage.setItem("zen_stay_web", "1");
        params.delete("web");
        const nextQuery = params.toString();
        const cleanUrl = window.location.pathname + (nextQuery ? `?${nextQuery}` : "") + window.location.hash;
        window.history.replaceState({}, "", cleanUrl);
      } catch {}
      return false;
    }

    if (isAndroidBrowser()) {
      let alreadyTried = false;
      try {
        alreadyTried =
          sessionStorage.getItem("zen_stay_web") === "1" ||
          sessionStorage.getItem("zen_app_handoff_tried") === "1";
      } catch {}
      if (!alreadyTried) {
        try { sessionStorage.setItem("zen_app_handoff_tried", "1"); } catch {}
        window.location.href = buildAndroidAppIntentUrl(inviteToken);
      }
    }
  }

  // Auto-open one-time invitation modal if ?invite=... is in the URL
  function checkIncomingInviteUrl() {
    const params = new URLSearchParams(window.location.search);
    const token = params.get("invite");
    if (token && token.trim()) {
      activeIncomingInviteToken = token.trim();
      try {
        const cleanUrl = window.location.pathname + window.location.hash;
        window.history.replaceState({}, "", cleanUrl);
      } catch {}
      setTimeout(() => openJoinInviteSheet(token.trim()), 150);
    }
  }

  tryAutoOpenAndroidApp();
  reconcileTimers();
  render();
  if (auth?.token) syncWithServer({ showFeedback: false, forcePush: false, forcePullFirst: !localDirty });
  checkIncomingInviteUrl();
})();
