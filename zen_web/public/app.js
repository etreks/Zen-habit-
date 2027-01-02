// Zen v6.0.0 — 05 Galerie Chroma (Production Live Web + Mobile Responsive App)
// Full two-way cloud sync, real-time shared chat & voice message streaming,
// 3D Today's Deadline Cards, Francis Gallery proportional chat squares,
// 2-Window Floating Wrap-Up with full-bleed Share Card, Desktop Open-Space Widgets,
// and Whole-App Autocorrect.
(() => {
  const STORAGE_KEY = "zen_web_state_v1";
  const AUTH_KEY = "zen_web_auth_v1";
  const TEXT_SCALE_KEY = "zen_web_text_scale_v1";
  const AUTOCORRECT_KEY = "zen_web_autocorrect_v1";
  const DESKTOP_WIDGETS_KEY = "zen_web_desktop_widgets_v1";
  const KEEP_GOING_MS = 2 * 60 * 1000;
  const APK_DOWNLOAD_URL = "https://github.com/etreks/Zen-habit-/releases/latest/download/Zen.apk";

  // ── 12 Curated Version 5 Solid Pigments + Full Backwards-Compatible Legacy IDs ──
  const V5_PALETTE = [
    { id: "5",  name: "Cadmium",     hex: "#FFD400" },
    { id: "9",  name: "Ultramarine", hex: "#0047FF" },
    { id: "11", name: "Vermilion",   hex: "#FF3B1F" },
    { id: "3",  name: "Violet",      hex: "#6D28FF" },
    { id: "10", name: "Signal",      hex: "#00C853" },
    { id: "13", name: "Magenta",     hex: "#FF1E8E" },
    { id: "6",  name: "Tangerine",   hex: "#FF5E0F" },
    { id: "7",  name: "Sky Cobalt",  hex: "#527CFF" },
    { id: "19", name: "Cyan",        hex: "#00B8D9" },
    { id: "17", name: "Acid Lime",   hex: "#A3E635" },
    { id: "2",  name: "Forest",      hex: "#0F5132" },
    { id: "8",  name: "Obsidian",    hex: "#09090B" },
  ];

  const LEGACY_COLORS = [
    { id: "12", name: "Berry",      hex: "#E11D48" },
    { id: "4",  name: "Coral",      hex: "#FF6B6B" },
    { id: "14", name: "Amber",      hex: "#FF8A00" },
    { id: "15", name: "Marigold",   hex: "#FFB703" },
    { id: "16", name: "Sun",        hex: "#FFBC0E" },
    { id: "18", name: "Mint",       hex: "#10B981" },
    { id: "20", name: "Cobalt",     hex: "#3B82F6" },
    { id: "1",  name: "Periwinkle", hex: "#6366F1" },
    { id: "21", name: "Iris",       hex: "#8B5CF6" },
    { id: "22", name: "Plum",       hex: "#A855F7" },
    { id: "23", name: "Umber",      hex: "#78350F" },
    { id: "24", name: "Stone",      hex: "#71717A" },
  ];

  const ALL_COLORS = [...V5_PALETTE, ...LEGACY_COLORS];
  const FLEX_PRESETS = [10, 20, 30, 40, -1];
  const DURS = [10, 20, 30, 40, 0];
  const SCALE_STOPS = [0.85, 0.92, 1.0, 1.1, 1.2, 1.3];

  const DEFAULT_HABITS = [
    { id: "deep_work", name: "Deep Work", type: "timed", purpose: "Focus in deliberate blocks without distraction.", goal: 60, goalUnit: "min", defaultSessionTitle: "Deep Work", calendarColorId: "5", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 1, createdAt: 1, isArchived: false },
    { id: "workout",   name: "Workout",   type: "timed", purpose: "Show up daily and move with intention.",         goal: 60, goalUnit: "min", defaultSessionTitle: "Workout",   calendarColorId: "11", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 2, createdAt: 1, isArchived: false },
    { id: "build",     name: "Build",     type: "timed", purpose: "Create, design, and ship meaningful work.",      goal: 60, goalUnit: "min", defaultSessionTitle: "Build",     calendarColorId: "9", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 3, createdAt: 1, isArchived: false },
    { id: "reading",   name: "Reading",   type: "timed", purpose: "Read steadily every day at a calm pace.",        goal: 30, goalUnit: "min", defaultSessionTitle: "Reading",   calendarColorId: "3", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 4, createdAt: 1, isArchived: false },
  ];
  const STARTER_HABIT_IDS = new Set(["deep_work", "workout", "build", "reading"]);

  // ── Whole-App Live Autocorrect (with Instant Backspace Undo) ────────────
  const AC_DICT = {
    i: "I", im: "I'm", ive: "I've", id: "I'd", ill: "I'll",
    dont: "don't", doesnt: "doesn't", didnt: "didn't", cant: "can't",
    wont: "won't", isnt: "isn't", arent: "aren't", wasnt: "wasn't",
    werent: "weren't", havent: "haven't", hasnt: "hasn't", hadnt: "hadn't",
    wouldnt: "wouldn't", couldnt: "couldn't", shouldnt: "shouldn't",
    thats: "that's", theres: "there's", heres: "here's", whats: "what's",
    youre: "you're", theyre: "they're", were: "we're", lets: "let's",
    teh: "the", hte: "the", adn: "and", nad: "and", taht: "that",
    thsi: "this", tihs: "this", wiht: "with", wtih: "with",
    form: "from", fomr: "from", waht: "what", whta: "what",
    woudl: "would", shoudl: "should", coudl: "could",
    becuase: "because", beacuse: "because", becasue: "because",
    recieve: "receive", recieved: "received", beleive: "believe",
    acheive: "achieve", seperate: "separate", definately: "definitely",
    definitly: "definitely", occured: "occurred", untill: "until",
    thier: "their", freind: "friend", wierd: "weird", calender: "calendar",
    tommorow: "tomorrow", tomorow: "tomorrow", tommorrow: "tomorrow",
    yestarday: "yesterday", bottlenekc: "bottleneck", bottlenck: "bottleneck",
    bottlenekcs: "bottlenecks", referesh: "refresh", minimalsitic: "minimalistic",
    writting: "writing", comming: "coming", runing: "running", begining: "beginning",
    enviroment: "environment", knowlege: "knowledge", langauge: "language",
    necesary: "necessary", neccessary: "necessary", recomend: "recommend",
    rememeber: "remember", rythm: "rhythm", scedule: "schedule",
    succesful: "successful", togehter: "together", truely: "truly",
    usally: "usually", wether: "whether", wich: "which", whcih: "which",
    buisness: "business", completly: "completely", concious: "conscious",
    finaly: "finally", immediatly: "immediately", intresting: "interesting",
    probaly: "probably", realy: "really", similiar: "similar",
    studing: "studying", usefull: "useful", ahve: "have", hvae: "have",
    jsut: "just", kwno: "know", liek: "like", mkae: "make",
    peopel: "people", poeple: "people", soem: "some", thakn: "thank",
    thign: "thing", thnik: "think", tiem: "time", wrok: "work",
    yuor: "your", yuo: "you", agian: "again", alwyas: "always",
    beofre: "before", chagne: "change", diferent: "different",
    diffrent: "different", evry: "every", frist: "first", goign: "going",
    littel: "little", mroe: "more", nver: "never", ohter: "other",
    poblem: "problem", rgiht: "right", screne: "screen", smae: "same",
    somthing: "something", stll: "still", sytem: "system",
    todya: "today", toady: "today", updtae: "update", verison: "version",
    wnat: "want", wehn: "when", wher: "where", widgte: "widget",
  };

  function isProseField(el) {
    if (!el || (el.tagName !== "TEXTAREA" && el.tagName !== "INPUT")) return false;
    if (el.readOnly || el.disabled) return false;
    if (el.tagName === "INPUT") {
      const t = (el.getAttribute("type") || "text").toLowerCase();
      if (t !== "text" && t !== "search") return false;
    }
    const id = (el.id || "").toLowerCase();
    if (id.includes("email") || id.includes("link") || id.includes("pass") || id.includes("url") || id.includes("invite")) return false;
    return true;
  }

  function matchCase(orig, target) {
    if (target.startsWith("I'") || target === "I") {
      return orig.length > 1 && orig === orig.toUpperCase() ? target.toUpperCase() : target;
    }
    if (orig.length > 1 && orig === orig.toUpperCase()) return target.toUpperCase();
    if (orig[0] === orig[0].toUpperCase() && orig[0] !== orig[0].toLowerCase()) {
      return target[0].toUpperCase() + target.slice(1);
    }
    return target;
  }

  let autocorrectOn = localStorage.getItem(AUTOCORRECT_KEY) !== "0";
  let acGuard = false;

  function installAutocorrect() {
    document.addEventListener("focusin", (e) => {
      const el = e.target;
      if (!isProseField(el)) return;
      el.setAttribute("spellcheck", autocorrectOn ? "true" : "false");
      el.setAttribute("autocorrect", autocorrectOn ? "on" : "off");
      el.setAttribute("autocapitalize", autocorrectOn ? "sentences" : "off");
    }, true);

    document.addEventListener("keydown", (e) => {
      if (e.key !== "Backspace") return;
      const el = e.target;
      if (!isProseField(el) || !el._lastAc) return;
      const ac = el._lastAc;
      if (el.selectionStart === ac.end && el.selectionEnd === ac.end && el.value.slice(ac.start, ac.end) === ac.replaced) {
        e.preventDefault();
        el._lastAc = null;
        acGuard = true;
        el.value = el.value.slice(0, ac.start) + ac.original + el.value.slice(ac.end);
        const pos = ac.start + ac.original.length;
        el.selectionStart = el.selectionEnd = pos;
        el.dispatchEvent(new Event("input", { bubbles: true }));
        acGuard = false;
        return;
      }
      el._lastAc = null;
    }, true);

    document.addEventListener("input", (e) => {
      if (acGuard || !autocorrectOn) return;
      const el = e.target;
      if (!isProseField(el)) return;
      if (e.inputType && (e.inputType.startsWith("delete") || e.inputType.startsWith("history") || e.inputType === "insertFromPaste")) {
        el._lastAc = null;
        return;
      }
      const pos = el.selectionStart;
      if (typeof pos !== "number" || pos < 2 || pos !== el.selectionEnd) return;
      const val = el.value;
      const boundary = val[pos - 1];
      if (!/[\s.,!?;:]/.test(boundary)) { el._lastAc = null; return; }
      let tokStart = pos - 1;
      while (tokStart > 0 && !/[\s\n]/.test(val[tokStart - 1])) tokStart--;
      const rawTok = val.slice(tokStart, pos - 1);
      if (!rawTok || rawTok.length > 32 || /[0-9@/:\\]/.test(rawTok)) return;
      const m = rawTok.match(/^([*_"'(\[]*)([A-Za-z]+)([*_"'.,)\]]*)$/);
      if (!m) return;
      const [, pre, word, post] = m;
      const lower = word.toLowerCase();
      const beforeTok = val.slice(0, tokStart);
      const atStart = beforeTok.length === 0 || /(?:^|\n)\s*$/.test(beforeTok) || /[.!?]\s+$/.test(beforeTok);
      let fixed = AC_DICT[lower] ? matchCase(word, AC_DICT[lower]) : word;
      if (atStart && fixed[0] === fixed[0].toLowerCase() && fixed[0] !== fixed[0].toUpperCase() && word === lower) {
        fixed = fixed[0].toUpperCase() + fixed.slice(1);
      }
      if (fixed === word) { el._lastAc = null; return; }
      const origFull = rawTok + boundary;
      const replFull = pre + fixed + post + boundary;
      el._lastAc = { start: tokStart, end: tokStart + replFull.length, original: origFull, replaced: replFull };
      acGuard = true;
      el.value = val.slice(0, tokStart) + replFull + val.slice(pos);
      el.selectionStart = el.selectionEnd = tokStart + replFull.length;
      el.dispatchEvent(new Event("input", { bubbles: true }));
      acGuard = false;
    }, true);
  }
  installAutocorrect();

  // ── Utilities ───────────────────────────────────────────────────────────
  function applyTextScale(scale) {
    const clamped = Math.min(1.3, Math.max(0.85, Number(scale) || 1));
    document.documentElement.style.setProperty("--zen-scale", String(clamped));
    try { localStorage.setItem(TEXT_SCALE_KEY, clamped.toFixed(2)); } catch {}
    return clamped;
  }
  let textScale = applyTextScale(parseFloat(localStorage.getItem(TEXT_SCALE_KEY) || "1") || 1);

  const uid = (p = "id") => `${p}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 8)}`;

  function esc(str) {
    return String(str ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  function renderInlineMd(raw) {
    return esc(String(raw || ""))
      .replace(/\*([^\s*](?:[^*\n]*?[^\s*])?)\*/g, "<strong>$1</strong>")
      .replace(/_([^\s_](?:[^_\n]*?[^\s_])?)_/g, "<em>$1</em>")
      .replace(/~([^\s~](?:[^~\n]*?[^\s~])?)~/g, "<s>$1</s>")
      .replace(/`([^`\n]+)`/g, "<code>$1</code>");
  }

  function hexToRgb(hex) {
    const c = String(hex || "#0047FF").replace("#", "");
    const n = parseInt(c.length === 3 ? c.split("").map((x) => x + x).join("") : c, 16);
    return { r: (n >> 16) & 255, g: (n >> 8) & 255, b: n & 255 };
  }

  function inkFor(hex) {
    const { r, g, b } = hexToRgb(hex);
    const toL = (v) => { const s = v / 255; return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4); };
    return (0.2126 * toL(r) + 0.7152 * toL(g) + 0.0722 * toL(b)) > 0.44 ? "#09090B" : "#FFFFFF";
  }

  function colorById(id) {
    const found = ALL_COLORS.find((c) => c.id === String(id)) || V5_PALETTE[1];
    return { ...found, bg: found.hex, ink: inkFor(found.hex) };
  }

  function localDateKey(d = new Date()) {
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
  }

  function addDaysKey(offset) {
    const d = new Date();
    d.setDate(d.getDate() + offset);
    return localDateKey(d);
  }

  function daysUntil(dateKey) {
    const [y, m, d] = String(dateKey || "").split("-").map(Number);
    if (!y || !m || !d) return 9999;
    const now = new Date();
    return Math.round((Date.UTC(y, m - 1, d) - Date.UTC(now.getFullYear(), now.getMonth(), now.getDate())) / 86400000);
  }

  function formatDueShort(dateKey) {
    const d = daysUntil(dateKey);
    if (d < 0) return `Overdue ${Math.abs(d)}d`;
    if (d === 0) return "Today";
    if (d === 1) return "Tomorrow";
    const [y, m, day] = String(dateKey || "").split("-").map(Number);
    if (!y || !m || !day) return String(dateKey || "");
    return new Date(y, m - 1, day).toLocaleDateString("en-US", { month: "short", day: "numeric" });
  }

  function formatDayMon(dateKey) {
    const [, m, d] = String(dateKey || "").split("-").map(Number);
    const mons = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    return d && mons[m - 1] ? `${d} ${mons[m - 1]}` : String(dateKey || "");
  }

  function formatDueFull(dateKey) {
    const [y, m, d] = String(dateKey || "").split("-").map(Number);
    if (!y || !m || !d) return String(dateKey || "");
    return new Date(y, m - 1, d).toLocaleDateString("en-US", { day: "numeric", month: "long", weekday: "long" });
  }

  function formatCompact(mins) {
    const s = Math.max(0, Math.round(mins || 0));
    if (s <= 0) return "0m";
    if (s >= 60) {
      const h = Math.floor(s / 60);
      const m = s % 60;
      return m === 0 ? `${h}h` : `${h}h ${m}m`;
    }
    return `${s}m`;
  }

  function formatHHMM(mins) {
    const s = Math.max(0, Math.round(mins || 0));
    return `${String(Math.floor(s / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")} hr`;
  }

  function formatVoiceSec(sec) {
    const s = Math.max(0, Math.floor(Number(sec) || 0));
    return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
  }

  function extractInviteToken(raw) {
    const t = String(raw || "").trim();
    if (!t) return "";
    try {
      const u = new URL(t);
      const q = u.searchParams.get("invite");
      if (q) return q.trim();
    } catch {}
    const m = t.match(/z5_[A-Za-z0-9_-]+/);
    return m ? m[0] : t;
  }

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

  // ── Persistent State & Cloud Sync (100% compatible with api.mjs & Flutter!) ─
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
      sharedLinks: {},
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
      sharedLinks: s.sharedLinks && typeof s.sharedLinks === "object" ? s.sharedLinks : {},
    };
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
    try { return JSON.parse(localStorage.getItem(AUTH_KEY) || "null"); } catch { return null; }
  }

  function loadDesktopWidgets() {
    try {
      const arr = JSON.parse(localStorage.getItem(DESKTOP_WIDGETS_KEY) || "[]");
      return Array.isArray(arr) ? arr : [];
    } catch { return []; }
  }

  let state = loadState();
  let auth = loadAuth();
  let desktopWidgets = loadDesktopWidgets();
  let syncing = false;
  let syncQueued = false;
  let localDirty = false;
  let lastSyncIso = null;
  let androidBannerDismissed = false;
  let activeIncomingInviteToken = "";
  let toastTimer = null;

  const ui = {
    view: "gallery", // gallery | chat | wrapped | stats
    chatId: null,
    chatTab: "tracker",
    dockHabitId: null,
    dockBnId: null,
    durMin: 20,
    deckIndex: 0,
    flippedId: null,
    modal: null,
    wrapWeekOffset: 0, // 0 = this week, -1 = last week, ...
    wrapSlideIdx: 0,
    armedWidgetId: null,
    wdlIdxByKey: {},
    recordingVoice: false,
    recordingDeadlineVoice: false,
    mediaRecorder: null,
    audioChunks: [],
    playingAudioUrl: null,
    audioEl: null,
    audioProgress: 0,
  };

  function saveDesktopWidgets() {
    try { localStorage.setItem(DESKTOP_WIDGETS_KEY, JSON.stringify(desktopWidgets)); } catch {}
  }

  function toast(msg, undoFn = null) {
    const el = document.getElementById("web-toast");
    if (!el) return;
    el.innerHTML = `<span>${esc(msg)}</span>${undoFn ? `<button id="web-toast-undo" style="text-decoration:underline;font-weight:700;">Undo</button>` : ""}`;
    el.classList.add("show");
    if (undoFn) {
      document.getElementById("web-toast-undo")?.addEventListener("click", () => {
        undoFn();
        el.classList.remove("show");
        render();
      });
    }
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove("show"), undoFn ? 3500 : 2000);
  }

  function isUntouchedStarterState(st) {
    if (!st) return true;
    if ((st.sessions || []).length > 0 || (st.bottlenecks || []).length > 0) return false;
    if ((st.deletedHabitIds || []).length > 0 || (st.deletedBottleneckIds || []).length > 0) return false;
    if (st.sharedLinks && Object.keys(st.sharedLinks).length > 0) return false;
    return (st.habits || []).every((h) => STARTER_HABIT_IDS.has(h.id));
  }

  function getSharedLink(habitId) { return state.sharedLinks?.[habitId] || null; }
  function isMemberSharedChat(habitId) {
    const link = getSharedLink(habitId);
    return Boolean(link && link.role !== "admin");
  }

  function saveState(shouldSync = true) {
    state.updatedAtMs = Date.now();
    try { localStorage.setItem(STORAGE_KEY, JSON.stringify(state)); } catch {}
    if (shouldSync) {
      localDirty = true;
      if (auth?.token) syncWithServer({ showFeedback: false, forcePush: true });
    }
  }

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
          spaceId: sp.id, role: "admin", ownerUserId: sp.ownerUserId, ownerEmail: sp.ownerEmail,
          chatName: sp.chatName, members: sp.members || [], allowedBottleneckIds: sp.allowedBottleneckIds || [],
          updatedAtMs: sp.updatedAtMs || Date.now(),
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
        let localHabitId = Object.keys(state.sharedLinks).find((hid) => state.sharedLinks[hid]?.spaceId === sp.id) || `shared_${sp.id}`;
        let ex = state.habits.find((h) => h.id === localHabitId);
        if (!ex) {
          const maxOrder = state.habits.reduce((m, h) => Math.max(m, h.sortOrder || 0), 0);
          ex = {
            id: localHabitId, name: sp.chatName || "Shared Chat", type: "timed", purpose: sp.chatPurpose || "",
            goal: 60, goalUnit: "min", defaultSessionTitle: sp.chatName || "Shared Chat",
            calendarColorId: sp.calendarColorId || "9", presetsJson: JSON.stringify(FLEX_PRESETS),
            sortOrder: maxOrder + 1, createdAt: Date.now(), updatedAtMs: Date.now(), isArchived: false,
          };
          state.habits.push(ex);
        } else if (sp.chatName && ex.name !== sp.chatName) {
          ex.name = sp.chatName;
          ex.defaultSessionTitle = sp.chatName;
        }
        state.sharedLinks[localHabitId] = {
          spaceId: sp.id, role: "member", ownerUserId: sp.ownerUserId, ownerEmail: sp.ownerEmail,
          chatName: sp.chatName, members: sp.members || [], allowedBottleneckIds: sp.allowedBottleneckIds || [],
          updatedAtMs: sp.updatedAtMs || Date.now(),
        };
        const allowedSet = new Set((sp.bottlenecks || []).map((b) => b.id));
        state.bottlenecks = state.bottlenecks.filter((b) => b.habitId !== localHabitId || allowedSet.has(b.id));
        for (const sbn of sp.bottlenecks || []) {
          const mapped = { ...sbn, habitId: localHabitId };
          const idx = state.bottlenecks.findIndex((b) => b.id === mapped.id);
          if (idx >= 0) state.bottlenecks[idx] = mapped;
          else state.bottlenecks.push(mapped);
        }
      }
    }

    for (const [hid, link] of Object.entries({ ...state.sharedLinks })) {
      if (!activeSpaceIds.has(link.spaceId)) {
        if (link.role !== "admin") state.bottlenecks = state.bottlenecks.filter((b) => b.habitId !== hid);
        delete state.sharedLinks[hid];
      }
    }
  }

  function buildSyncPayload() {
    return {
      ...state,
      bottlenecks: (state.bottlenecks || []).filter((b) => !isMemberSharedChat(b.habitId)),
    };
  }

  async function syncWithServer(opts = {}) {
    const showFeedback = Boolean(opts.showFeedback);
    const forcePullFirst = Boolean(opts.forcePullFirst);
    const forcePush = Boolean(opts.forcePush);
    if (!auth?.token) return;
    if (syncing) { syncQueued = true; return; }
    syncing = true;
    try {
      const userId = auth?.user?.id || null;
      const switched = Boolean(userId && state.ownerUserId && state.ownerUserId !== userId);
      const shouldPullOnly = forcePullFirst || switched || (!state.ownerUserId && isUntouchedStarterState(state)) || (!localDirty && !forcePush);

      if (shouldPullOnly) {
        const res = await fetch("/api/sync", { headers: { Authorization: `Bearer ${auth.token}` } });
        if (res.status === 401) {
          auth = null; localStorage.removeItem(AUTH_KEY);
          if (showFeedback) toast("Session expired — sign in again");
          render(); return;
        }
        if (res.ok) {
          const j = await res.json();
          const remote = j?.data;
          const spaces = j?.sharedSpaces || [];
          const hasRemote = remote && ((remote.habits?.length > 0) || (remote.sessions?.length > 0) || (remote.bottlenecks?.length > 0));
          if (hasRemote || switched || spaces.length > 0) {
            const links = switched ? {} : (state.sharedLinks || {});
            state = normalizeState(hasRemote ? { ...remote, ownerUserId: userId, sharedLinks: links } : { ...createFreshState(), ownerUserId: userId, sharedLinks: links });
            reconcileSharedSpaces(spaces);
            localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
            localDirty = false;
            lastSyncIso = new Date().toISOString();
            if (showFeedback) toast("Synced with your Zen account");
            render(); return;
          }
        }
      }

      const res = await fetch("/api/sync", {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${auth.token}` },
        body: JSON.stringify(buildSyncPayload()),
      });
      if (res.status === 401) {
        auth = null; localStorage.removeItem(AUTH_KEY);
        if (showFeedback) toast("Session expired — sign in again");
        render(); return;
      }
      if (res.ok) {
        const j = await res.json();
        const links = state.sharedLinks || {};
        if (j?.data) state = normalizeState({ ...j.data, ownerUserId: userId, sharedLinks: links });
        if (Array.isArray(j?.sharedSpaces)) reconcileSharedSpaces(j.sharedSpaces);
        localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
        localDirty = false;
        lastSyncIso = new Date().toISOString();
        if (showFeedback) toast("Synced across your devices");
        render();
      }
    } catch {
      if (showFeedback) toast("Offline — saved locally");
    } finally {
      syncing = false;
      if (syncQueued) { syncQueued = false; syncWithServer({ forcePush: localDirty }); }
    }
  }

  async function pushSharedBottleneck(habitId, bn) {
    const link = getSharedLink(habitId);
    if (!link || !auth?.token) return;
    try {
      const res = await fetch(`/api/shared/spaces/${encodeURIComponent(link.spaceId)}/bottlenecks/${encodeURIComponent(bn.id)}`, {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${auth.token}` },
        body: JSON.stringify(bn),
      });
      if (res.ok) {
        const data = await res.json();
        if (data?.bottleneck) {
          const idx = state.bottlenecks.findIndex((b) => b.id === bn.id);
          if (idx >= 0) state.bottlenecks[idx] = { ...data.bottleneck, habitId };
        }
        if (data?.space) reconcileSharedSpaces([data.space]);
        localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
      }
    } catch {}
  }

  // Real-time 4s polling for shared spaces (collaborator voice notes & edits appear live!)
  async function pollActiveSharedSpace() {
    if (!auth?.token) return;
    const activeChatId = ui.modal?.type === "bottleneck"
      ? state.bottlenecks.find((b) => b.id === ui.modal.bnId)?.habitId
      : (ui.view === "chat" ? ui.chatId : null);
    if (!activeChatId) return;
    const link = getSharedLink(activeChatId);
    if (!link?.spaceId) return;
    // Don't clobber active typing
    const focused = document.activeElement;
    const isTyping = focused && (focused.tagName === "TEXTAREA" || focused.tagName === "INPUT");
    try {
      const res = await fetch(`/api/shared/spaces/${encodeURIComponent(link.spaceId)}`, {
        headers: { Authorization: `Bearer ${auth.token}` },
      });
      if (!res.ok) return;
      const data = await res.json();
      if (!data?.space) return;
      const beforeJson = JSON.stringify(state.bottlenecks.filter((b) => b.habitId === activeChatId));
      reconcileSharedSpaces([data.space]);
      const afterJson = JSON.stringify(state.bottlenecks.filter((b) => b.habitId === activeChatId));
      if (beforeJson !== afterJson) {
        localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
        if (!isTyping) render();
      }
    } catch {}
  }

  async function uploadMediaBlob(blob, mimeType) {
    if (!auth?.token) {
      // Offline fallback: inline data URL for small clips/images
      return await new Promise((resolve, reject) => {
        const reader = new FileReader();
        reader.onload = () => resolve(String(reader.result || ""));
        reader.onerror = reject;
        reader.readAsDataURL(blob);
      });
    }
    const b64 = await new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(String(reader.result || ""));
      reader.onerror = reject;
      reader.readAsDataURL(blob);
    });
    const res = await fetch("/api/media/upload", {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${auth.token}` },
      body: JSON.stringify({ dataBase64: b64, contentType: mimeType || blob.type || "application/octet-stream" }),
    });
    const data = await res.json();
    if (!res.ok) throw new Error(data.error || "Upload failed");
    return data.url;
  }

  // ── Audio Playback Engine (plays both local & cloud /api/media/* voice messages!) ──
  function toggleAudioPlay(url) {
    if (!url) return;
    if (ui.playingAudioUrl === url && ui.audioEl) {
      if (!ui.audioEl.paused) {
        ui.audioEl.pause();
        ui.playingAudioUrl = null;
        ui.audioProgress = 0;
        render();
        return;
      }
    }
    if (ui.audioEl) {
      try { ui.audioEl.pause(); } catch {}
      ui.audioEl = null;
    }
    const a = new Audio(url);
    a.crossOrigin = "anonymous";
    ui.audioEl = a;
    ui.playingAudioUrl = url;
    ui.audioProgress = 0;
    a.addEventListener("timeupdate", () => {
      if (a.duration > 0) {
        ui.audioProgress = Math.min(1, a.currentTime / a.duration);
        const fill = document.querySelector(`[data-voice-fill="${CSS.escape(url)}"]`);
        if (fill) fill.style.width = `${(ui.audioProgress * 100).toFixed(1)}%`;
      }
    });
    a.addEventListener("ended", () => {
      ui.playingAudioUrl = null;
      ui.audioProgress = 0;
      render();
    });
    a.addEventListener("error", () => {
      ui.playingAudioUrl = null;
      toast("Could not play voice message");
      render();
    });
    a.play().catch(() => {
      ui.playingAudioUrl = null;
      toast("Tap again to play audio");
      render();
    });
    render();
  }

  // ── Data Helpers ────────────────────────────────────────────────────────
  function getChatsSorted() {
    const list = (state.habits || []).filter((h) => !h.isArchived).slice();
    list.sort((a, b) => {
      if (state.obsessionHabitId === a.id) return -1;
      if (state.obsessionHabitId === b.id) return 1;
      return (a.sortOrder || 0) - (b.sortOrder || 0);
    });
    return list;
  }

  function getChat(id) { return (state.habits || []).find((h) => h.id === id) || getChatsSorted()[0] || null; }
  function isBnActive(b) { return b && !b.isOvercome && !b.isArchived; }

  function getChatBottlenecks(habitId) {
    const pinnedId = state.pinnedBottlenecks?.[habitId];
    return (state.bottlenecks || [])
      .filter((b) => b.habitId === habitId && isBnActive(b))
      .sort((a, b) => {
        if (pinnedId === a.id) return -1;
        if (pinnedId === b.id) return 1;
        return (b.updatedAtMs || b.createdAtMs || 0) - (a.updatedAtMs || a.createdAtMs || 0);
      });
  }

  function getBottleneckMinutes(bnId) {
    let sum = 0;
    for (const s of state.sessions || []) {
      if (state.sessionBottlenecks?.[s.id] === bnId) sum += (s.totalMinutes || 0);
    }
    return sum;
  }

  function getChatTodayMinutes(habitId) {
    const today = localDateKey();
    const now = Date.now();
    let sum = 0;
    for (const s of state.sessions || []) {
      if (s.habitId !== habitId || s.localDate !== today) continue;
      if (s.isStopwatch && s.status === "running") {
        sum += Math.max(s.totalMinutes || 0, Math.floor((now - s.startedAt) / 60000));
      } else {
        sum += (s.totalMinutes || 0);
      }
    }
    return sum;
  }

  function getTodayTotalMinutes() {
    return getChatsSorted().reduce((sum, h) => sum + getChatTodayMinutes(h.id), 0);
  }

  function getActiveRunningSession() {
    return (state.sessions || []).find((s) => s.status === "running" || s.status === "awaiting_keep_going") || null;
  }

  function getTodayDeadlines() {
    const today = localDateKey();
    const list = [];
    for (const h of getChatsSorted()) {
      for (const bn of getChatBottlenecks(h.id)) {
        for (const m of bn.milestones || []) {
          if (m.notCompleted || !m.dueDateKey) continue;
          const d = daysUntil(m.dueDateKey);
          if (d > 0) continue;
          if (m.isCompleted) {
            const doneToday = m.completedAtMs && localDateKey(new Date(m.completedAtMs)) === today;
            if (!doneToday && d < 0) continue;
          }
          const col = colorById(h.calendarColorId);
          list.push({
            id: m.id,
            milestone: m,
            text: (m.note || "").trim() || (m.audioPath ? `Voice message · ${formatVoiceSec(m.audioDurationSec || 1)}` : bn.title),
            dueIso: m.dueDateKey,
            done: Boolean(m.isCompleted),
            bottleneckId: bn.id,
            bottleneckTitle: bn.title,
            chatId: h.id,
            chatName: h.name,
            color: col,
            dueShort: formatDueShort(m.dueDateKey),
            dueFull: formatDueFull(m.dueDateKey),
          });
        }
      }
    }
    list.sort((a, b) => {
      if (a.done !== b.done) return a.done ? 1 : -1;
      return a.dueIso.localeCompare(b.dueIso);
    });
    return list;
  }

  function getAllActiveDeadlines() {
    const list = [];
    for (const h of getChatsSorted()) {
      for (const bn of getChatBottlenecks(h.id)) {
        for (const m of bn.milestones || []) {
          if (m.isCompleted || m.notCompleted || !m.dueDateKey) continue;
          const col = colorById(h.calendarColorId);
          list.push({
            id: m.id, milestone: m,
            text: (m.note || "").trim() || (m.audioPath ? `Voice message · ${formatVoiceSec(m.audioDurationSec || 1)}` : bn.title),
            dueIso: m.dueDateKey, done: false,
            bottleneckId: bn.id, bottleneckTitle: bn.title,
            chatId: h.id, chatName: h.name, color: col,
            dueShort: formatDueShort(m.dueDateKey), dueFull: formatDueFull(m.dueDateKey),
          });
        }
      }
    }
    list.sort((a, b) => a.dueIso.localeCompare(b.dueIso));
    return list;
  }

  // Parse solutionNotes into structured lines for Bottleneck Canvas (matching Flutter's exact syntax!)
  const PHOTO_RE = /^\[\[zen_photo:(.+?)\]\]$/;
  const VOICE_RE = /^\[\[zen_voice:(\d+):(.+?)\]\]$/;

  function parseNotesToBlocks(bn) {
    const blocks = [];
    const seenPhotos = new Set();
    const lines = String(bn.solutionNotes || "").split("\n");
    let textBuf = [];
    const flushText = () => {
      if (!textBuf.length) return;
      const joined = textBuf.join("\n");
      textBuf = [];
      if (joined.trim()) blocks.push({ id: uid("blk"), type: "text", value: joined });
    };
    for (const line of lines) {
      const tr = line.trim();
      if (tr.startsWith("[ ] ")) { flushText(); blocks.push({ id: uid("blk"), type: "check", checked: false, value: tr.slice(4) }); continue; }
      if (tr.startsWith("[x] ") || tr.startsWith("[X] ")) { flushText(); blocks.push({ id: uid("blk"), type: "check", checked: true, value: tr.slice(4) }); continue; }
      const pm = tr.match(PHOTO_RE);
      if (pm) { flushText(); seenPhotos.add(pm[1]); blocks.push({ id: uid("blk"), type: "photo", url: pm[1] }); continue; }
      const vm = tr.match(VOICE_RE);
      if (vm) { flushText(); blocks.push({ id: uid("blk"), type: "voice", durationSec: Number(vm[1]) || 1, url: vm[2] }); continue; }
      textBuf.push(line);
    }
    flushText();
    for (const p of bn.photoPaths || []) {
      if (p && !seenPhotos.has(p)) { seenPhotos.add(p); blocks.push({ id: uid("blk"), type: "photo", url: p }); }
    }
    if (!blocks.length || blocks[blocks.length - 1].type !== "text") {
      blocks.push({ id: uid("blk"), type: "text", value: "" });
    }
    return blocks;
  }

  function serializeBlocksToNotes(blocks) {
    const lines = [];
    const photos = [];
    for (const b of blocks) {
      if (b.type === "text" && b.value && b.value.trim()) lines.push(b.value.trim());
      else if (b.type === "check") lines.push(`${b.checked ? "[x]" : "[ ]"} ${(b.value || "").trim()}`);
      else if (b.type === "photo" && b.url) { lines.push(`[[zen_photo:${b.url}]]`); photos.push(b.url); }
      else if (b.type === "voice" && b.url) lines.push(`[[zen_voice:${Math.max(1, Math.round(b.durationSec || 1))}:${b.url}]]`);
    }
    return { solutionNotes: lines.join("\n"), photoPaths: photos };
  }

  // ── Week Snapshot for 2-Window Floating Wrap-Up ─────────────────────────
  function getWeekSnapshot(weekOffset = 0) {
    const now = new Date();
    const ref = new Date(now.getFullYear(), now.getMonth(), now.getDate() + weekOffset * 7);
    const day = (ref.getDay() + 6) % 7;
    const monday = new Date(ref.getFullYear(), ref.getMonth(), ref.getDate() - day);
    const keys = [];
    for (let i = 0; i < 7; i++) {
      keys.push(localDateKey(new Date(monday.getFullYear(), monday.getMonth(), monday.getDate() + i)));
    }
    const keySet = new Set(keys);
    const sunday = new Date(monday.getFullYear(), monday.getMonth(), monday.getDate() + 6);
    const rangeLabel = `${monday.toLocaleDateString("en-US", { month: "short", day: "numeric" })} — ${sunday.toLocaleDateString("en-US", { month: "short", day: "numeric" })}`;
    const isCurrent = weekOffset === 0;
    const dayBars = keys.map((k) => (state.sessions || []).filter((s) => s.localDate === k).reduce((sum, s) => sum + (s.totalMinutes || 0), 0));
    const weekTotalMin = dayBars.reduce((a, b) => a + b, 0);
    const todayKey = localDateKey();
    const elapsedDays = isCurrent ? Math.max(1, keys.filter((k) => k <= todayKey).length) : 7;
    const dailyAvgMin = Math.round(weekTotalMin / elapsedDays);
    const weekSessions = (state.sessions || []).filter((s) => keySet.has(s.localDate));

    const chats = getChatsSorted();
    const chatMinutes = chats.map((c) => {
      const todayMin = getChatTodayMinutes(c.id);
      const weekMin = weekSessions.filter((s) => s.habitId === c.id).reduce((sum, s) => sum + (s.totalMinutes || 0), 0);
      return { chat: c, todayMin, weekMin };
    }).sort((a, b) => (isCurrent ? b.todayMin - a.todayMin : b.weekMin - a.weekMin));

    const bnMap = new Map();
    for (const s of weekSessions) {
      const bnId = state.sessionBottlenecks?.[s.id];
      const key = bnId || `title:${s.habitId}:${s.title}`;
      const bnObj = bnId ? (state.bottlenecks || []).find((b) => b.id === bnId) : null;
      const cur = bnMap.get(key) || { id: bnId || "", title: bnObj?.title || s.title || "Focus", chatId: s.habitId, minutes: 0 };
      cur.minutes += (s.totalMinutes || 0);
      bnMap.set(key, cur);
    }
    const topBns = [...bnMap.values()].filter((x) => x.minutes > 0).sort((a, b) => b.minutes - a.minutes);
    const focusHeroMin = isCurrent ? getTodayTotalMinutes() : weekTotalMin;

    return { weekOffset, isCurrent, rangeLabel, keys, dayBars, weekTotalMin, dailyAvgMin, blocksCount: weekSessions.length, chatMinutes, topBns, focusHeroMin };
  }

  // ── Bug #1 Fix: Full-Bleed Pure-White #FFFFFF 1080×1080 PNG Share Card ──
  function downloadShareCardPng() {
    const snap = getWeekSnapshot(ui.wrapWeekOffset);
    const canvas = document.createElement("canvas");
    canvas.width = 1080;
    canvas.height = 1080;
    const ctx = canvas.getContext("2d");

    // 100% opaque full-bleed gallery white (ZERO rounded corners -> ZERO corner bleed!)
    ctx.fillStyle = "#FFFFFF";
    ctx.fillRect(0, 0, 1080, 1080);

    // Header: ZEN wordmark (text crisp fallback + image if loaded) & date
    ctx.fillStyle = "#09090B";
    ctx.font = "400 44px 'Galerie Text', Georgia, serif";
    ctx.fillText("ZEN", 84, 128);
    ctx.fillStyle = "#767676";
    ctx.font = "400 24px 'ROM Wide Regular', sans-serif";
    ctx.textAlign = "right";
    ctx.fillText((snap.isCurrent ? formatDueFull(localDateKey()) : snap.rangeLabel).toUpperCase(), 996, 124);
    ctx.textAlign = "left";

    // Concentric pigment focus rings
    const cx = 310, cy = 490;
    const rings = snap.chatMinutes.filter((x) => (snap.isCurrent ? x.todayMin : x.weekMin) > 0).slice(0, 3);
    const ringList = rings.length ? rings : snap.chatMinutes.slice(0, 3);
    ringList.forEach((item, idx) => {
      const r = 190 - idx * 44;
      const denom = Math.max(1, snap.isCurrent ? item.chat.goal : item.chat.goal * 7);
      const val = snap.isCurrent ? item.todayMin : item.weekMin;
      const frac = Math.min(1, Math.max(0.08, val / denom));
      ctx.beginPath();
      ctx.arc(cx, cy, r, 0, Math.PI * 2);
      ctx.strokeStyle = "#EFEFF1";
      ctx.lineWidth = 22;
      ctx.stroke();

      ctx.beginPath();
      ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac);
      ctx.strokeStyle = colorById(item.chat.calendarColorId).bg;
      ctx.lineWidth = 22;
      ctx.lineCap = "round";
      ctx.stroke();
    });

    // Hero hours & deepest bottleneck on right
    ctx.fillStyle = "#767676";
    ctx.font = "400 22px 'ROM Wide Regular', sans-serif";
    ctx.fillText(snap.isCurrent ? "FOCUSED TODAY" : "WEEK TOTAL", 575, 425);

    ctx.fillStyle = "#09090B";
    ctx.font = "400 84px 'Galerie Text', Georgia, serif";
    ctx.fillText(formatHHMM(snap.focusHeroMin), 575, 515);

    if (snap.topBns[0]) {
      ctx.fillStyle = "#767676";
      ctx.font = "400 22px 'ROM Wide Regular', sans-serif";
      ctx.fillText("DEEPEST", 575, 588);
      ctx.fillStyle = "#09090B";
      ctx.font = "italic 400 36px 'Galerie Text', Georgia, serif";
      ctx.fillText(snap.topBns[0].title.slice(0, 26), 575, 636);
    }

    // Bottom pigment chat squares legend
    let lx = 84;
    let ly = 876;
    snap.chatMinutes.slice(0, 4).forEach((item) => {
      const m = snap.isCurrent ? item.todayMin : item.weekMin;
      const col = colorById(item.chat.calendarColorId).bg;
      ctx.fillStyle = col;
      ctx.fillRect(lx, ly - 18, 20, 20);
      ctx.fillStyle = "#09090B";
      ctx.font = "400 26px 'Galerie Text', Georgia, serif";
      const lbl = `${item.chat.name.split(",")[0]} · ${formatCompact(m)}`;
      ctx.fillText(lbl, lx + 32, ly);
      lx += ctx.measureText(lbl).width + 78;
      if (lx > 820) { lx = 84; ly += 48; }
    });

    ctx.fillStyle = "#767676";
    ctx.font = "400 20px 'ROM Wide Regular', sans-serif";
    ctx.fillText("ZEN · LIVE CONSCIOUSLY", 84, 1004);

    canvas.toBlob((blob) => {
      if (!blob) return;
      const file = new File([blob], `zen-${localDateKey()}.png`, { type: "image/png" });
      if (navigator.canShare && navigator.canShare({ files: [file] })) {
        navigator.share({ files: [file], title: "Today's Zen" }).catch(() => {});
      } else {
        const a = document.createElement("a");
        a.href = URL.createObjectURL(blob);
        a.download = `zen-${localDateKey()}.png`;
        a.click();
        toast("Saved full-bleed share card PNG");
      }
    }, "image/png");
  }

  // ── Timer Reconciliation & Actions ──────────────────────────────────────
  function reconcileTimers() {
    const now = Date.now();
    let changed = false;
    for (const s of state.sessions || []) {
      if (s.status === "running" && !s.isStopwatch && s.activeBlockEndAt && now >= s.activeBlockEndAt) {
        s.status = (now - s.activeBlockEndAt > KEEP_GOING_MS) ? "completed" : "awaiting_keep_going";
        s.endedAt = s.activeBlockEndAt;
        s.activeBlockEndAt = null;
        changed = true;
      } else if (s.status === "awaiting_keep_going" && s.endedAt && now - s.endedAt > KEEP_GOING_MS) {
        s.status = "completed";
        changed = true;
      }
    }
    if (changed) saveState(true);
    return changed;
  }

  function startFocusSession(habitId, bnId, mins) {
    const habit = getChat(habitId);
    if (!habit) return;
    if (getActiveRunningSession()) { toast("Finish current focus block first"); return; }
    const now = Date.now();
    const isStopwatch = mins === 0 || mins === -1;
    const duration = isStopwatch ? 0 : mins;
    const bn = bnId ? (state.bottlenecks || []).find((b) => b.id === bnId && isBnActive(b)) : null;
    const s = {
      id: uid("sess"),
      habitId: habit.id,
      title: bn ? bn.title : (habit.defaultSessionTitle || habit.name),
      startedAt: now,
      endedAt: null,
      activeBlockEndAt: isStopwatch ? null : now + duration * 60000,
      isStopwatch,
      status: "running",
      totalMinutes: duration,
      blockCount: 1,
      localDate: localDateKey(new Date(now)),
    };
    state.sessions.push(s);
    if (bn) state.sessionBottlenecks[s.id] = bn.id;
    state.sessionBlocks.push({
      id: uid("blk"), sessionId: s.id, habitId: habit.id, blockIndex: 1,
      durationMinutes: duration, isStopwatch, startedAt: now,
      targetEndAt: isStopwatch ? now : now + duration * 60000, completedAt: null, localDate: s.localDate,
    });
    saveState(true);
    render();
  }

  function plus10ActiveTimer(s) {
    if (!s || s.isStopwatch) return;
    const now = Date.now();
    const baseEnd = (s.status === "running" && s.activeBlockEndAt && s.activeBlockEndAt > now) ? s.activeBlockEndAt : now;
    s.status = "running";
    s.endedAt = null;
    s.activeBlockEndAt = baseEnd + 10 * 60000;
    s.totalMinutes = (s.totalMinutes || 0) + 10;
    s.blockCount = (s.blockCount || 1) + 1;
    state.sessionBlocks.push({
      id: uid("blk"), sessionId: s.id, habitId: s.habitId, blockIndex: s.blockCount,
      durationMinutes: 10, isStopwatch: false, startedAt: now,
      targetEndAt: s.activeBlockEndAt, completedAt: null, localDate: s.localDate,
    });
    saveState(true);
    render();
  }

  function finishActiveTimer(s) {
    if (!s) return;
    const now = Date.now();
    if (s.isStopwatch) {
      s.totalMinutes = Math.max(1, Math.round((now - s.startedAt) / 60000));
    } else if (s.status === "running") {
      const elapsedMin = Math.max(1, Math.round((now - s.startedAt) / 60000));
      s.totalMinutes = Math.min(s.totalMinutes || elapsedMin, elapsedMin);
    }
    s.status = "completed";
    s.endedAt = now;
    s.activeBlockEndAt = null;
    saveState(true);
    toast(`Logged ${formatCompact(s.totalMinutes)}`);
    render();
  }

  function computeClock(s) {
    const now = Date.now();
    if (s.isStopwatch) {
      const sec = Math.max(0, Math.floor((now - s.startedAt) / 1000));
      return { text: `${String(Math.floor(sec / 60)).padStart(2, "0")}:${String(sec % 60).padStart(2, "0")}`, pct: 0 };
    }
    if (s.status === "awaiting_keep_going" || !s.activeBlockEndAt) return { text: "00:00", pct: 100 };
    const rem = Math.max(0, Math.ceil((s.activeBlockEndAt - now) / 1000));
    const total = Math.max(60, (s.totalMinutes || 1) * 60);
    const pct = Math.min(100, Math.max(0, ((total - rem) / total) * 100));
    return { text: `${String(Math.floor(rem / 60)).padStart(2, "0")}:${String(rem % 60).padStart(2, "0")}`, pct };
  }

  // ── Render: 3D Deadline Deck ────────────────────────────────────────────
  function plateStyle(offset, visible) {
    const isMob = window.innerWidth <= 720;
    const step = isMob ? 18 : 26;
    if (offset >= visible) {
      return { transform: `translate3d(0,${visible * step}px,0) scale(${(1 - visible * 0.052).toFixed(4)})`, opacity: "0", zIndex: "1", pointerEvents: "none" };
    }
    return { transform: `translate3d(0,${offset * step}px,0) scale(${(1 - offset * 0.052).toFixed(4)})`, opacity: Math.max(0.45, 1 - offset * 0.16).toFixed(2), zIndex: String(20 - offset), pointerEvents: "auto" };
  }

  function renderDeadlineDeckInner() {
    const list = getTodayDeadlines();
    if (!list.length) {
      return `<div style="padding:36px 0;text-align:center;"><div class="kicker" style="opacity:0.5;">Nothing due today</div></div>`;
    }
    const n = list.length;
    const idx = ((ui.deckIndex % n) + n) % n;
    const visible = Math.min(n, 4);
    const isMob = window.innerWidth <= 720;

    return `<div class="dl-stage" id="web-dl-stage">${list.map((dl, i) => {
      const offset = (i - idx + n) % n;
      const isFront = offset === 0;
      const flipped = isFront && ui.flippedId === dl.id;
      const st = plateStyle(offset, visible);
      const faceBg = dl.done ? "#E4E4E7" : dl.color.bg;
      const faceInk = dl.done ? "#63636A" : dl.color.ink;
      const backDate = isMob ? formatDayMon(dl.dueIso) : dl.dueFull;

      return `
        <article class="dl-plate ${isFront ? "front" : ""} ${flipped ? "flipped" : ""} ${dl.done ? "is-done" : ""}"
          data-dl-id="${esc(dl.id)}" data-bn-id="${esc(dl.bottleneckId)}" data-chat-id="${esc(dl.chatId)}"
          data-done="${dl.done ? "1" : "0"}" data-card-idx="${i}" data-offset="${offset}"
          style="transform:${st.transform};opacity:${st.opacity};z-index:${st.zIndex};pointer-events:${st.pointerEvents};">
          <div class="dl-lift"><div class="dl-inner">
            <div class="dl-face dl-front" style="background:${faceBg};color:${faceInk};">
              <div class="dl-head">
                <span class="dl-label" style="min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(dl.chatName)}</span>
                <span class="dl-label" style="min-width:0;max-width:46%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;text-align:right;">${esc(dl.bottleneckTitle)}</span>
              </div>
              <div style="display:flex;flex-direction:column;gap:10px;">
                <div class="dl-title">${esc(dl.text)}</div>
                <div style="display:flex;justify-content:flex-start;">
                  <span class="dl-label tabular" style="opacity:0.68;">${dl.done ? "✓ Completed" : esc(dl.dueShort)}</span>
                </div>
              </div>
              <div class="dl-swipe-veil">Complete</div>
            </div>
            <div class="dl-face dl-back">
              <div>
                <div class="dl-head">
                  <span class="dl-label" style="color:rgba(255,255,255,0.72);opacity:1;">${esc(dl.chatName)}</span>
                  <span class="dl-label tabular" style="color:rgba(255,255,255,0.68);opacity:1;">${esc(backDate)}</span>
                </div>
                <div class="dl-title" style="margin-top:10px;color:#FFFFFF;">${esc(dl.text)}</div>
              </div>
              <div style="display:flex;gap:8px;">
                <button class="luke-btn sm" data-dl-done="${esc(dl.chatId)}:${esc(dl.bottleneckId)}:${esc(dl.id)}" style="background:rgba(255,255,255,0.16);color:#FFFFFF;">${dl.done ? "Undo" : "Complete"}</button>
                <button class="luke-btn sm" data-dl-open="${esc(dl.chatId)}:${esc(dl.bottleneckId)}" style="background:#FFFFFF;color:#09090B;">Open</button>
              </div>
            </div>
          </div></div>
        </article>
      `;
    }).join("")}</div>`;
  }

  function syncDeckInPlace() {
    const stage = document.getElementById("web-dl-stage");
    if (!stage) return;
    const plates = [...stage.querySelectorAll(".dl-plate")];
    const n = plates.length;
    if (!n) return;
    const idx = ((ui.deckIndex % n) + n) % n;
    const visible = Math.min(n, 4);
    plates.forEach((p) => {
      const i = Number(p.dataset.cardIdx);
      const offset = (i - idx + n) % n;
      const st = plateStyle(offset, visible);
      p.dataset.offset = String(offset);
      p.classList.toggle("front", offset === 0);
      p.classList.toggle("flipped", offset === 0 && ui.flippedId === p.dataset.dlId);
      p.style.transform = st.transform;
      p.style.opacity = st.opacity;
      p.style.zIndex = st.zIndex;
      p.style.pointerEvents = st.pointerEvents;
    });
  }

  // ── Render: Desktop Open-Space Widgets ──────────────────────────────────
  function renderWidgetCard(cfgOrType, mode = "gallery") {
    const isHome = mode === "home";
    const cfg = typeof cfgOrType === "string" ? { id: cfgOrType, type: cfgOrType, chatId: null, bottleneckId: null } : cfgOrType;
    const type = cfg.type;
    const chats = getChatsSorted();
    const targetChat = cfg.chatId ? getChat(cfg.chatId) : chats[0];
    const targetCol = targetChat ? colorById(targetChat.calendarColorId) : colorById("5");
    const bns = targetChat ? getChatBottlenecks(targetChat.id) : [];
    const targetBn = cfg.bottleneckId ? (state.bottlenecks || []).find((b) => b.id === cfg.bottleneckId) : bns[0];
    const armed = mode === "gallery" && ui.armedWidgetId === type;
    const pinnedCount = desktopWidgets.filter((w) => w.type === type).length;

    const overlay = armed ? `
      <div class="web-widget-veil">
        <button class="web-widget-plus" data-w-add="${type}" aria-label="Add to Home">+</button>
      </div>
    ` : (mode === "gallery" && pinnedCount > 0 ? `<span style="position:absolute;top:10px;right:10px;padding:3px 8px;border-radius:999px;background:rgba(9,9,11,0.08);font-family:var(--font-btn);font-size:0.62em;">On Home${pinnedCount > 1 ? ` · ${pinnedCount}` : ""}</span>` : (isHome ? `<button class="web-hw-rm" data-w-rm="${esc(cfg.id)}">×</button>` : ""));

    const attr = mode === "gallery" ? `data-w-arm="${type}"` : "";

    if (type === "deadline-deck") {
      const pool = getTodayDeadlines();
      const cards = pool.length ? pool : getAllActiveDeadlines();
      const stageKey = `${mode}:${cfg.id}`;
      const n = cards.length;
      const curIdx = n ? ((ui.wdlIdxByKey[stageKey] || 0) % n + n) % n : 0;
      const showN = Math.min(n, 4);
      return `
        <div class="web-widget-tile web-wdl-tile" ${attr}>
          <div class="web-wdl-stage" data-wdl-stage="${esc(stageKey)}" data-wdl-count="${n}" data-wdl-armed="${armed ? "1" : "0"}">
            ${!n ? `<div style="height:100%;display:flex;align-items:center;justify-content:center;border-radius:2px;background:var(--pill-bg);"><span class="kicker" style="opacity:0.55;">No deadlines</span></div>` : cards.map((dl, i) => {
              const offset = (i - curIdx + n) % n;
              const bg = dl.done ? "#E4E4E7" : dl.color.bg;
              const ink = dl.done ? "#63636A" : dl.color.ink;
              const y = Math.min(offset, showN) * 20;
              const sc = (1 - Math.min(offset, showN) * 0.05).toFixed(4);
              const op = offset >= showN ? 0 : Math.max(0.45, 1 - offset * 0.16).toFixed(2);
              return `
                <div class="web-wdl-card" data-wdl-i="${i}" style="background:${bg};color:${ink};transform:translate3d(0,${y}px,0) scale(${sc});opacity:${op};z-index:${20 - offset};">
                  <div class="dl-head">
                    <span class="dl-label" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(dl.chatName)}</span>
                    <span class="dl-label" style="max-width:46%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;text-align:right;">${esc(dl.bottleneckTitle)}</span>
                  </div>
                  <div style="display:flex;flex-direction:column;gap:10px;">
                    <div class="dl-title">${esc(dl.text)}</div>
                    <span class="dl-label tabular" style="opacity:0.68;">${dl.done ? "✓ Completed" : esc(dl.dueShort)}</span>
                  </div>
                </div>
              `;
            }).join("")}
          </div>
          ${overlay}
        </div>
      `;
    }
    if (type === "today-hours") {
      const mins = cfg.chatId ? getChatTodayMinutes(cfg.chatId) : getTodayTotalMinutes();
      return `<div class="web-widget-tile" ${attr}><div class="kicker">${esc(cfg.chatId && targetChat ? targetChat.name.split(",")[0] : "Today")}</div><div class="tabular" style="font-family:var(--font-display);font-size:2em;margin-top:16px;line-height:1;">${formatHHMM(mins).replace(" hr", "")}</div><div class="kicker" style="margin-top:6px;">${cfg.chatId ? "Today" : "All chats"}</div>${overlay}</div>`;
    }
    if (type === "next-deadline") {
      const dl = getAllActiveDeadlines()[0];
      const bg = dl ? dl.color.bg : targetCol.bg;
      const ink = dl ? dl.color.ink : targetCol.ink;
      return `<div class="web-widget-tile" ${attr} style="background:${bg};color:${ink};"><div class="dl-label">${dl ? esc(dl.dueShort) : "Deadlines"}</div><div style="font-family:var(--font-display);font-size:1.05em;line-height:1.22;margin-top:14px;">${dl ? esc(dl.text) : "All clear"}</div>${overlay}</div>`;
    }
    if (type === "quick-focus") {
      return `
        <div class="web-widget-tile" ${attr} style="display:flex;align-items:center;justify-content:space-between;gap:12px;">
          <div style="min-width:0;">
            <div class="kicker" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(targetChat?.name || "Zen")}</div>
            <div style="font-family:var(--font-display);font-size:1.12em;margin-top:5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(targetBn?.title || targetChat?.name || "Focus")}</div>
          </div>
          <button class="bar-sq-start" ${isHome && targetChat ? `data-wh-play="${esc(targetChat.id)}:${esc(targetBn?.id || "")}"` : ""} style="background:${targetCol.bg};color:${targetCol.ink};">▶</button>
          ${overlay}
        </div>
      `;
    }
    if (type === "week-rhythm") {
      const snap = getWeekSnapshot(0);
      const mx = Math.max(45, ...snap.dayBars);
      return `
        <div class="web-widget-tile" ${attr}>
          <div class="kicker" style="margin-bottom:14px;">7-Day Rhythm</div>
          <div style="height:54px;display:grid;grid-template-columns:repeat(7,1fr);gap:8px;align-items:end;">
            ${snap.dayBars.map((v, i) => `<div style="height:${Math.max(12, Math.round((v / mx) * 100))}%;background:${i === 6 ? targetCol.bg : "rgba(9,9,11,0.12)"};border-radius:2px;"></div>`).join("")}
          </div>
          ${overlay}
        </div>
      `;
    }
    return "";
  }

  function renderDesktopHomeWidgets(zone) {
    if (!desktopWidgets.length) return "";
    const leftPool = [], rightPool = [];
    desktopWidgets.forEach((w) => {
      if (w.type !== "deadline-deck" && leftPool.length < 2) leftPool.push(w);
      else rightPool.push(w);
    });
    const pick = zone === "left" ? leftPool : rightPool;
    if (!pick.length) return "";
    const small = pick.filter((w) => w.type === "today-hours" || w.type === "next-deadline");
    const wide = pick.filter((w) => w.type !== "today-hours" && w.type !== "next-deadline");
    return `
      <div class="web-home-widgets ${zone === "right" ? "canvas-floor" : ""}">
        ${small.length ? `<div style="display:grid;grid-template-columns:${small.length >= 2 ? "1fr 1fr" : "1fr"};gap:12px;">${small.map((w) => renderWidgetCard(w, "home")).join("")}</div>` : ""}
        ${wide.map((w) => renderWidgetCard(w, "home")).join("")}
      </div>
    `;
  }

  // ── Render: Wrap-Up & Stats Slides ──────────────────────────────────────
  function getWrappedSlides() {
    const snap = getWeekSnapshot(ui.wrapWeekOffset);
    const maxBar = Math.max(60, ...snap.dayBars);
    const dayLbls = snap.isCurrent ? ["M", "T", "W", "T", "F", "S", "T"] : ["M", "T", "W", "T", "F", "S", "S"];
    const maxChatMin = Math.max(30, ...snap.chatMinutes.map((x) => (snap.isCurrent ? x.todayMin : x.weekMin)));
    const topBn = snap.topBns[0];

    return [
      `
        <div style="display:flex;justify-content:space-between;align-items:baseline;">
          <span class="kicker" style="font-size:0.60em;">${snap.isCurrent ? "Today's Insight" : "Week Insight"}</span>
          <span class="kicker tabular" style="font-size:0.56em;">${esc(snap.isCurrent ? formatDueFull(localDateKey()) : snap.rangeLabel)}</span>
        </div>
        <div style="display:flex;align-items:center;gap:22px;padding:8px 0;">
          <svg width="112" height="112" viewBox="0 0 120 120" style="flex-shrink:0;">
            ${snap.chatMinutes.slice(0, 3).map((item, idx) => {
              const r = 50 - idx * 12, circ = 2 * Math.PI * r;
              const denom = Math.max(1, snap.isCurrent ? item.chat.goal : item.chat.goal * 7);
              const val = snap.isCurrent ? item.todayMin : item.weekMin;
              const pct = Math.min(1, Math.max(0.08, val / denom));
              return `<circle cx="60" cy="60" r="${r}" fill="none" stroke="#EFEFF1" stroke-width="5.5"/><circle cx="60" cy="60" r="${r}" fill="none" stroke="${colorById(item.chat.calendarColorId).bg}" stroke-width="5.5" stroke-dasharray="${(circ * pct).toFixed(1)} ${circ.toFixed(1)}" stroke-linecap="round" transform="rotate(-90 60 60)"/>`;
            }).join("")}
          </svg>
          <div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:8px;">
            <div>
              <div class="kicker" style="font-size:0.56em;">${snap.isCurrent ? "Focused today" : "Week total"}</div>
              <div class="tabular" style="font-family:var(--font-display);font-size:2.05em;line-height:1.05;margin-top:3px;">${formatHHMM(snap.focusHeroMin)}</div>
            </div>
            ${topBn ? `<div><div class="kicker" style="font-size:0.56em;">Deepest</div><div style="font-family:var(--font-display);font-size:0.96em;margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(topBn.title)}</div></div>` : ""}
          </div>
        </div>
        <button class="luke-btn" style="width:100%;" id="m-dl-png">Share card</button>
      `,
      `
        <div class="kicker" style="font-size:0.60em;">${snap.isCurrent ? "This Week" : "Selected Week"}</div>
        <div class="tabular" style="font-family:var(--font-display);font-size:3.8em;line-height:0.98;letter-spacing:-0.03em;">${formatCompact(snap.weekTotalMin)}</div>
        <div style="display:flex;gap:34px;padding-top:8px;">
          <div><div class="kicker" style="font-size:0.56em;">Daily avg</div><div class="tabular" style="font-family:var(--font-display);font-size:1.3em;margin-top:4px;">${formatCompact(snap.dailyAvgMin)}</div></div>
          <div><div class="kicker" style="font-size:0.56em;">Blocks</div><div class="tabular" style="font-family:var(--font-display);font-size:1.3em;margin-top:4px;">${snap.blocksCount}</div></div>
        </div>
      `,
      `
        <div style="display:flex;justify-content:space-between;align-items:baseline;">
          <span class="kicker" style="font-size:0.60em;">7-Day Rhythm</span>
          <span class="kicker tabular" style="font-size:0.56em;">Avg · ${formatCompact(snap.dailyAvgMin)}</span>
        </div>
        <div style="height:136px;display:grid;grid-template-columns:repeat(7,1fr);gap:10px;align-items:end;padding-top:6px;">
          ${snap.dayBars.map((v, i) => `<div style="height:100%;display:flex;flex-direction:column;justify-content:flex-end;align-items:center;gap:8px;"><div style="width:100%;height:${Math.max(10, Math.round((v / maxBar) * 100))}%;background:${i === 6 ? "#09090B" : "#EFEFF1"};border-radius:3px;"></div><span class="kicker tabular" style="font-size:0.56em;">${dayLbls[i]}</span></div>`).join("")}
        </div>
      `,
      `
        <div class="kicker" style="font-size:0.60em;">${snap.isCurrent ? "Today by Chat" : "Week by Chat"}</div>
        <div style="display:flex;flex-direction:column;gap:12px;">
          ${snap.chatMinutes.slice(0, 5).map(({ chat: c, todayMin, weekMin }) => {
            const col = colorById(c.calendarColorId);
            const m = snap.isCurrent ? todayMin : weekMin;
            const pctW = Math.max(4, Math.round((m / maxChatMin) * 100));
            return `<div style="display:flex;flex-direction:column;gap:5px;"><div style="display:flex;justify-content:space-between;align-items:baseline;gap:10px;"><span style="display:inline-flex;align-items:center;gap:9px;min-width:0;"><span style="width:9px;height:9px;border-radius:1px;background:${col.bg};flex-shrink:0;"></span><span style="font-family:var(--font-display);font-size:0.96em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(c.name)}</span></span><span class="tabular" style="font-family:var(--font-btn);font-size:0.74em;color:var(--muted);flex-shrink:0;">${formatCompact(m)}</span></div><div style="height:3px;width:100%;background:#F2F2F4;border-radius:99px;overflow:hidden;"><div style="height:100%;width:${m > 0 ? pctW : 0}%;background:${col.bg};"></div></div></div>`;
          }).join("")}
        </div>
      `,
      `
        <div class="kicker" style="font-size:0.60em;">Top Bottlenecks</div>
        <div style="display:flex;flex-direction:column;gap:11px;">
          ${snap.topBns.length === 0 ? `<div class="kicker" style="opacity:0.5;">No bottlenecks focused yet</div>` : snap.topBns.slice(0, 4).map((b) => {
            const bc = getChat(b.chatId);
            return `<div style="display:flex;justify-content:space-between;align-items:baseline;gap:12px;"><span style="display:inline-flex;align-items:center;gap:9px;min-width:0;"><span style="width:8px;height:8px;border-radius:1px;background:${bc ? colorById(bc.calendarColorId).bg : "#09090B"};flex-shrink:0;"></span><span style="font-family:var(--font-display);font-size:0.98em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(b.title)}</span></span><span class="tabular" style="font-family:var(--font-btn);font-size:0.76em;color:var(--muted);flex-shrink:0;">${formatCompact(b.minutes)}</span></div>`;
          }).join("")}
        </div>
      `,
    ];
  }

  function renderStatsBody(chat, isFloat) {
    if (!chat) return "";
    const col = colorById(chat.calendarColorId);
    const today = getChatTodayMinutes(chat.id);
    const now = new Date();
    const monthPrefix = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}-`;
    const monthMin = (state.sessions || []).filter((s) => s.habitId === chat.id && String(s.localDate || "").startsWith(monthPrefix)).reduce((a, s) => a + (s.totalMinutes || 0), 0);
    const snap = getWeekSnapshot(0);
    const wkBars = snap.keys.map((k) => (state.sessions || []).filter((s) => s.habitId === chat.id && s.localDate === k).reduce((a, s) => a + (s.totalMinutes || 0), 0));
    const maxW = Math.max(30, ...wkBars);
    const avg = Math.round(wkBars.reduce((a, b) => a + b, 0) / 7);
    const bns = getChatBottlenecks(chat.id).sort((a, b) => getBottleneckMinutes(b.id) - getBottleneckMinutes(a.id));
    const link = getSharedLink(chat.id);

    return `
      ${isFloat ? `
        <div style="display:flex;align-items:center;justify-content:space-between;gap:12px;margin-bottom:20px;">
          <span class="kicker" style="font-size:0.62em;letter-spacing:0.12em;">Stats</span>
          <div style="display:flex;align-items:center;gap:8px;">
            <button class="pill-btn sm" id="m-stats-edit">Edit</button>
            <button class="icon-whisper" id="modal-close" style="min-width:34px;height:34px;padding:0;">×</button>
          </div>
        </div>
      ` : ""}
      <div style="font-family:var(--font-display);font-style:italic;font-size:${isFloat ? "2.15em" : "2.5em"};line-height:1.05;letter-spacing:-0.025em;margin-bottom:28px;">${esc(chat.name)}</div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:16px;margin-bottom:32px;">
        <div><div class="kicker" style="font-size:0.58em;">Today</div><div class="tabular" style="font-size:1.34em;margin-top:5px;">${formatCompact(today)}</div></div>
        <div><div class="kicker" style="font-size:0.58em;">Month</div><div class="tabular" style="font-size:1.34em;margin-top:5px;">${(monthMin / 60).toFixed(monthMin >= 600 ? 0 : 1)}h</div></div>
        <div><div class="kicker" style="font-size:0.58em;">Daily avg</div><div class="tabular" style="font-size:1.34em;margin-top:5px;">${formatCompact(avg)}</div></div>
      </div>
      <div style="height:104px;display:grid;grid-template-columns:repeat(7,1fr);gap:10px;align-items:end;margin-bottom:32px;">
        ${wkBars.map((v, i) => `<div style="height:100%;display:flex;flex-direction:column;justify-content:flex-end;align-items:center;gap:7px;"><div style="width:100%;height:${Math.max(8, Math.round((v / maxW) * 100))}%;background:${i === 6 ? col.bg : "#EFEFF1"};border-radius:3px;"></div><span class="kicker tabular" style="font-size:0.56em;">${["M","T","W","T","F","S","S"][i]}</span></div>`).join("")}
      </div>
      ${bns.length ? `
        <div style="margin-bottom:30px;display:flex;flex-direction:column;gap:8px;">
          <div class="kicker" style="font-size:0.58em;margin-bottom:4px;">Bottlenecks</div>
          ${bns.slice(0, 6).map((b) => `<button data-open-bn="${esc(b.id)}" style="display:flex;justify-content:space-between;align-items:baseline;gap:14px;padding:5px 0;text-align:left;"><span style="font-family:var(--font-display);font-size:1.02em;">${esc(b.title)}</span><span class="tabular" style="font-family:var(--font-btn);font-size:0.76em;color:var(--muted);flex-shrink:0;">${formatCompact(getBottleneckMinutes(b.id))}</span></button>`).join("")}
        </div>
      ` : ""}
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px;">
        <span class="kicker" style="font-size:0.58em;">People</span>
        ${!isMemberSharedChat(chat.id) ? `<button class="luke-btn sm solid" id="m-stats-invite">Invite</button>` : `<button class="luke-btn sm danger" id="m-stats-leave">Leave</button>`}
      </div>
      ${link?.members?.length ? link.members.map((m) => `<div style="display:flex;justify-content:space-between;padding:7px 0;"><span>${esc(m.email || m.name || "Member")}</span><span class="kicker">${esc(m.role || "Member")}</span></div>`).join("") : `<div style="display:flex;justify-content:space-between;padding:7px 0;"><span>${esc(auth?.user?.email || "You")}</span><span class="kicker">Admin</span></div>`}
    `;
  }

  // ── Render: Main Views ──────────────────────────────────────────────────
  function renderTopHeader() {
    if (ui.view !== "gallery") return "";
    return `
      <header class="corner-top">
        <div style="display:flex;align-items:center;gap:12px;">
          <img src="/assets/images/zen_wordmark.png" class="web-zen-title" alt="Zen" />
          <button class="corner-hours tabular" id="web-open-wrapped">${formatHHMM(getTodayTotalMinutes())}</button>
        </div>
        <div class="corner-right">
          <button class="icon-whisper" id="web-open-settings" aria-label="Settings">
            <svg width="17" height="17" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.45" stroke-linecap="round">
              <line x1="2.5" y1="4.5" x2="15.5" y2="4.5"/><circle cx="6.2" cy="4.5" r="1.5" fill="var(--pill-bg)"/>
              <line x1="2.5" y1="9" x2="15.5" y2="9"/><circle cx="11.8" cy="9" r="1.5" fill="var(--pill-bg)"/>
              <line x1="2.5" y1="13.5" x2="15.5" y2="13.5"/><circle cx="7.4" cy="13.5" r="1.5" fill="var(--pill-bg)"/>
            </svg>
          </button>
        </div>
      </header>
    `;
  }

  function renderGalleryView() {
    const chats = getChatsSorted();
    const maxToday = Math.max(60, ...chats.map((c) => getChatTodayMinutes(c.id)));
    return `
      <main class="exhibition-room">
        <div class="stage-col">
          <div id="web-dl-host">${renderDeadlineDeckInner()}</div>
          ${renderDesktopHomeWidgets("left")}
        </div>
        <div class="wall-col">
          <section class="gallery-wall">
            ${chats.map((c, idx) => {
              const col = colorById(c.calendarColorId);
              const today = getChatTodayMinutes(c.id);
              const pct = Math.min(100, Math.round((today / Math.max(1, c.goal || 60)) * 100));
              const ratio = today > 0 ? Math.min(1, today / maxToday) : 0;
              const sqDesk = Math.round(40 + Math.pow(ratio, 0.72) * 112);
              const sqMob = Math.round(26 + Math.pow(ratio, 0.72) * 52);
              const running = getActiveRunningSession()?.habitId === c.id;
              return `
                <div class="sculpture slot-${idx % 5} ${idx % 2 === 1 ? "mob-alt" : ""}" data-open-chat="${esc(c.id)}"
                  style="--i:${idx};--sq-bg:${col.bg};--sq-size:${sqDesk}px;--mob-sq:${sqMob}px;">
                  <div class="sc-square" style="background:${col.bg};color:${col.ink};">
                    ${sqMob >= 40 || sqDesk >= 56 ? `<span class="sc-pct tabular">${pct}%</span>` : ""}
                  </div>
                  <div class="sc-copy">
                    <div class="sc-title">
                      ${running ? `<span style="display:inline-block;width:8px;height:8px;border-radius:99px;background:#00C853;margin-right:8px;vertical-align:middle;"></span>` : ""}
                      ${esc(c.name)}
                    </div>
                    <div class="sc-meta tabular">${formatCompact(today)} <span style="opacity:0.45;">· ${formatCompact(c.goal || 60)}</span></div>
                  </div>
                </div>
              `;
            }).join("")}
          </section>
          ${renderDesktopHomeWidgets("right")}
        </div>
      </main>
    `;
  }

  function renderChatView() {
    const chat = getChat(ui.chatId);
    if (!chat) { ui.view = "gallery"; return renderGalleryView(); }
    const col = colorById(chat.calendarColorId);
    const today = getChatTodayMinutes(chat.id);
    const rem = Math.max(0, (chat.goal || 60) - today);
    const bns = getChatBottlenecks(chat.id);
    const pinnedId = state.pinnedBottlenecks?.[chat.id];

    let body = "";
    if (ui.chatTab === "tracker") {
      const sessions = (state.sessions || []).filter((s) => s.habitId === chat.id).slice().reverse();
      const todayKey = localDateKey();
      const yestKey = addDaysKey(-1);
      const groups = new Map();
      for (const s of sessions) {
        const lbl = s.localDate === todayKey ? "Today" : (s.localDate === yestKey ? "Yesterday" : formatDueShort(s.localDate));
        if (!groups.has(lbl)) groups.set(lbl, []);
        groups.get(lbl).push(s);
      }
      body = `
        <div style="display:flex;justify-content:space-between;padding-bottom:14px;">
          <span class="kicker tabular">${formatCompact(today)}</span>
          <span class="kicker tabular">${rem === 0 ? "Goal met" : `${formatCompact(rem)} left`}</span>
        </div>
        <div class="web-sessions">
          ${groups.size === 0 ? `<div class="kicker" style="padding:52px 0;text-align:center;opacity:0.45;">Ready when you are</div>` : [...groups.entries()].map(([day, list]) => `
            <div class="web-day-head">${esc(day)}</div>
            ${list.map((s) => {
              const tLbl = new Date(s.startedAt).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
              const note = state.sessionBottleneckNotes?.[s.id] || "";
              return `
                <div class="web-sess" data-edit-sess="${esc(s.id)}">
                  <div class="web-sess-row">
                    <span class="web-sess-title">${esc(s.title)}</span>
                    <span class="web-sess-meta tabular">${s.isStopwatch && s.status === "running" ? "Stopwatch" : formatCompact(s.totalMinutes)} · ${esc(tLbl)}</span>
                  </div>
                  ${note ? `<div class="web-sess-note">${renderInlineMd(note)}</div>` : ""}
                </div>
              `;
            }).join("")}
          `).join("")}
        </div>
      `;
    } else {
      body = `
        <div class="web-bn-list">
          ${bns.map((b) => `
            <div class="web-bn-item" data-open-bn="${esc(b.id)}">
              <span class="web-bn-title">${esc(b.title || "Untitled")}</span>
              <span class="kicker tabular" style="display:inline-flex;align-items:center;gap:8px;flex-shrink:0;">
                ${pinnedId === b.id ? `<span style="width:7px;height:7px;background:${col.bg};display:inline-block;"></span>` : ""}
                <span>${formatCompact(getBottleneckMinutes(b.id))}</span>
              </span>
            </div>
          `).join("")}
          ${!isMemberSharedChat(chat.id) ? `<input class="ghost-line-input" id="web-new-bn" placeholder="New bottleneck…" />` : ""}
        </div>
      `;
    }

    return `
      <main class="chat-room">
        <div class="chat-top-bar">
          <button class="icon-whisper" id="web-back-home" aria-label="Back">‹</button>
          <span></span>
          <button class="icon-whisper" id="web-open-stats" aria-label="Stats">
            <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round">
              <line x1="3" y1="13" x2="3" y2="8"/><line x1="8" y1="13" x2="8" y2="3"/><line x1="13" y1="13" x2="13" y2="6"/>
            </svg>
          </button>
        </div>
        <div class="split-mode-row">
          <button class="mode-word ${ui.chatTab === "tracker" ? "active" : ""}" data-set-tab="tracker">Tracker</button>
          <button class="mode-word ${ui.chatTab === "bottlenecks" ? "active" : ""}" data-set-tab="bottlenecks">Bottlenecks</button>
        </div>
        ${body}
      </main>
    `;
  }

  function renderFullPresentationView() {
    const isWrap = ui.view === "wrapped";
    const snap = getWeekSnapshot(ui.wrapWeekOffset);
    return `
      <main class="chat-room">
        <div class="chat-top-bar">
          <button class="icon-whisper" id="web-pres-back" data-back="${isWrap ? "gallery" : "chat"}">‹</button>
          <span class="kicker" style="text-align:center;">${isWrap ? "Wrap-Up" : "Stats"}</span>
          ${isWrap ? `<span style="width:38px;"></span>` : `<button class="pill-btn sm" id="m-stats-edit" style="justify-self:end;">Edit</button>`}
        </div>
        ${isWrap ? `
          <div class="web-week-nav">
            <button class="web-week-arrow" data-wk-step="-1">‹</button>
            <button class="web-week-date tabular" data-wk-now>${esc(snap.rangeLabel)}</button>
            <button class="web-week-arrow" data-wk-step="1" ${ui.wrapWeekOffset >= 0 ? "disabled" : ""}>›</button>
          </div>
          ${getWrappedSlides().map((sl) => `<div class="web-wrap-normal-card">${sl}</div>`).join("")}
        ` : renderStatsBody(getChat(ui.chatId), false)}
      </main>
    `;
  }

  function renderBottomDock() {
    const running = getActiveRunningSession();
    if (running) {
      const rc = getChat(running.habitId);
      const col = rc ? colorById(rc.calendarColorId) : colorById("5");
      const clk = computeClock(running);
      const dot = running.isStopwatch ? "#00C853" : col.bg;
      return `
        <div class="zen-web-timer-dock">
          ${!running.isStopwatch ? `<div class="zen-web-prog-track"><div class="zen-web-prog-fill" id="web-live-prog" style="width:${clk.pct.toFixed(1)}%;background:${col.bg};"></div></div>` : ""}
          <div class="zen-web-timer-inner">
            <button class="zen-web-timer-meta" id="bar-open-chat">
              <span class="zen-web-timer-lbl">
                <span style="width:8px;height:8px;border-radius:1px;background:${dot};flex-shrink:0;"></span>
                <span class="t">${esc(running.status === "awaiting_keep_going" ? `${running.title} · Keep going?` : running.title)}</span>
              </span>
              <span class="zen-web-timer-clock tabular" id="web-live-clock">${clk.text}</span>
            </button>
            <div style="display:flex;align-items:center;gap:8px;flex-shrink:0;">
              ${!running.isStopwatch ? `<button class="luke-btn" id="bar-plus10">+10m</button>` : ""}
              <button class="luke-btn solid" id="bar-finish-now">Finish</button>
            </div>
          </div>
        </div>
      `;
    }

    if (ui.view !== "gallery" && !(ui.view === "chat" && ui.chatTab === "tracker")) return "";
    const targetChat = ui.view === "chat" ? getChat(ui.chatId) : getChat(ui.dockHabitId);
    if (!targetChat) return "";
    const col = colorById(targetChat.calendarColorId);
    const bns = getChatBottlenecks(targetChat.id);
    const pickedBn = bns.find((b) => b.id === (ui.view === "chat" ? state.lastBottlenecks?.[targetChat.id] : ui.dockBnId)) || bns[0];

    return `
      <div class="floating-bar">
        <button class="bar-bn" id="bar-pick-bn">${esc(pickedBn ? pickedBn.title : targetChat.name)}</button>
        <div class="web-preset-strip">
          ${DURS.map((d) => `<button class="web-preset-chip tabular ${ui.durMin === d ? "active" : ""}" data-set-dur="${d}">${d === 0 ? "Stopwatch" : `${d}m`}</button>`).join("")}
        </div>
        <button class="bar-sq-start" id="bar-start-now" style="background:${col.bg};color:${col.ink};" aria-label="Start focus">▶</button>
        ${ui.view === "gallery" ? `<button class="icon-whisper" id="bar-new-chat" style="min-width:38px;height:38px;padding:0;" aria-label="New chat">+</button>` : ""}
      </div>
    `;
  }

  // ── Render: Modals (Wrap-Up 2-Window, Stats, Bottleneck Canvas, Settings, Widgets, Chat Editor, Auth, Invite) ──
  function renderModal() {
    const m = ui.modal;
    if (!m) return "";

    if (m.type === "wrapped") {
      const snap = getWeekSnapshot(ui.wrapWeekOffset);
      const slides = getWrappedSlides();
      return `
        <div class="mono-scrim" id="mono-expand-scrim" data-expand="wrapped">
          <div class="web-wrap-top-win" onclick="event.stopPropagation()">
            <button class="web-week-arrow" data-wk-step="-1">‹</button>
            <button class="web-week-date tabular" data-wk-now>${esc(snap.rangeLabel)}</button>
            <button class="web-week-arrow" data-wk-step="1" ${ui.wrapWeekOffset >= 0 ? "disabled" : ""}>›</button>
            <button class="web-week-close" id="modal-close" aria-label="Close">×</button>
          </div>
          <div class="mono-sheet web-wrap-deck" onclick="event.stopPropagation()">
            <div class="web-wrap-scroller" id="web-wrap-scroller">
              ${slides.map((sl) => `<section class="web-wrap-slide">${sl}</section>`).join("")}
            </div>
            <div class="web-wrap-cue" id="web-wrap-cue">
              <button class="web-scroll-cue-pill" id="web-wrap-next">↓ Scroll</button>
            </div>
          </div>
        </div>
      `;
    }

    if (m.type === "stats") {
      return `
        <div class="mono-scrim" id="mono-expand-scrim" data-expand="stats">
          <div class="mono-sheet" onclick="event.stopPropagation()">
            ${renderStatsBody(getChat(ui.chatId), true)}
          </div>
        </div>
      `;
    }

    if (m.type === "bottleneck") {
      const bn = (state.bottlenecks || []).find((b) => b.id === m.bnId);
      if (!bn) { ui.modal = null; return ""; }
      const chat = getChat(bn.habitId);
      const col = chat ? colorById(chat.calendarColorId) : colorById("5");
      const blocks = m.blocks || parseNotesToBlocks(bn);
      m.blocks = blocks;
      const activeDls = (bn.milestones || []).filter((d) => !d.isCompleted && !d.notCompleted);
      const notCompDls = (bn.milestones || []).filter((d) => d.notCompleted && !d.isCompleted);
      const doneDls = (bn.milestones || []).filter((d) => d.isCompleted);

      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" onclick="event.stopPropagation()">
            <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:16px;">
              <button class="icon-whisper" id="modal-close">‹</button>
              <button class="bar-sq-start" id="m-bn-focus" style="background:${col.bg};color:${col.ink};" title="Focus">▶</button>
            </div>
            <textarea class="sheet-bn-title" id="m-bn-title" rows="1" placeholder="Untitled bottleneck">${esc(bn.title)}</textarea>
            ${bn.lastEditedBy ? `<div class="kicker" style="margin:-10px 0 18px;opacity:0.7;">Last edited by ${esc(bn.lastEditedBy)}</div>` : ""}

            <div style="display:flex;flex-direction:column;gap:12px;margin-bottom:26px;">
              ${blocks.map((blk, i) => {
                if (blk.type === "text") {
                  return `<textarea class="note-ta" data-blk-txt="${i}" rows="${blocks.length === 1 ? 3 : 1}" placeholder="${i === 0 ? "Write freely…" : "Continue…"}">${esc(blk.value)}</textarea>`;
                }
                if (blk.type === "check") {
                  return `
                    <div class="chk-row">
                      <button class="chk-circle ${blk.checked ? "done" : ""}" data-blk-chk="${i}">${blk.checked ? "✓" : ""}</button>
                      <input class="chk-inp ${blk.checked ? "done" : ""}" data-blk-chk-inp="${i}" value="${esc(blk.value)}" placeholder="Checklist item…" />
                      <button class="kicker" style="padding-top:6px;opacity:0.45;" data-blk-rm="${i}">×</button>
                    </div>
                  `;
                }
                if (blk.type === "photo") {
                  return `
                    <div style="position:relative;display:inline-block;align-self:flex-start;">
                      <img src="${esc(blk.url)}" style="max-width:280px;max-height:210px;border-radius:10px;display:block;" alt="" />
                      <button class="luke-btn sm" data-blk-rm="${i}" style="position:absolute;top:6px;right:6px;padding:3px 9px;">×</button>
                    </div>
                  `;
                }
                if (blk.type === "voice") {
                  const playing = ui.playingAudioUrl === blk.url;
                  return `
                    <div class="voice-pill">
                      <button class="voice-play-btn" data-voice-play="${esc(blk.url)}">${playing ? "❚❚" : "▶"}</button>
                      <div class="voice-bar"><div class="voice-bar-fill" data-voice-fill="${esc(blk.url)}" style="width:${playing ? (ui.audioProgress * 100).toFixed(1) : 0}%;"></div></div>
                      <span class="kicker tabular">${formatVoiceSec(blk.durationSec || 1)}</span>
                      <button class="kicker" style="opacity:0.45;" data-blk-rm="${i}">×</button>
                    </div>
                  `;
                }
                return "";
              }).join("")}

              <div style="display:flex;gap:8px;flex-wrap:wrap;padding-top:6px;">
                <button class="pill-btn sm" id="m-add-chk">+ Checklist</button>
                <label class="pill-btn sm" style="cursor:pointer;">+ Photo<input type="file" accept="image/*" id="m-add-photo" style="display:none;" /></label>
                <button class="pill-btn sm" id="m-add-voice" style="${ui.recordingVoice ? "color:var(--danger);" : ""}">${ui.recordingVoice ? "Stop ●" : "+ Voice"}</button>
              </div>
            </div>

            <div style="display:flex;flex-direction:column;gap:10px;margin-bottom:22px;">
              <span class="kicker">Deadlines</span>
              ${activeDls.map((d) => {
                const playing = d.audioPath && ui.playingAudioUrl === d.audioPath;
                return `
                  <div class="chk-row">
                    <button class="chk-circle" data-m-dl-done="${esc(d.id)}"></button>
                    <div style="flex:1;min-width:0;">
                      ${d.note ? `<div style="font-size:1.06em;">${esc(d.note)}</div>` : ""}
                      ${d.audioPath ? `
                        <div class="voice-pill" style="margin-top:6px;">
                          <button class="voice-play-btn" data-voice-play="${esc(d.audioPath)}">${playing ? "❚❚" : "▶"}</button>
                          <div class="voice-bar"><div class="voice-bar-fill" data-voice-fill="${esc(d.audioPath)}" style="width:${playing ? (ui.audioProgress * 100).toFixed(1) : 0}%;"></div></div>
                          <span class="kicker tabular">${formatVoiceSec(d.audioDurationSec || 1)}</span>
                        </div>
                      ` : ""}
                      <div class="kicker tabular" style="margin-top:4px;">${esc(formatDueShort(d.dueDateKey))}</div>
                    </div>
                  </div>
                `;
              }).join("")}
              <div style="display:flex;gap:8px;align-items:center;margin-top:4px;">
                <input class="ghost-line-input" id="m-add-dl-txt" placeholder="Add deadline…" style="margin:0;flex:1;font-size:1.04em;" />
                <input type="date" id="m-add-dl-date" value="${localDateKey()}" style="font-family:var(--font-btn);font-size:0.78em;color:var(--muted);" />
                <button class="pill-btn sm" id="m-add-dl-voice" style="${ui.recordingDeadlineVoice ? "color:var(--danger);" : ""}">${ui.recordingDeadlineVoice ? "Stop ●" : "Voice"}</button>
                <button class="pill-btn sm solid" id="m-add-dl-btn">Add</button>
              </div>
            </div>

            ${notCompDls.length ? `
              <div style="display:flex;flex-direction:column;gap:8px;opacity:0.62;margin-bottom:20px;">
                <span class="kicker">Not completed</span>
                ${notCompDls.map((d) => `<div class="chk-row"><button class="chk-circle" data-m-dl-restore="${esc(d.id)}" style="border-color:var(--danger);color:var(--danger);">×</button><div><div>${esc(d.note || "Voice deadline")}</div><div class="kicker tabular">${esc(formatDueShort(d.dueDateKey))}</div></div></div>`).join("")}
              </div>
            ` : ""}

            ${doneDls.length ? `
              <div style="display:flex;flex-direction:column;gap:8px;opacity:0.46;margin-bottom:20px;">
                <span class="kicker">Completed</span>
                ${doneDls.map((d) => `<div class="chk-row"><button class="chk-circle done" data-m-dl-done="${esc(d.id)}">✓</button><div><div>${esc(d.note || "Voice deadline")}</div><div class="kicker tabular">${esc(formatDueShort(d.dueDateKey))}</div></div></div>`).join("")}
              </div>
            ` : ""}

            <div style="display:flex;gap:10px;padding-top:14px;">
              <button class="luke-btn" style="flex:1;" id="m-bn-overcome">${bn.isOvercome ? "Reopen" : "Overcome"}</button>
              ${!isMemberSharedChat(bn.habitId) ? `<button class="luke-btn" style="flex:1;" id="m-bn-archive">Archive</button>` : ""}
            </div>
          </div>
        </div>
      `;
    }

    if (m.type === "settings") {
      const signedIn = Boolean(auth?.token);
      const chats = getChatsSorted();
      let stopIdx = 2, bestDiff = 999;
      SCALE_STOPS.forEach((s, i) => { const d = Math.abs(s - textScale); if (d < bestDiff) { bestDiff = d; stopIdx = i; } });
      const pct = Math.round(SCALE_STOPS[stopIdx] * 100);
      const dtHrs = ((state.dailyZenTargetMinutes || 240) / 60).toFixed((state.dailyZenTargetMinutes || 240) % 60 === 0 ? 0 : 1);

      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" onclick="event.stopPropagation()">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:28px;">
              <span style="font-family:var(--font-display);font-style:italic;font-size:1.7em;">Settings</span>
              <span style="display:inline-flex;align-items:center;gap:12px;">
                <span class="kicker tabular">6.0.0</span>
                <button class="icon-whisper" id="modal-close" style="min-width:34px;height:34px;padding:0;">×</button>
              </span>
            </div>

            <div style="display:flex;flex-direction:column;gap:30px;">
              <!-- 1. Account -->
              <div>
                <div class="kicker" style="margin-bottom:10px;">Account</div>
                <div style="display:flex;justify-content:space-between;align-items:center;padding:8px 0;">
                  <div>
                    <div style="font-size:1.06em;">${signedIn ? "Zen Account" : "Sign in to Zen"}</div>
                    <div style="font-family:var(--font-btn);font-size:0.78em;color:var(--muted);margin-top:3px;">${signedIn ? esc(auth.user?.email || "") : "Sync across Android, iOS & Web"}</div>
                  </div>
                  <button class="luke-btn sm" id="s-auth-btn" style="color:${signedIn ? "var(--danger)" : "var(--ink)"};">
                    ${signedIn ? `<span class="set-dot"></span>Sign out` : "Sign in"}
                  </button>
                </div>
              </div>

              <!-- 2. Chats (Add new chat + -> Chats -> Join shared chat ↗) -->
              <div>
                <div class="kicker" style="margin-bottom:10px;">Chats</div>
                <button id="s-add-chat" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:10px 0;text-align:left;">
                  <div><div style="font-size:1.06em;">Add new chat</div><div style="font-family:var(--font-btn);font-size:0.78em;color:var(--muted);margin-top:2px;">Create a custom focus chat</div></div>
                  <span style="font-size:1.2em;">+</span>
                </button>
                ${chats.map((c) => {
                  const col = colorById(c.calendarColorId);
                  return `
                    <button data-s-edit-chat="${esc(c.id)}" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:10px 0;text-align:left;">
                      <span style="display:inline-flex;align-items:center;gap:13px;min-width:0;">
                        <span style="width:12px;height:12px;border-radius:1px;background:${col.bg};flex-shrink:0;"></span>
                        <span style="min-width:0;">
                          <div style="font-size:1.06em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(c.name)}</div>
                          <div class="tabular" style="font-family:var(--font-btn);font-size:0.78em;color:var(--muted);margin-top:2px;">${c.goal || 60} min/day</div>
                        </span>
                      </span>
                      <span class="kicker">›</span>
                    </button>
                  `;
                }).join("")}
                <button id="s-join-shared" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:10px 0;text-align:left;">
                  <div><div style="font-size:1.06em;">Join shared chat</div><div style="font-family:var(--font-btn);font-size:0.78em;color:var(--muted);margin-top:2px;">Paste a one-time invitation link</div></div>
                  <span class="kicker">↗</span>
                </button>
              </div>

              <!-- 3. Sync Now -->
              <div>
                <button id="s-sync-now" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:8px 0;text-align:left;">
                  <div>
                    <div style="font-size:1.06em;">Sync now</div>
                    <div style="font-family:var(--font-btn);font-size:0.78em;color:var(--muted);margin-top:2px;">${signedIn ? "Active two-way sync enabled" : "Sign in to enable cloud sync"}</div>
                  </div>
                  <span class="kicker">›</span>
                </button>
                <div style="font-family:var(--font-btn);font-size:0.74em;color:var(--muted);margin-top:6px;">Sync chats, bottlenecks, voice notes, and stats with your Android app.</div>
              </div>

              <!-- 4. Desktop Widgets (Disconnected from Mobile) -->
              <div>
                <div class="kicker" style="margin-bottom:10px;">Widgets</div>
                <button id="s-open-widgets" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:8px 0;text-align:left;">
                  <div>
                    <div style="font-size:1.06em;">Desktop Home Widgets</div>
                    <div style="font-family:var(--font-btn);font-size:0.78em;color:var(--muted);margin-top:2px;">${desktopWidgets.length ? `${desktopWidgets.length} pinned on desktop home` : "Pin live widgets into empty Home page space"}</div>
                  </div>
                  <span class="kicker">›</span>
                </button>
              </div>

              <!-- 5. Archive & Backup -->
              <div>
                <div class="kicker" style="margin-bottom:10px;">Archive &amp; Backup</div>
                <button id="s-archive" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:9px 0;text-align:left;"><span style="font-size:1.04em;">Archived bottlenecks</span><span class="kicker">›</span></button>
                <button id="s-export" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:9px 0;text-align:left;"><span style="font-size:1.04em;">Export JSON backup</span><span class="kicker">›</span></button>
                <label style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:9px 0;cursor:pointer;"><span style="font-size:1.04em;">Import JSON backup</span><span class="kicker">›</span><input type="file" accept=".json,application/json" id="s-import-file" style="display:none;" /></label>
              </div>

              <!-- 6. Accessibility -->
              <div>
                <div class="kicker" style="margin-bottom:12px;">Accessibility</div>
                <div style="display:flex;justify-content:space-between;margin-bottom:10px;"><span>Text size</span><span class="kicker tabular">${pct === 100 ? "Default (100%)" : `${pct}%`}</span></div>
                <div style="display:flex;align-items:center;gap:12px;margin-bottom:16px;">
                  <span style="font-size:12px;color:var(--muted);">A</span>
                  <input type="range" class="zen-slider" id="s-scale" min="0" max="5" step="1" value="${stopIdx}" />
                  <span style="font-size:20px;">A</span>
                </div>
                <div style="display:flex;justify-content:space-between;align-items:center;padding:8px 0;">
                  <div>
                    <div style="font-size:1.04em;">Autocorrect</div>
                    <div style="font-family:var(--font-btn);font-size:0.78em;color:var(--muted);margin-top:2px;">Auto-fix spelling &amp; capitalization everywhere</div>
                  </div>
                  <button class="luke-btn sm" id="s-toggle-ac">${autocorrectOn ? "On" : "Off"}</button>
                </div>
              </div>

              <!-- 7. About -->
              <div>
                <div class="kicker" style="margin-bottom:10px;">About</div>
                <button id="s-target" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:9px 0;text-align:left;"><span>Daily focus target</span><span class="kicker tabular">${dtHrs} hr / day</span></button>
                <a href="${APK_DOWNLOAD_URL}" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:9px 0;text-decoration:none;color:inherit;"><span>Download Zen 6.0.0 for Android</span><span class="kicker">↓</span></a>
                <button id="s-feedback" style="width:100%;display:flex;justify-content:space-between;align-items:center;padding:9px 0;text-align:left;"><span>Send feedback</span><span class="kicker">›</span></button>
              </div>
            </div>
          </div>
        </div>
      `;
    }

    if (m.type === "widgets") {
      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" onclick="event.stopPropagation()">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:18px;">
              <button class="icon-whisper" id="w-back-set">‹</button>
              <span style="font-family:var(--font-display);font-style:italic;font-size:1.45em;">Widgets</span>
              <span class="kicker tabular">${desktopWidgets.length}</span>
            </div>
            <div class="kicker" style="margin-bottom:14px;opacity:0.7;">Tap any widget, then press + to pin onto empty Desktop Home space</div>
            <div style="display:flex;flex-direction:column;gap:14px;">
              ${renderWidgetCard("deadline-deck", "gallery")}
              <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;">
                ${renderWidgetCard("today-hours", "gallery")}
                ${renderWidgetCard("next-deadline", "gallery")}
              </div>
              ${renderWidgetCard("quick-focus", "gallery")}
              ${renderWidgetCard("week-rhythm", "gallery")}
            </div>
          </div>
        </div>
      `;
    }

    if (m.type === "chat-editor") {
      const ex = m.chatId ? getChat(m.chatId) : null;
      const cid = m.colorId || (ex ? String(ex.calendarColorId) : V5_PALETTE[0].id);
      const goal = m.goalMin || (ex ? ex.goal : 60);
      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" style="max-width:460px;" onclick="event.stopPropagation()">
            <input class="sheet-bn-title" id="ce-name" placeholder="Chat title" value="${esc(ex ? ex.name : "")}" ${ex && isMemberSharedChat(ex.id) ? "disabled" : ""} />
            <div style="display:flex;gap:8px;flex-wrap:wrap;margin-bottom:20px;">
              ${[30, 45, 60, 90, 120, 180].map((g) => `<button class="luke-btn sm ${goal === g ? "solid" : ""}" data-ce-g="${g}">${formatCompact(g)}</button>`).join("")}
            </div>
            <div style="display:grid;grid-template-columns:repeat(6,36px);gap:12px;margin-bottom:24px;">
              ${V5_PALETTE.map((p) => `<button data-ce-c="${p.id}" title="${esc(p.name)}" style="width:36px;height:36px;background:${p.hex};border-radius:2px;${p.id === cid ? "box-shadow:0 0 0 2px #fff, 0 0 0 4px #09090B;" : ""}"></button>`).join("")}
            </div>
            <div style="display:flex;gap:10px;">
              ${ex && !isMemberSharedChat(ex.id) ? `<button class="luke-btn danger" id="ce-del">Delete</button>` : ""}
              <button class="luke-btn solid" style="flex:1;" id="ce-save">${ex ? "Save" : "Create"}</button>
            </div>
          </div>
        </div>
      `;
    }

    if (m.type === "auth") {
      const isSignup = Boolean(m.signup);
      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" style="max-width:420px;" onclick="event.stopPropagation()">
            <div style="display:flex;flex-direction:column;align-items:center;margin-bottom:24px;">
              <img src="/assets/images/zen_icon_v5.png" style="width:58px;height:58px;border-radius:14px;margin-bottom:14px;" alt="Zen" />
              <div style="font-family:var(--font-display);font-style:italic;font-size:1.7em;">${isSignup ? "Create Zen account" : "Sign in to Zen"}</div>
            </div>
            <div style="display:flex;flex-direction:column;gap:11px;">
              ${isSignup ? `<input class="chroma-inp" id="auth-name" placeholder="Your name" />` : ""}
              <input class="chroma-inp" id="auth-email" type="email" placeholder="Email address" />
              <input class="chroma-inp" id="auth-pass" type="password" placeholder="Password" />
              <div id="auth-err" style="font-family:var(--font-btn);font-size:0.78em;color:var(--danger);min-height:16px;"></div>
              <button class="luke-btn solid" style="width:100%;padding:13px;" id="auth-submit">${isSignup ? "Create account" : "Sign in"}</button>
              <button class="luke-btn" style="width:100%;" id="auth-flip">${isSignup ? "Already have an account? Sign in" : "New to Zen? Create account"}</button>
            </div>
          </div>
        </div>
      `;
    }

    if (m.type === "bn-picker") {
      const chats = getChatsSorted();
      const targetChats = ui.view === "chat" ? [getChat(ui.chatId)].filter(Boolean) : chats;
      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" style="max-width:480px;" onclick="event.stopPropagation()">
            <div style="font-family:var(--font-display);font-style:italic;font-size:1.45em;margin-bottom:16px;">Choose bottleneck</div>
            <div style="display:flex;flex-direction:column;gap:6px;">
              ${targetChats.flatMap((c) => {
                const col = colorById(c.calendarColorId);
                const bns = getChatBottlenecks(c.id);
                if (!bns.length) return [`<button data-pick-bn="${esc(c.id)}:" style="display:flex;justify-content:space-between;padding:10px 0;text-align:left;"><span style="display:inline-flex;align-items:center;gap:10px;"><span style="width:8px;height:8px;background:${col.bg};"></span><span>${esc(c.name)}</span></span></button>`];
                return bns.map((b) => `<button data-pick-bn="${esc(c.id)}:${esc(b.id)}" style="display:flex;justify-content:space-between;align-items:baseline;padding:10px 0;text-align:left;"><span style="display:inline-flex;align-items:center;gap:10px;"><span style="width:8px;height:8px;background:${col.bg};flex-shrink:0;"></span><span>${esc(b.title)}</span></span><span class="kicker tabular">${formatCompact(getBottleneckMinutes(b.id))}</span></button>`);
              }).join("")}
            </div>
          </div>
        </div>
      `;
    }

    if (m.type === "session-edit") {
      const s = (state.sessions || []).find((x) => x.id === m.sessId);
      if (!s) { ui.modal = null; return ""; }
      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" style="max-width:480px;" onclick="event.stopPropagation()">
            <div style="display:flex;justify-content:space-between;align-items:baseline;margin-bottom:16px;">
              <span style="font-family:var(--font-display);font-style:italic;font-size:1.36em;">${esc(s.title)}</span>
              <span class="kicker tabular">${formatCompact(s.totalMinutes)}</span>
            </div>
            <textarea class="note-ta" id="se-note" rows="4" placeholder="Note for this block (*bold*, _italic_)…">${esc(state.sessionBottleneckNotes?.[s.id] || "")}</textarea>
            <div style="display:flex;gap:10px;margin-top:20px;">
              <button class="luke-btn danger" id="se-del">Delete</button>
              <button class="luke-btn solid" style="flex:1;" id="se-save">Save</button>
            </div>
          </div>
        </div>
      `;
    }

    if (m.type === "join-shared") {
      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" style="max-width:440px;" onclick="event.stopPropagation()">
            <div style="font-family:var(--font-display);font-style:italic;font-size:1.5em;margin-bottom:14px;">Join shared chat</div>
            <input class="chroma-inp" id="join-link-inp" placeholder="Paste invitation link or token…" value="${esc(m.prefill || "")}" />
            <div style="display:flex;gap:10px;margin-top:18px;">
              <button class="luke-btn" id="modal-close">Cancel</button>
              <button class="luke-btn solid" style="flex:1;" id="join-submit">Join</button>
            </div>
          </div>
        </div>
      `;
    }

    if (m.type === "invite") {
      const chat = getChat(m.chatId);
      const bns = chat ? getChatBottlenecks(chat.id) : [];
      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" style="max-width:460px;" onclick="event.stopPropagation()">
            <div style="font-family:var(--font-display);font-style:italic;font-size:1.5em;margin-bottom:12px;">Invite to ${esc(chat?.name || "")}</div>
            ${m.inviteUrl ? `
              <div class="kicker" style="margin-bottom:8px;">One-time invitation link</div>
              <input class="chroma-inp" readonly value="${esc(m.inviteUrl)}" id="inv-url-out" />
              <div style="display:flex;gap:10px;margin-top:16px;">
                <button class="luke-btn solid" style="flex:1;" id="inv-copy">Copy link</button>
                <button class="luke-btn" id="modal-close">Done</button>
              </div>
            ` : `
              <div class="kicker" style="margin-bottom:12px;">Choose bottlenecks to share</div>
              <div style="display:flex;flex-direction:column;gap:8px;margin-bottom:20px;">
                ${bns.map((b) => `
                  <label style="display:flex;align-items:center;gap:10px;cursor:pointer;padding:6px 0;">
                    <input type="checkbox" class="inv-bn-chk" value="${esc(b.id)}" checked />
                    <span>${esc(b.title)}</span>
                  </label>
                `).join("")}
              </div>
              <button class="luke-btn solid" style="width:100%;" id="inv-create">Create one-time link</button>
            `}
          </div>
        </div>
      `;
    }

    if (m.type === "archive") {
      const archived = (state.bottlenecks || []).filter((b) => b.isArchived);
      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" onclick="event.stopPropagation()">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:20px;">
              <button class="icon-whisper" id="ar-back">‹</button>
              <span style="font-family:var(--font-display);font-style:italic;font-size:1.45em;">Archive</span>
              <span class="kicker tabular">${archived.length}</span>
            </div>
            ${archived.length === 0 ? `<div class="kicker" style="text-align:center;padding:36px 0;opacity:0.5;">Empty</div>` : archived.map((b) => {
              const c = getChat(b.habitId);
              return `<div style="padding:12px 0;"><div class="kicker">${esc(c?.name || "")}</div><div style="font-family:var(--font-display);font-size:1.25em;margin:4px 0 10px;">${esc(b.title)}</div><div style="display:flex;gap:8px;"><button class="luke-btn sm" data-ar-res="${esc(b.id)}">Restore</button><button class="luke-btn sm danger" data-ar-del="${esc(b.id)}">Delete</button></div></div>`;
            }).join("")}
          </div>
        </div>
      `;
    }

    if (m.type === "feedback") {
      return `
        <div class="mono-scrim" id="mono-scrim">
          <div class="mono-sheet" style="max-width:460px;" onclick="event.stopPropagation()">
            <div style="font-family:var(--font-display);font-style:italic;font-size:1.5em;margin-bottom:14px;">Send feedback</div>
            <textarea class="note-ta" id="fb-msg" rows="4" placeholder="What feels great or what should improve?"></textarea>
            <div style="display:flex;gap:10px;margin-top:16px;">
              <button class="luke-btn" id="modal-close">Cancel</button>
              <button class="luke-btn solid" style="flex:1;" id="fb-send">Send</button>
            </div>
          </div>
        </div>
      `;
    }

    return "";
  }

  // ── Main Render & Event Wiring ──────────────────────────────────────────
  let lastViewKey = "";
  let lastModalKey = "";

  function render() {
    reconcileTimers();
    const root = document.getElementById("web-root");
    if (!root) return;
    if (!ui.dockHabitId && getChatsSorted().length) ui.dockHabitId = getChatsSorted()[0].id;

    const viewKey = `${ui.view}:${ui.chatId || ""}:${ui.chatTab}`;
    const modalKey = ui.modal ? `${ui.modal.type}:${ui.modal.bnId || ui.modal.chatId || ""}` : "";
    const staticView = viewKey === lastViewKey;
    const staticModal = modalKey && modalKey === lastModalKey;
    lastViewKey = viewKey;
    lastModalKey = modalKey;

    const androidBanner = isAndroidBrowser() && !androidBannerDismissed ? `
      <div class="android-open-bar">
        <span>Open in Zen Android app</span>
        <span style="display:inline-flex;gap:8px;align-items:center;">
          <a href="${esc(buildAndroidAppIntentUrl(activeIncomingInviteToken))}" style="color:#fff;text-decoration:underline;">Open app</a>
          <button id="dismiss-android-bar" style="color:rgba(255,255,255,0.7);">×</button>
        </span>
      </div>
    ` : "";

    root.innerHTML = `
      <div class="${staticView ? "static-view" : ""} ${staticModal ? "static-modal" : ""}">
        ${androidBanner}
        ${renderTopHeader()}
        ${ui.view === "gallery" ? renderGalleryView() : (ui.view === "chat" ? renderChatView() : renderFullPresentationView())}
        ${renderBottomDock()}
        ${renderModal()}
      </div>
    `;
    bindEvents();
  }

  function bindDeck() {
    const stage = document.getElementById("web-dl-stage");
    if (!stage) return;

    stage.addEventListener("wheel", (e) => {
      if (Math.abs(e.deltaY) < 18) return;
      e.preventDefault();
      if (stage._wheelLock) return;
      stage._wheelLock = true;
      setTimeout(() => { stage._wheelLock = false; }, 320);
      ui.flippedId = null;
      ui.deckIndex += e.deltaY > 0 ? 1 : -1;
      syncDeckInPlace();
    }, { passive: false });

    stage.querySelectorAll(".dl-plate").forEach((plate) => {
      let sx = 0, sy = 0, dx = 0, dy = 0, down = false, lock = "";
      plate.addEventListener("pointerdown", (e) => {
        if (e.target.closest("button")) return;
        const off = Number(plate.dataset.offset);
        if (off !== 0) { ui.flippedId = null; ui.deckIndex += off; syncDeckInPlace(); return; }
        down = true; sx = e.clientX; sy = e.clientY; dx = 0; dy = 0; lock = "";
        plate.setPointerCapture(e.pointerId);
        plate.classList.add("dragging");
      });
      plate.addEventListener("pointermove", (e) => {
        if (!down) return;
        dx = e.clientX - sx; dy = e.clientY - sy;
        if (!lock && Math.hypot(dx, dy) > 8) lock = Math.abs(dx) >= Math.abs(dy) ? "x" : "y";
        if (lock === "x") {
          plate.style.transform = `translate3d(${dx}px, 0, 0) rotate(${(dx / 24).toFixed(2)}deg)`;
          const veil = plate.querySelector(".dl-swipe-veil");
          if (veil) {
            const isDone = plate.dataset.done === "1";
            veil.textContent = dx >= 0 ? (isDone ? "Completed" : "Complete") : (isDone ? "Undo" : "Not completed");
            veil.style.opacity = String(Math.min(1, Math.abs(dx) / 110));
          }
        } else if (lock === "y") {
          plate.style.transform = `translate3d(0, ${(dy * 0.4).toFixed(1)}px, 0)`;
        }
      });
      const end = () => {
        if (!down) return;
        down = false;
        plate.classList.remove("dragging");
        const veil = plate.querySelector(".dl-swipe-veil");
        if (veil) veil.style.opacity = "0";
        const dlId = plate.dataset.dlId;
        const bnId = plate.dataset.bnId;
        const chatId = plate.dataset.chatId;
        const isDone = plate.dataset.done === "1";
        if (!lock && Math.hypot(dx, dy) < 10) {
          ui.flippedId = ui.flippedId === dlId ? null : dlId;
          syncDeckInPlace();
          return;
        }
        if (lock === "x" && dx > 85) {
          if (!isDone) updateMilestoneState(chatId, bnId, dlId, { isCompleted: true, notCompleted: false });
          else syncDeckInPlace();
          return;
        }
        if (lock === "x" && dx < -85) {
          if (isDone) updateMilestoneState(chatId, bnId, dlId, { isCompleted: false, notCompleted: false });
          else updateMilestoneState(chatId, bnId, dlId, { isCompleted: false, notCompleted: true });
          return;
        }
        if (lock === "y" && Math.abs(dy) > 36) {
          ui.flippedId = null;
          ui.deckIndex += dy < 0 ? 1 : -1;
        }
        syncDeckInPlace();
      };
      plate.addEventListener("pointerup", end);
      plate.addEventListener("pointercancel", end);
    });

    stage.querySelectorAll("[data-dl-done]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.stopPropagation();
        const [chatId, bnId, dlId] = btn.dataset.dlDone.split(":");
        const bn = state.bottlenecks.find((b) => b.id === bnId);
        const ms = bn?.milestones?.find((x) => x.id === dlId);
        if (ms) {
          ui.flippedId = null;
          updateMilestoneState(chatId, bnId, dlId, { isCompleted: !ms.isCompleted, notCompleted: false });
        }
      });
    });

    stage.querySelectorAll("[data-dl-open]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.stopPropagation();
        const [chatId, bnId] = btn.dataset.dlOpen.split(":");
        ui.flippedId = null;
        ui.chatId = chatId;
        ui.modal = { type: "bottleneck", bnId };
        render();
      });
    });
  }

  function updateMilestoneState(chatId, bnId, msId, patch) {
    const bn = (state.bottlenecks || []).find((b) => b.id === bnId);
    if (!bn) return;
    const now = Date.now();
    bn.milestones = (bn.milestones || []).map((m) =>
      m.id === msId ? { ...m, ...patch, completedAtMs: patch.isCompleted ? now : null, updatedAtMs: now } : m
    );
    bn.updatedAtMs = now;
    saveState(true);
    pushSharedBottleneck(chatId, bn);
    // Remount deck only without refreshing chats!
    const host = document.getElementById("web-dl-host");
    if (host) { host.innerHTML = renderDeadlineDeckInner(); bindDeck(); } else render();
    if (patch.notCompleted) {
      toast("Moved to Not completed", () => updateMilestoneState(chatId, bnId, msId, { notCompleted: false, isCompleted: false }));
    }
  }

  function bindEvents() {
    document.getElementById("dismiss-android-bar")?.addEventListener("click", () => { androidBannerDismissed = true; render(); });
    document.getElementById("web-open-wrapped")?.addEventListener("click", () => { ui.wrapWeekOffset = 0; ui.modal = { type: "wrapped" }; render(); });
    document.getElementById("web-open-settings")?.addEventListener("click", () => { ui.modal = { type: "settings" }; render(); });
    document.getElementById("web-back-home")?.addEventListener("click", () => { ui.view = "gallery"; render(); });
    document.getElementById("web-open-stats")?.addEventListener("click", () => { ui.modal = { type: "stats" }; render(); });
    document.getElementById("web-pres-back")?.addEventListener("click", (e) => { ui.view = e.currentTarget.dataset.back || "gallery"; render(); });

    bindDeck();

    document.querySelectorAll("[data-open-chat]").forEach((el) => {
      el.addEventListener("click", () => {
        ui.chatId = el.dataset.openChat;
        ui.view = "chat";
        ui.chatTab = "tracker";
        render();
      });
    });

    document.querySelectorAll("[data-set-tab]").forEach((b) => {
      b.addEventListener("click", () => { ui.chatTab = b.dataset.setTab; render(); });
    });

    document.querySelectorAll("[data-open-bn]").forEach((el) => {
      el.addEventListener("click", () => { ui.modal = { type: "bottleneck", bnId: el.dataset.openBn }; render(); });
    });

    document.getElementById("web-new-bn")?.addEventListener("keydown", (e) => {
      if (e.key !== "Enter") return;
      const title = e.target.value.trim();
      if (!title) return;
      const now = Date.now();
      const bn = {
        id: uid("bn"), habitId: ui.chatId, title, solutionNotes: "", photoPaths: [],
        milestones: [], deletedMilestoneIds: [], isOvercome: false, isArchived: false,
        createdAtMs: now, updatedAtMs: now,
      };
      state.bottlenecks.unshift(bn);
      saveState(true);
      pushSharedBottleneck(ui.chatId, bn);
      render();
    });

    document.querySelectorAll("[data-edit-sess]").forEach((el) => {
      el.addEventListener("click", () => { ui.modal = { type: "session-edit", sessId: el.dataset.editSess }; render(); });
    });

    // Bottom Dock
    document.getElementById("bar-pick-bn")?.addEventListener("click", () => { ui.modal = { type: "bn-picker" }; render(); });
    document.querySelectorAll("[data-set-dur]").forEach((b) => {
      b.addEventListener("click", () => { ui.durMin = Number(b.dataset.setDur); render(); });
    });
    document.getElementById("bar-start-now")?.addEventListener("click", () => {
      const hid = ui.view === "chat" ? ui.chatId : ui.dockHabitId;
      const bnId = ui.view === "chat" ? state.lastBottlenecks?.[hid] : ui.dockBnId;
      startFocusSession(hid, bnId, ui.durMin);
    });
    document.getElementById("bar-new-chat")?.addEventListener("click", () => { ui.modal = { type: "chat-editor" }; render(); });
    document.getElementById("bar-open-chat")?.addEventListener("click", () => {
      const r = getActiveRunningSession();
      if (r) { ui.chatId = r.habitId; ui.view = "chat"; ui.chatTab = "tracker"; render(); }
    });
    document.getElementById("bar-plus10")?.addEventListener("click", () => plus10ActiveTimer(getActiveRunningSession()));
    document.getElementById("bar-finish-now")?.addEventListener("click", () => finishActiveTimer(getActiveRunningSession()));

    // Desktop Home Widgets actions
    document.querySelectorAll("[data-w-rm]").forEach((b) => {
      b.addEventListener("click", (e) => {
        e.stopPropagation();
        desktopWidgets = desktopWidgets.filter((w) => w.id !== b.dataset.wRm);
        saveDesktopWidgets();
        render();
      });
    });
    document.querySelectorAll("[data-wh-play]").forEach((b) => {
      b.addEventListener("click", (e) => {
        e.stopPropagation();
        const [hid, bnId] = b.dataset.whPlay.split(":");
        startFocusSession(hid, bnId || null, ui.durMin || 20);
      });
    });

    // Modal backdrop & buttons
    document.getElementById("mono-scrim")?.addEventListener("click", () => { ui.modal = null; render(); });
    document.getElementById("mono-expand-scrim")?.addEventListener("click", (e) => {
      const target = e.currentTarget.dataset.expand;
      ui.modal = null;
      ui.view = target;
      render();
    });
    document.getElementById("modal-close")?.addEventListener("click", () => { ui.modal = null; render(); });

    // Wrap-Up Week navigation & Scroll cue & Share PNG
    document.querySelectorAll("[data-wk-step]").forEach((b) => {
      b.addEventListener("click", () => {
        const next = ui.wrapWeekOffset + Number(b.dataset.wkStep);
        if (next > 0) return;
        ui.wrapWeekOffset = next;
        render();
      });
    });
    document.querySelectorAll("[data-wk-now]").forEach((b) => {
      b.addEventListener("click", () => { ui.wrapWeekOffset = 0; render(); });
    });
    document.getElementById("m-dl-png")?.addEventListener("click", downloadShareCardPng);

    const scroller = document.getElementById("web-wrap-scroller");
    const cue = document.getElementById("web-wrap-cue");
    if (scroller && cue) {
      const syncCue = () => {
        const atEnd = scroller.scrollTop + scroller.clientHeight >= scroller.scrollHeight - 24;
        cue.classList.toggle("hidden", atEnd);
      };
      scroller.addEventListener("scroll", syncCue, { passive: true });
      document.getElementById("web-wrap-next")?.addEventListener("click", () => {
        scroller.scrollBy({ top: scroller.clientHeight, behavior: "smooth" });
      });
    }

    // Stats actions
    document.getElementById("m-stats-edit")?.addEventListener("click", () => { ui.modal = { type: "chat-editor", chatId: ui.chatId }; render(); });
    document.getElementById("m-stats-invite")?.addEventListener("click", () => {
      if (!auth?.token) { ui.modal = { type: "auth" }; render(); return; }
      ui.modal = { type: "invite", chatId: ui.chatId }; render();
    });
    document.getElementById("m-stats-leave")?.addEventListener("click", async () => {
      const link = getSharedLink(ui.chatId);
      if (!link || !confirm("Leave this shared chat?")) return;
      await fetch(`/api/shared/spaces/${encodeURIComponent(link.spaceId)}/leave`, { method: "POST", headers: { Authorization: `Bearer ${auth.token}` } });
      delete state.sharedLinks[ui.chatId];
      state.habits = state.habits.filter((h) => h.id !== ui.chatId);
      state.bottlenecks = state.bottlenecks.filter((b) => b.habitId !== ui.chatId);
      saveState(true);
      ui.modal = null; ui.view = "gallery"; render();
    });

    // Bottleneck Canvas bindings
    if (ui.modal?.type === "bottleneck") {
      const bn = state.bottlenecks.find((b) => b.id === ui.modal.bnId);
      const persistBn = (push = true) => {
        if (!bn) return;
        const { solutionNotes, photoPaths } = serializeBlocksToNotes(ui.modal.blocks || []);
        bn.solutionNotes = solutionNotes;
        bn.photoPaths = photoPaths;
        bn.updatedAtMs = Date.now();
        bn.notesUpdatedAtMs = bn.updatedAtMs;
        bn.photosUpdatedAtMs = bn.updatedAtMs;
        saveState(true);
        if (push) pushSharedBottleneck(bn.habitId, bn);
      };

      const titleEl = document.getElementById("m-bn-title");
      if (titleEl) {
        const autoGrow = (el) => { el.style.height = "auto"; el.style.height = `${el.scrollHeight}px`; };
        autoGrow(titleEl);
        titleEl.addEventListener("input", () => { autoGrow(titleEl); if (bn) { bn.title = titleEl.value; bn.titleUpdatedAtMs = Date.now(); persistBn(false); } });
        titleEl.addEventListener("blur", () => persistBn(true));
      }

      document.querySelectorAll("[data-blk-txt]").forEach((ta) => {
        const i = Number(ta.dataset.blkTxt);
        const autoGrow = () => { ta.style.height = "auto"; ta.style.height = `${ta.scrollHeight}px`; };
        autoGrow();
        ta.addEventListener("input", () => { autoGrow(); ui.modal.blocks[i].value = ta.value; persistBn(false); });
        ta.addEventListener("blur", () => persistBn(true));
      });
      document.querySelectorAll("[data-blk-chk]").forEach((b) => {
        b.addEventListener("click", () => { const i = Number(b.dataset.blkChk); ui.modal.blocks[i].checked = !ui.modal.blocks[i].checked; persistBn(true); render(); });
      });
      document.querySelectorAll("[data-blk-chk-inp]").forEach((inp) => {
        const i = Number(inp.dataset.blkChkInp);
        inp.addEventListener("input", () => { ui.modal.blocks[i].value = inp.value; persistBn(false); });
        inp.addEventListener("blur", () => persistBn(true));
      });
      document.querySelectorAll("[data-blk-rm]").forEach((b) => {
        b.addEventListener("click", () => { ui.modal.blocks.splice(Number(b.dataset.blkRm), 1); persistBn(true); render(); });
      });
      document.querySelectorAll("[data-voice-play]").forEach((b) => {
        b.addEventListener("click", () => toggleAudioPlay(b.dataset.voicePlay));
      });

      document.getElementById("m-add-chk")?.addEventListener("click", () => {
        ui.modal.blocks.splice(Math.max(0, ui.modal.blocks.length - 1), 0, { id: uid("blk"), type: "check", checked: false, value: "" });
        persistBn(true); render();
      });

      document.getElementById("m-add-photo")?.addEventListener("change", async (e) => {
        const file = e.target.files?.[0];
        if (!file) return;
        try {
          toast("Uploading photo…");
          const url = await uploadMediaBlob(file, file.type || "image/jpeg");
          ui.modal.blocks.splice(Math.max(0, ui.modal.blocks.length - 1), 0, { id: uid("blk"), type: "photo", url });
          persistBn(true); render();
        } catch (err) { toast(err.message || "Photo upload failed"); }
      });

      const startOrStopVoice = async (isDeadline) => {
        const flagKey = isDeadline ? "recordingDeadlineVoice" : "recordingVoice";
        if (ui[flagKey] && ui.mediaRecorder) {
          ui[flagKey] = false;
          ui.mediaRecorder.stop();
          return;
        }
        try {
          const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
          const startedAt = Date.now();
          const mime = MediaRecorder.isTypeSupported("audio/mp4") ? "audio/mp4" : (MediaRecorder.isTypeSupported("audio/webm") ? "audio/webm" : "");
          const rec = mime ? new MediaRecorder(stream, { mimeType: mime }) : new MediaRecorder(stream);
          const chunks = [];
          rec.ondataavailable = (ev) => { if (ev.data.size > 0) chunks.push(ev.data); };
          rec.onstop = async () => {
            stream.getTracks().forEach((t) => t.stop());
            const durSec = Math.max(1, Math.round((Date.now() - startedAt) / 1000));
            const blob = new Blob(chunks, { type: rec.mimeType || "audio/webm" });
            try {
              toast("Uploading voice message…");
              const url = await uploadMediaBlob(blob, blob.type);
              if (isDeadline && bn) {
                const dueKey = document.getElementById("m-add-dl-date")?.value || localDateKey();
                const noteTxt = document.getElementById("m-add-dl-txt")?.value?.trim() || "";
                bn.milestones = bn.milestones || [];
                bn.milestones.push({ id: uid("ms"), dueDateKey: dueKey, note: noteTxt, isCompleted: false, notCompleted: false, audioPath: url, audioDurationSec: durSec, updatedAtMs: Date.now() });
                persistBn(true);
              } else {
                ui.modal.blocks.splice(Math.max(0, ui.modal.blocks.length - 1), 0, { id: uid("blk"), type: "voice", url, durationSec: durSec });
                persistBn(true);
              }
              toast("Voice message added");
              render();
            } catch (err) { toast(err.message || "Voice upload failed"); render(); }
          };
          ui.mediaRecorder = rec;
          ui[flagKey] = true;
          rec.start();
          render();
        } catch {
          toast("Allow microphone permission to record voice");
        }
      };

      document.getElementById("m-add-voice")?.addEventListener("click", () => startOrStopVoice(false));
      document.getElementById("m-add-dl-voice")?.addEventListener("click", () => startOrStopVoice(true));

      document.getElementById("m-add-dl-btn")?.addEventListener("click", () => {
        const txt = document.getElementById("m-add-dl-txt")?.value?.trim();
        const dueKey = document.getElementById("m-add-dl-date")?.value || localDateKey();
        if (!txt || !bn) return;
        bn.milestones = bn.milestones || [];
        bn.milestones.push({ id: uid("ms"), dueDateKey: dueKey, note: txt, isCompleted: false, notCompleted: false, updatedAtMs: Date.now() });
        persistBn(true); render();
      });

      document.querySelectorAll("[data-m-dl-done]").forEach((b) => {
        b.addEventListener("click", () => {
          const id = b.dataset.mDlDone;
          const ms = bn?.milestones?.find((x) => x.id === id);
          if (ms) { ms.isCompleted = !ms.isCompleted; ms.notCompleted = false; ms.completedAtMs = ms.isCompleted ? Date.now() : null; ms.updatedAtMs = Date.now(); persistBn(true); render(); }
        });
      });
      document.querySelectorAll("[data-m-dl-restore]").forEach((b) => {
        b.addEventListener("click", () => {
          const ms = bn?.milestones?.find((x) => x.id === b.dataset.mDlRestore);
          if (ms) { ms.notCompleted = false; ms.updatedAtMs = Date.now(); persistBn(true); render(); }
        });
      });

      document.getElementById("m-bn-focus")?.addEventListener("click", () => {
        if (!bn) return;
        state.lastBottlenecks[bn.habitId] = bn.id;
        ui.chatId = bn.habitId; ui.dockHabitId = bn.habitId; ui.dockBnId = bn.id;
        ui.modal = null; ui.view = "chat"; ui.chatTab = "tracker";
        saveState(true); render();
      });
      document.getElementById("m-bn-overcome")?.addEventListener("click", () => {
        if (!bn) return;
        bn.isOvercome = !bn.isOvercome; bn.statusUpdatedAtMs = Date.now();
        persistBn(true); ui.modal = null; render();
      });
      document.getElementById("m-bn-archive")?.addEventListener("click", () => {
        if (!bn) return;
        bn.isArchived = true; bn.archivedAtMs = Date.now(); bn.statusUpdatedAtMs = Date.now();
        persistBn(true); ui.modal = null; render();
      });
    }

    // Settings bindings
    document.getElementById("s-auth-btn")?.addEventListener("click", () => {
      if (auth?.token) {
        auth = null; localStorage.removeItem(AUTH_KEY); toast("Signed out"); render();
      } else {
        ui.modal = { type: "auth", signup: false }; render();
      }
    });
    document.getElementById("s-add-chat")?.addEventListener("click", () => { ui.modal = { type: "chat-editor" }; render(); });
    document.querySelectorAll("[data-s-edit-chat]").forEach((b) => {
      b.addEventListener("click", () => { ui.modal = { type: "chat-editor", chatId: b.dataset.sEditChat }; render(); });
    });
    document.getElementById("s-join-shared")?.addEventListener("click", () => { ui.modal = { type: "join-shared" }; render(); });
    document.getElementById("s-sync-now")?.addEventListener("click", () => {
      if (!auth?.token) { ui.modal = { type: "auth" }; render(); } else syncWithServer({ showFeedback: true });
    });
    document.getElementById("s-open-widgets")?.addEventListener("click", () => { ui.armedWidgetId = null; ui.modal = { type: "widgets" }; render(); });
    document.getElementById("w-back-set")?.addEventListener("click", () => { ui.modal = { type: "settings" }; render(); });
    document.querySelectorAll("[data-w-arm]").forEach((el) => {
      el.addEventListener("click", () => { ui.armedWidgetId = ui.armedWidgetId === el.dataset.wArm ? null : el.dataset.wArm; render(); });
    });
    document.querySelectorAll("[data-w-add]").forEach((b) => {
      b.addEventListener("click", (e) => {
        e.stopPropagation();
        desktopWidgets.push({ id: uid("w"), type: b.dataset.wAdd, chatId: null, bottleneckId: null });
        saveDesktopWidgets();
        ui.armedWidgetId = null;
        toast("Added widget to Desktop Home");
        render();
      });
    });
    document.getElementById("s-archive")?.addEventListener("click", () => { ui.modal = { type: "archive" }; render(); });
    document.getElementById("ar-back")?.addEventListener("click", () => { ui.modal = { type: "settings" }; render(); });
    document.querySelectorAll("[data-ar-res]").forEach((b) => {
      b.addEventListener("click", () => {
        const bn = state.bottlenecks.find((x) => x.id === b.dataset.arRes);
        if (bn) { bn.isArchived = false; bn.updatedAtMs = Date.now(); saveState(true); render(); }
      });
    });
    document.querySelectorAll("[data-ar-del]").forEach((b) => {
      b.addEventListener("click", () => {
        state.bottlenecks = state.bottlenecks.filter((x) => x.id !== b.dataset.arDel);
        state.deletedBottleneckIds = Array.from(new Set([...(state.deletedBottleneckIds || []), b.dataset.arDel]));
        saveState(true); render();
      });
    });
    document.getElementById("s-export")?.addEventListener("click", () => {
      const blob = new Blob([JSON.stringify(state, null, 2)], { type: "application/json" });
      const a = document.createElement("a");
      a.href = URL.createObjectURL(blob); a.download = `zen_backup_${localDateKey()}.json`; a.click();
      toast("Exported JSON backup");
    });
    document.getElementById("s-import-file")?.addEventListener("change", async (e) => {
      const file = e.target.files?.[0];
      if (!file) return;
      try {
        const parsed = JSON.parse(await file.text());
        state = normalizeState(parsed.data || parsed);
        saveState(true); toast("Backup restored"); ui.modal = null; render();
      } catch { toast("Invalid JSON backup"); }
    });
    document.getElementById("s-scale")?.addEventListener("input", (e) => {
      textScale = applyTextScale(SCALE_STOPS[Number(e.target.value)] || 1);
      render();
    });
    document.getElementById("s-toggle-ac")?.addEventListener("click", () => {
      autocorrectOn = !autocorrectOn;
      localStorage.setItem(AUTOCORRECT_KEY, autocorrectOn ? "1" : "0");
      render();
    });
    document.getElementById("s-target")?.addEventListener("click", () => {
      const opts = [120, 180, 240, 300, 360];
      const cur = state.dailyZenTargetMinutes || 240;
      state.dailyZenTargetMinutes = opts[(opts.indexOf(cur) + 1) % opts.length];
      saveState(true); render();
    });
    document.getElementById("s-feedback")?.addEventListener("click", () => { ui.modal = { type: "feedback" }; render(); });

    // Chat Editor bindings
    document.querySelectorAll("[data-ce-g]").forEach((b) => {
      b.addEventListener("click", () => { ui.modal.goalMin = Number(b.dataset.ceG); render(); });
    });
    document.querySelectorAll("[data-ce-c]").forEach((b) => {
      b.addEventListener("click", () => { ui.modal.colorId = b.dataset.ceC; render(); });
    });
    document.getElementById("ce-save")?.addEventListener("click", () => {
      const name = document.getElementById("ce-name")?.value?.trim();
      if (!name) return toast("Enter a chat title");
      const ex = ui.modal.chatId ? getChat(ui.modal.chatId) : null;
      const now = Date.now();
      if (ex) {
        if (!isMemberSharedChat(ex.id)) { ex.name = name; ex.defaultSessionTitle = name; }
        ex.goal = ui.modal.goalMin || ex.goal;
        ex.calendarColorId = ui.modal.colorId || ex.calendarColorId;
        ex.updatedAtMs = now;
      } else {
        const maxOrder = state.habits.reduce((m, h) => Math.max(m, h.sortOrder || 0), 0);
        state.habits.push({
          id: uid("chat"), name, type: "timed", purpose: "", goal: ui.modal.goalMin || 60,
          goalUnit: "min", defaultSessionTitle: name, calendarColorId: ui.modal.colorId || V5_PALETTE[0].id,
          presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: maxOrder + 1, createdAt: now, updatedAtMs: now, isArchived: false,
        });
      }
      saveState(true); ui.modal = null; render();
    });
    document.getElementById("ce-del")?.addEventListener("click", () => {
      const ex = ui.modal.chatId ? getChat(ui.modal.chatId) : null;
      if (!ex || !confirm(`Delete "${ex.name}"?`)) return;
      state.deletedHabitIds = Array.from(new Set([...(state.deletedHabitIds || []), ex.id]));
      state.habits = state.habits.filter((h) => h.id !== ex.id);
      state.sessions = state.sessions.filter((s) => s.habitId !== ex.id);
      state.bottlenecks = state.bottlenecks.filter((b) => b.habitId !== ex.id);
      saveState(true); ui.modal = null; ui.view = "gallery"; render();
    });

    // Bottleneck Picker bindings
    document.querySelectorAll("[data-pick-bn]").forEach((b) => {
      b.addEventListener("click", () => {
        const [hid, bnId] = b.dataset.pickBn.split(":");
        ui.dockHabitId = hid;
        ui.dockBnId = bnId || null;
        state.lastBottlenecks[hid] = bnId || "";
        saveState(false);
        ui.modal = null; render();
      });
    });

    // Session edit bindings
    document.getElementById("se-save")?.addEventListener("click", () => {
      const id = ui.modal.sessId;
      state.sessionBottleneckNotes[id] = document.getElementById("se-note")?.value?.trim() || "";
      saveState(true); ui.modal = null; render();
    });
    document.getElementById("se-del")?.addEventListener("click", () => {
      const id = ui.modal.sessId;
      state.sessions = state.sessions.filter((s) => s.id !== id);
      state.deletedSessionIds = Array.from(new Set([...(state.deletedSessionIds || []), id]));
      saveState(true); ui.modal = null; render();
    });

    // Auth bindings
    document.getElementById("auth-flip")?.addEventListener("click", () => { ui.modal.signup = !ui.modal.signup; render(); });
    document.getElementById("auth-submit")?.addEventListener("click", async () => {
      const email = document.getElementById("auth-email")?.value?.trim() || "";
      const password = document.getElementById("auth-pass")?.value || "";
      const name = document.getElementById("auth-name")?.value?.trim() || "";
      const errEl = document.getElementById("auth-err");
      try {
        const endpoint = ui.modal.signup ? "/api/auth/signup" : "/api/auth/login";
        const res = await fetch(endpoint, {
          method: "POST", headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ email, password, name }),
        });
        const data = await res.json();
        if (!res.ok) { if (errEl) errEl.textContent = data.error || "Sign in failed"; return; }
        auth = { token: data.token, user: data.user };
        localStorage.setItem(AUTH_KEY, JSON.stringify(auth));
        ui.modal = null;
        await syncWithServer({ showFeedback: true, forcePullFirst: true });
        if (activeIncomingInviteToken) await acceptInviteToken(activeIncomingInviteToken);
      } catch { if (errEl) errEl.textContent = "Network error"; }
    });

    // Join shared invite
    document.getElementById("join-submit")?.addEventListener("click", async () => {
      const tok = extractInviteToken(document.getElementById("join-link-inp")?.value || "");
      if (!tok) return toast("Paste a valid invite link");
      if (!auth?.token) { activeIncomingInviteToken = tok; ui.modal = { type: "auth" }; render(); return; }
      await acceptInviteToken(tok);
    });

    // Create invite link
    document.getElementById("inv-create")?.addEventListener("click", async () => {
      const chat = getChat(ui.modal.chatId);
      const selectedIds = [...document.querySelectorAll(".inv-bn-chk:checked")].map((x) => x.value);
      if (!selectedIds.length) return toast("Select at least one bottleneck");
      try {
        const res = await fetch("/api/shared/invites", {
          method: "POST",
          headers: { "Content-Type": "application/json", Authorization: `Bearer ${auth.token}` },
          body: JSON.stringify({
            habitId: chat.id, chatName: chat.name, chatPurpose: chat.purpose || "",
            calendarColorId: chat.calendarColorId,
            allowedBottleneckIds: selectedIds,
            bottlenecks: state.bottlenecks.filter((b) => b.habitId === chat.id),
          }),
        });
        const data = await res.json();
        if (!res.ok) return toast(data.error || "Could not create invite");
        if (data.space) reconcileSharedSpaces([data.space]);
        ui.modal.inviteUrl = data.inviteUrl || `${location.origin}/?invite=${data.token}`;
        render();
      } catch { toast("Offline — could not create invite"); }
    });
    document.getElementById("inv-copy")?.addEventListener("click", () => {
      navigator.clipboard?.writeText(ui.modal.inviteUrl || "");
      toast("Invitation link copied");
    });

    // Feedback
    document.getElementById("fb-send")?.addEventListener("click", async () => {
      const message = document.getElementById("fb-msg")?.value?.trim();
      if (!message) return;
      try {
        await fetch("/api/feedback", {
          method: "POST",
          headers: { "Content-Type": "application/json", ...(auth?.token ? { Authorization: `Bearer ${auth.token}` } : {}) },
          body: JSON.stringify({ message, category: "General", appVersion: "6.0.0", platform: "web" }),
        });
        ui.modal = null; toast("Thank you — feedback sent"); render();
      } catch { toast("Could not send right now"); }
    });
  }

  async function acceptInviteToken(token) {
    try {
      const res = await fetch("/api/shared/invites/accept", {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${auth.token}` },
        body: JSON.stringify({ token }),
      });
      const data = await res.json();
      if (!res.ok) return toast(data.error || "Invalid or used invite");
      if (data.space) reconcileSharedSpaces([data.space]);
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
      activeIncomingInviteToken = "";
      ui.modal = null;
      toast("Joined shared chat");
      render();
    } catch { toast("Could not join right now"); }
  }

  // ── Live Intervals (1s timer tick, 3.6s auto-translating deadline widget, 4s collab sync) ──
  setInterval(() => {
    const r = getActiveRunningSession();
    if (!r) return;
    if (reconcileTimers()) { render(); return; }
    const clk = computeClock(r);
    const el = document.getElementById("web-live-clock");
    if (el) el.textContent = clk.text;
    const prog = document.getElementById("web-live-prog");
    if (prog) prog.style.width = `${clk.pct.toFixed(1)}%`;
  }, 1000);

  setInterval(() => {
    document.querySelectorAll("[data-wdl-stage]").forEach((st) => {
      if (st.dataset.wdlArmed === "1") return;
      const n = Number(st.dataset.wdlCount || 0);
      if (n <= 1) return;
      const key = st.dataset.wdlStage;
      const next = ((ui.wdlIdxByKey[key] || 0) + 1) % n;
      ui.wdlIdxByKey[key] = next;
      const showN = Math.min(n, 4);
      st.querySelectorAll(".web-wdl-card").forEach((c) => {
        const i = Number(c.dataset.wdlI);
        const off = (i - next + n) % n;
        const y = Math.min(off, showN) * 20;
        const sc = (1 - Math.min(off, showN) * 0.05).toFixed(4);
        c.style.transform = `translate3d(0,${y}px,0) scale(${sc})`;
        c.style.opacity = off >= showN ? "0" : Math.max(0.45, 1 - off * 0.16).toFixed(2);
        c.style.zIndex = String(20 - off);
      });
    });
  }, 3600);

  setInterval(() => { pollActiveSharedSpace(); }, 4000);

  // Register Service Worker & Check URL ?invite=...
  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("/sw.js").catch(() => {});
  }
  const urlParams = new URLSearchParams(window.location.search);
  const incomingInv = urlParams.get("invite");
  if (incomingInv) {
    activeIncomingInviteToken = extractInviteToken(incomingInv);
    window.history.replaceState({}, "", window.location.pathname);
    if (auth?.token) acceptInviteToken(activeIncomingInviteToken);
    else ui.modal = { type: "join-shared", prefill: activeIncomingInviteToken };
  }

  render();
  if (auth?.token) syncWithServer({ showFeedback: false });
})();
