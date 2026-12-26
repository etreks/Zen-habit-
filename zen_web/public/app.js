(() => {
  const STORAGE_KEY = "zen_web_state_v1";
  const AUTH_KEY = "zen_web_auth_v1";
  const THEME_KEY = "zen_web_theme_v1";
  const WRAPPED_VIEWED_KEY = "zen_web_last_wrapped_week_v1";
  const KEEP_GOING_MS = 2 * 60 * 1000;

  const CALENDAR_COLORS = [
    { id: "1", name: "Lavender", hex: "#7986CB" },
    { id: "2", name: "Sage", hex: "#33B679" },
    { id: "3", name: "Grape", hex: "#8E24AA" },
    { id: "4", name: "Flamingo", hex: "#E67C73" },
    { id: "5", name: "Banana", hex: "#F6BF26" },
    { id: "6", name: "Tangerine", hex: "#F4511E" },
    { id: "7", name: "Peacock", hex: "#039BE5" },
    { id: "8", name: "Graphite", hex: "#616161" },
    { id: "9", name: "Blueberry", hex: "#3F51B5" },
    { id: "10", name: "Basil", hex: "#0B8043" },
    { id: "11", name: "Tomato", hex: "#D50000" }
  ];

  const FLEX_PRESETS = [10, 20, 30, 40, -1];
  const DEEP_PRESETS = [25, 45, 60, 90, -1];

  const DEFAULT_HABITS = [
    { id: "deep_work", name: "Deep Work", type: "timed", purpose: "Focus in deliberate blocks without distraction.", goal: 60, goalUnit: "min", defaultSessionTitle: "Deep Work", calendarColorId: "9", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 1, createdAt: Date.now(), isArchived: false },
    { id: "workout", name: "Workout", type: "timed", purpose: "Show up daily and move with intention.", goal: 60, goalUnit: "min", defaultSessionTitle: "Workout", calendarColorId: "10", presetsJson: JSON.stringify([15, 30, 45, 60, -1]), sortOrder: 2, createdAt: Date.now(), isArchived: false },
    { id: "build", name: "Build", type: "timed", purpose: "Create, design, and make things worth being proud of.", goal: 60, goalUnit: "min", defaultSessionTitle: "Build", calendarColorId: "3", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 3, createdAt: Date.now(), isArchived: false },
    { id: "reading", name: "Reading", type: "timed", purpose: "Read steadily every day at a calm pace.", goal: 30, goalUnit: "min", defaultSessionTitle: "Reading", calendarColorId: "5", presetsJson: JSON.stringify(FLEX_PRESETS), sortOrder: 4, createdAt: Date.now(), isArchived: false }
  ];

  // Utility helpers
  const colorById = (id) => CALENDAR_COLORS.find((c) => c.id === String(id)) || CALENDAR_COLORS[8];
  const uid = (prefix = "id") => `${prefix}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 8)}`;

  function localDateKey(d = new Date()) {
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, "0");
    const day = String(d.getDate()).padStart(2, "0");
    return `${y}-${m}-${day}`;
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

  function weekKeysFor(ref = new Date()) {
    const d = new Date(ref.getFullYear(), ref.getMonth(), ref.getDate());
    const day = (d.getDay() + 6) % 7; // Mon=0..Sun=6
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

  const STARTER_HABIT_IDS = new Set(["deep_work", "workout", "build", "reading"]);

  function createFreshState() {
    return {
      ownerUserId: null,
      updatedAtMs: Date.now(),
      deletedHabitIds: [],
      habits: DEFAULT_HABITS.map((h) => ({ ...h })),
      sessions: [],
      sessionBlocks: [],
      bottlenecks: [],
      sessionBottlenecks: {},
      sessionBottleneckNotes: {},
      lastBottlenecks: {}
    };
  }

  function isUntouchedStarterState(st) {
    if (!st) return true;
    if ((st.sessions || []).length > 0) return false;
    if ((st.bottlenecks || []).length > 0) return false;
    if ((st.deletedHabitIds || []).length > 0) return false;
    const habits = st.habits || [];
    if (habits.length === 0) return true;
    return habits.every((h) => STARTER_HABIT_IDS.has(h.id));
  }

  // Persistent State
  function loadState() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (parsed && Array.isArray(parsed.habits)) return parsed;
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
  let route = { name: "home" }; // home | chat | stats | settings | wrapped
  let chatTab = "tracker"; // tracker | bottlenecks
  let selectedPresetByHabit = {};
  let expandedBnIds = new Set();
  let expandedSessionIds = new Set();
  let pendingScrollToToday = true;
  let lastScrolledChatId = null;
  let statsWeekOffset = 0;
  let posterDark = true;
  let syncing = false;
  let lastSyncIso = null;
  let lastAutoSyncMs = 0;
  let lastActiveHabitId = state.habits[0]?.id || null;

  const isDesktop = () => window.innerWidth >= 860;

  function applyTheme() {
    document.documentElement.setAttribute("data-theme", theme);
    const meta = document.getElementById("meta-theme-color");
    if (meta) meta.setAttribute("content", theme === "dark" ? "#09090B" : "#F7F7F5");
  }

  function saveState(shouldSync = true) {
    state.updatedAtMs = Date.now();
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    if (shouldSync && auth?.token) {
      syncWithServer();
    }
  }

  function showToast(msg) {
    const root = document.getElementById("toast-root");
    root.innerHTML = `<div class="toast">${esc(msg)}</div>`;
    clearTimeout(showToast._t);
    showToast._t = setTimeout(() => {
      root.innerHTML = "";
    }, 2400);
  }

  async function syncWithServer(showFeedback = false) {
    if (!auth?.token || syncing) return;
    syncing = true;
    try {
      const userId = auth?.user?.id || null;
      const shouldPullFirst =
        (userId && state.ownerUserId && state.ownerUserId !== userId) ||
        (!state.ownerUserId && isUntouchedStarterState(state));

      if (shouldPullFirst) {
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
          if (remote && ((remote.habits && remote.habits.length > 0) || (remote.sessions && remote.sessions.length > 0))) {
            state = { ...remote, ownerUserId: userId };
            localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
            lastActiveHabitId = state.habits[0]?.id || null;
            lastSyncIso = new Date().toISOString();
            lastAutoSyncMs = Date.now();
            if (showFeedback) showToast("Loaded your Zen account data.");
            render();
            return;
          }
          if (userId && state.ownerUserId && state.ownerUserId !== userId) {
            state = { ...createFreshState(), ownerUserId: userId };
          }
        }
      }

      const res = await fetch("/api/sync", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${auth.token}`
        },
        body: JSON.stringify(state)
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
        if (json?.data) {
          state = { ...json.data, ownerUserId: userId };
          localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
          if (!state.habits.some((h) => h.id === lastActiveHabitId)) {
            lastActiveHabitId = state.habits[0]?.id || null;
          }
          lastSyncIso = new Date().toISOString();
          lastAutoSyncMs = Date.now();
          if (showFeedback) showToast("Synced across your devices.");
          render();
        }
      }
    } catch {
      if (showFeedback) showToast("Offline — changes saved locally.");
    } finally {
      syncing = false;
    }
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

  // Actions
  function startTimedSession(habit, presetMinutes) {
    if (activeSessionFor(habit.id)) return;
    const now = Date.now();
    const isStopwatch = presetMinutes === -1;
    const duration = isStopwatch ? 0 : presetMinutes;
    const bnId = state.lastBottlenecks[habit.id];
    const bn = bnId ? state.bottlenecks.find((b) => b.id === bnId && !b.isOvercome) : null;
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
      const noteText = String(bn.solutionNotes || bn.solution || "").trim();
      if (noteText) state.sessionBottleneckNotes[s.id] = noteText;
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
    const linkedBnId = state.sessionBottlenecks?.[session.id];
    const linkedBn = linkedBnId ? state.bottlenecks.find((b) => b.id === linkedBnId) : null;
    if (linkedBn) {
      const latestNote = String(linkedBn.solutionNotes || linkedBn.solution || "").trim();
      if (latestNote) state.sessionBottleneckNotes[session.id] = latestNote;
    }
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

  // Modal helpers
  function closeModal() {
    document.getElementById("modal-root").innerHTML = "";
  }

  function openChatEditor(existing = null) {
    const isEdit = Boolean(existing);
    let colorId = existing ? existing.calendarColorId : "9";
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
              <div style="width:28px;height:28px;border-radius:50%;background:${colorById(colorId).hex};flex-shrink:0;"></div>
              <input id="ce-name" class="input-borderless" placeholder="Study, Running, Piano…" value="${esc(curName)}" />
            </div>
            <div style="padding-left:42px;margin-top:10px;">
              <textarea id="ce-bio" class="bio-borderless" rows="2" placeholder="Add a short description or bio…">${esc(curBio)}</textarea>
            </div>
            <div class="hairline" style="margin:18px 0;"></div>
            <span class="field-label">Color</span>
            <div class="swatch-grid">
              ${CALENDAR_COLORS.map((c) => `
                <button type="button" class="swatch ${c.id === colorId ? "selected" : ""}" data-cid="${c.id}">
                  <div class="swatch-inner" style="background:${c.hex};"></div>
                </button>
              `).join("")}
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
            ${isEdit ? `<button type="button" id="ce-delete" style="width:100%;margin-top:20px;padding:12px;border:none;background:transparent;color:var(--red);font-family:'ZenHeading',sans-serif;font-size:14px;cursor:pointer;">Delete chat</button>` : ""}
          </div>
        </div>
      `;

      root.querySelector("#sheet-bg").onclick = closeModal;
      root.querySelectorAll("[data-cid]").forEach((b) => {
        b.onclick = () => { colorId = b.dataset.cid; renderSheet(); };
      });
      root.querySelectorAll("[data-goal]").forEach((b) => {
        b.onclick = () => { goal = Number(b.dataset.goal); renderSheet(); };
      });
      root.querySelectorAll("[data-style]").forEach((b) => {
        b.onclick = () => { style = b.dataset.style; renderSheet(); };
      });
      root.querySelector("#ce-save").onclick = () => {
        const name = root.querySelector("#ce-name").value.trim();
        const bio = root.querySelector("#ce-bio").value.trim();
        if (!name) return showToast("Give this chat a name.");
        const presets = style === "deep" ? DEEP_PRESETS : FLEX_PRESETS;
        if (isEdit) {
          existing.name = name;
          existing.purpose = bio;
          existing.calendarColorId = colorId;
          existing.goal = goal;
          existing.defaultSessionTitle = name;
          existing.presetsJson = JSON.stringify(presets);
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
            createdAt: Date.now(),
            isArchived: false
          });
        }
        saveState(true);
        closeModal();
        render();
      };
      if (isEdit) {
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

  function openBottleneckEditor(habitId, existing = null) {
    const root = document.getElementById("modal-root");
    root.innerHTML = `
      <div class="sheet-backdrop" id="sheet-bg">
        <div class="sheet" onclick="event.stopPropagation()">
          <div class="sheet-handle"></div>
          <div class="sheet-head">
            <div class="sheet-title">${existing ? "Edit bottleneck" : "New bottleneck"}</div>
            <button class="sheet-save" id="bn-save">Save</button>
          </div>
          <input id="bn-title" class="input-borderless" placeholder="What do you want to tackle?" value="${esc(existing?.title || "")}" autofocus />
          <div class="hairline" style="margin:14px 0;"></div>
          <textarea id="bn-notes" class="bio-borderless" rows="6" placeholder="Solution & approach…">${esc(existing?.solutionNotes || "")}</textarea>
        </div>
      </div>
    `;
    root.querySelector("#sheet-bg").onclick = closeModal;
    root.querySelector("#bn-save").onclick = () => {
      const title = root.querySelector("#bn-title").value.trim();
      const notes = root.querySelector("#bn-notes").value.trim();
      if (!title) return showToast("Write a title first.");
      const now = Date.now();
      if (existing) {
        existing.title = title;
        existing.solutionNotes = notes;
        existing.updatedAtMs = now;
      } else {
        state.bottlenecks.push({
          id: uid("bn"),
          habitId,
          title,
          solutionNotes: notes,
          photoPaths: [],
          isOvercome: false,
          createdAtMs: now,
          updatedAtMs: now,
          overcomeAtMs: null
        });
      }
      saveState(true);
      closeModal();
      render();
    };
  }

  function openBottleneckPicker(habit) {
    const activeBns = bottlenecksFor(habit.id).filter((b) => !b.isOvercome);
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
            <button class="m3-tile" data-pick="">
              <div class="m3-tile-text"><div class="m3-tile-title" style="color:var(--ink2);font-family:'ZenBody',sans-serif;font-weight:400;">General session</div></div>
              ${!curId ? "<span>✓</span>" : ""}
            </button>
            ${activeBns.map((b) => `
              <button class="m3-tile" data-pick="${esc(b.id)}">
                <span style="width:7px;height:7px;border-radius:50%;background:${col};flex-shrink:0;"></span>
                <div class="m3-tile-text"><div class="m3-tile-title">${esc(b.title)}</div></div>
                <span class="tabular" style="font-size:12.5px;color:var(--ink2);">${formatCompact(bnMins[b.id] || 0)}</span>
                ${curId === b.id ? "<span>✓</span>" : ""}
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

  function openAuthSheet() {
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
            <p style="font-size:13.5px;line-height:1.45;color:var(--ink2);margin-bottom:14px;">One account across Android, iOS &amp; Web. Existing accounts sign straight in; new emails create one automatically.</p>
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
            await syncWithServer(true);
            route = { name: "home" };
            render();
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
              appVersion: "1.2.4",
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

  // Build Generalized Weekly Wrap-Up Snapshot (works for 1..N custom chats!)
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

    // Bottlenecks Top 5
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

    // Rhythm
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

    // Dynamic 1..N Ranked Chats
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

    // Weekly daily points
    const dayLabels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
    let runningMins = valid.filter((s) => s.localDate < targetStart).reduce((a, s) => a + s.totalMinutes, 0);
    const dailyPoints = targetKeys.map((k, idx) => {
      const inc = valid.filter((s) => s.localDate === k).reduce((a, s) => a + s.totalMinutes, 0);
      runningMins += inc;
      return { label: dayLabels[idx], incHours: +(inc / 60).toFixed(1), cumHours: toIntHours(runningMins) };
    });

    // All-time weekly points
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

    const rowsHtml = state.habits.length === 0
      ? `<div class="empty-goal"><div class="h" style="font-size:16px;color:var(--ink);">No chats yet</div><div style="font-size:13.5px;">Tap + to create your first focus chat.</div></div>`
      : state.habits.map((h, idx) => {
          const active = activeSessionFor(h.id);
          const isRunning = active && active.status === "running";
          const hSessions = state.sessions.filter((s) => s.habitId === h.id);
          const todayMins = hSessions.filter((s) => s.localDate === today).reduce((a, s) => a + (s.totalMinutes || 0), 0);
          const activeBns = bottlenecksFor(h.id).filter((b) => !b.isOvercome);
          const last = hSessions[hSessions.length - 1];
          let preview = activeBns.length ? activeBns[0].title : (h.purpose || "");
          if (last) {
            if (last.status === "running") preview = last.title;
            else if (last.status === "awaiting_keep_going") preview = `${last.title} · keep going?`;
            else if (last.localDate === today) preview = `${last.title} · ${formatCompact(last.totalMinutes)}`;
          }
          const col = colorById(h.calendarColorId).hex;
          const isSelected = isDesktop() &&
            ((route.name === "chat" || route.name === "stats") ? route.habitId === h.id : (route.name === "home" && (lastActiveHabitId || state.habits[0]?.id) === h.id));
          return `
            <div class="chat-row ${isSelected ? "is-active" : ""}" data-open-chat="${esc(h.id)}">
              <div class="chat-dot-wrap">
                <div class="chat-dot" style="background:${col};"></div>
                ${isRunning ? `<div class="running-badge"></div>` : ""}
              </div>
              <div class="chat-meta">
                <div class="chat-row-top">
                  <div class="chat-title">${esc(h.name)}</div>
                  <div class="chat-today tabular ${isRunning ? "is-running" : todayMins > 0 ? "has-time" : ""}">${formatCompact(todayMins)}</div>
                </div>
                ${(preview || activeBns.length > 0) ? `
                  <div class="chat-row-bottom">
                    <div class="chat-preview ${isRunning ? "is-running" : ""}">${esc(preview)}</div>
                    ${activeBns.length > 0 ? `<div class="bn-count-pill tabular">${activeBns.length}</div>` : ""}
                  </div>
                ` : ""}
              </div>
            </div>
            ${idx < state.habits.length - 1 ? `<div class="row-sep"></div>` : ""}
          `;
        }).join("");

    return `
      <header class="home-header">
        <div class="brand-group">
          <img class="zen-wordmark" src="/assets/images/zen_wordmark.png" alt="Zen" />
          <span class="daily-hours tabular">${formatHHMM(todayTotalMins)}</span>
        </div>
        <div class="header-actions">
          <button class="icon-btn" id="btn-wrapped" aria-label="Weekly Wrap-Up">
            <svg width="17" height="17" viewBox="0 0 18 18" fill="none">
              <circle cx="9" cy="9" r="7.5" stroke="currentColor" stroke-width="1.25"/>
              <circle cx="9" cy="11.5" r="5" stroke="currentColor" stroke-width="1.25"/>
              <circle cx="9" cy="13.9" r="2.6" stroke="currentColor" stroke-width="1.25"/>
            </svg>
            ${unread ? `<span class="unread-dot"></span>` : ""}
          </button>
          <button class="icon-btn" id="btn-theme" aria-label="Toggle theme">
            ${theme === "dark"
              ? `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M4.93 19.07l1.41-1.41M17.66 6.34l1.41-1.41"/></svg>`
              : `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/></svg>`}
          </button>
          <button class="icon-btn" id="btn-settings" aria-label="Settings">
            <svg width="15" height="15" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.35" stroke-linecap="round">
              <line x1="2" y1="4" x2="14" y2="4"/><circle cx="5.5" cy="4" r="1.4" fill="var(--surface)"/>
              <line x1="2" y1="8" x2="14" y2="8"/><circle cx="10.5" cy="8" r="1.4" fill="var(--surface)"/>
              <line x1="2" y1="12" x2="14" y2="12"/><circle cx="6.5" cy="12" r="1.4" fill="var(--surface)"/>
            </svg>
          </button>
        </div>
      </header>
      <div class="hairline"></div>
      <main class="chat-list">${rowsHtml}</main>
      <button class="fab" id="btn-add-chat" aria-label="New chat">+</button>
    `;
  }

  function formatDayHeader(dateKey) {
    const todayKey = localDateKey();
    if (dateKey === todayKey) return "Today";
    const y = new Date();
    y.setDate(y.getDate() - 1);
    if (dateKey === localDateKey(y)) return "Yesterday";
    const parts = String(dateKey || "").split("-").map(Number);
    if (parts.length === 3) {
      const dt = new Date(parts[0], parts[1] - 1, parts[2]);
      return dt.toLocaleDateString([], { month: "short", day: "numeric" });
    }
    return dateKey;
  }

  function resolveSessionNote(session) {
    const direct = String(state.sessionBottleneckNotes?.[session.id] || "").trim();
    if (direct) return direct;
    const bnId = state.sessionBottlenecks?.[session.id];
    const bn =
      (bnId ? state.bottlenecks.find((b) => b.id === bnId) : null) ||
      state.bottlenecks.find(
        (b) =>
          b.habitId === session.habitId &&
          String(b.title || "").trim().toLowerCase() === String(session.title || "").trim().toLowerCase()
      );
    return String(bn?.solutionNotes || bn?.solution || "").trim();
  }

  function renderSessionBubble(s, col) {
    const note = resolveSessionNote(s);
    const hasNote = Boolean(note);
    const exp = hasNote && expandedSessionIds.has(s.id);
    const durLabel = s.isStopwatch && s.status === "running"
      ? "Stopwatch running"
      : `${s.totalMinutes || 0} min`;
    const timeLabel = new Date(s.startedAt).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
    return `
      <div class="session-bubble ${hasNote ? "has-note" : ""} ${exp ? "expanded" : ""}" ${hasNote ? `data-toggle-sess="${esc(s.id)}"` : ""} style="${s.status === "running" ? `border-color:${col}77;` : ""}">
        <div class="session-bubble-head">
          <span style="width:7px;height:7px;border-radius:50%;background:${col};flex-shrink:0;"></span>
          <div class="session-bubble-title">${esc(s.title)}</div>
          ${hasNote ? `<span class="session-bubble-chev">▸</span>` : ""}
        </div>
        <div class="session-bubble-sub tabular">
          <span>${esc(durLabel)}</span>
          <span style="color:var(--ink3);">${esc(timeLabel)}</span>
        </div>
        ${exp ? `<div class="session-bubble-note">${esc(note)}</div>` : ""}
      </div>
    `;
  }

  function renderChat(habitId) {
    const habit = state.habits.find((h) => h.id === habitId);
    if (!habit) { route = { name: "home" }; return renderHome(); }
    const col = colorById(habit.calendarColorId).hex;
    const today = localDateKey();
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
    const activeBns = bottlenecksFor(habit.id).filter((b) => !b.isOvercome);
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
                  <div style="display:flex;align-items:center;gap:7px;font-size:12.5px;color:var(--ink2);margin-bottom:4px;">
                    <span style="width:7px;height:7px;border-radius:50%;background:${col};display:inline-block;"></span>
                    <span>${esc(active.title)}</span>
                  </div>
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
                <div style="display:flex;align-items:center;gap:7px;font-size:12.5px;color:var(--ink2);margin-bottom:4px;">
                  <span style="width:7px;height:7px;border-radius:50%;background:${col};display:inline-block;"></span>
                  <span>${esc(active.title)}</span>
                </div>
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
                ${pinnedBn ? `<span style="width:7px;height:7px;border-radius:50%;background:${col};"></span>` : ""}
                <span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${pinnedBn ? esc(pinnedBn.title) : "General session"}</span>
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
              ? `<div class="empty-goal"><span style="width:10px;height:10px;border-radius:50%;background:${col};display:block;margin-bottom:6px;"></span><div class="h" style="font-size:16px;color:var(--ink);">Ready when you are</div><div style="font-size:14px;color:var(--ink2);" class="tabular">Goal: ${habit.goal} min</div></div>`
              : `<div class="chat-date-chip">Today</div>${todaySessions.map((s) => renderSessionBubble(s, col)).join("")}`}
          </div>
        `
      : (activeBns.length === 0
          ? `<div class="empty-goal"><div class="h" style="font-size:15.5px;color:var(--ink);">No bottlenecks yet</div><div style="font-size:13.5px;">Tap + to jot down what you want to work on next.</div></div>`
          : activeBns.map((bn) => {
              const exp = expandedBnIds.has(bn.id);
              const mins = bnMins[bn.id] || 0;
              return `
                <div class="bn-item">
                  <div class="bn-header" data-toggle-bn="${esc(bn.id)}">
                    <div class="bn-title-row">
                      <span style="color:var(--ink3);font-size:11px;">${exp ? "▾" : "▸"}</span>
                      <span class="bn-title">${esc(bn.title)}</span>
                    </div>
                    <span class="bn-time tabular">${formatCompact(mins)}</span>
                  </div>
                  ${exp ? `
                    <div class="bn-body">
                      ${bn.solutionNotes ? `<div class="bn-notes">${esc(bn.solutionNotes)}</div>` : `<div class="bn-notes" style="color:var(--ink3);">No notes yet.</div>`}
                      <div class="bn-actions">
                        <button class="mini-pill solid" data-focus-bn="${esc(bn.id)}">Focus</button>
                        <button class="mini-pill" data-edit-bn="${esc(bn.id)}">Edit</button>
                        <button class="mini-pill green" data-overcome-bn="${esc(bn.id)}">Overcome</button>
                      </div>
                    </div>
                  ` : ""}
                </div>
              `;
            }).join(""));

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
              <div class="goal-progress-left tabular"><strong>${esc(formatCompact(todayMins))}</strong> / ${esc(formatCompact(goalMins))} goal</div>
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
          <button class="back-btn desktop-hide-back" id="btn-back" aria-label="Back">←</button>
          <span class="h" style="font-size:17px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(habit.name)}</span>
        </div>
        <button class="icon-btn" id="btn-chat-stats" aria-label="Info and Stats">
          <svg width="15" height="15" viewBox="0 0 16 16" fill="currentColor">
            <rect x="2" y="8" width="2.6" height="6" rx="1"/>
            <rect x="6.7" y="4" width="2.6" height="10" rx="1"/>
            <rect x="11.4" y="2" width="2.6" height="12" rx="1"/>
          </svg>
        </button>
      </header>
      <div class="switcher-wrap">
        <div class="switcher" data-tab="${chatTab}">
          <div class="switcher-pill"></div>
          <button class="switcher-btn ${chatTab === "tracker" ? "active" : ""}" data-sw="tracker">Tracker</button>
          <button class="switcher-btn ${chatTab === "bottlenecks" ? "active" : ""}" data-sw="bottlenecks">Bottlenecks${activeBns.length ? ` · ${activeBns.length}` : ""}</button>
        </div>
      </div>
      <div class="hairline"></div>
      ${progressStripHtml}
      <div class="chat-body">${bodyHtml}</div>
      ${dockHtml}
      ${chatTab === "bottlenecks" ? `<button class="fab" id="btn-add-bn" aria-label="New bottleneck">+</button>` : ""}
    `;
  }

  function renderStats(habitId) {
    const habit = state.habits.find((h) => h.id === habitId);
    if (!habit) { route = { name: "home" }; return renderHome(); }
    const col = colorById(habit.calendarColorId).hex;
    const hSessions = state.sessions.filter((s) => s.habitId === habit.id && (s.totalMinutes || 0) > 0);
    const refDate = new Date();
    refDate.setDate(refDate.getDate() + statsWeekOffset * 7);
    const wKeys = weekKeysFor(refDate);
    const wSet = new Set(wKeys);
    const weekMins = hSessions.filter((s) => wSet.has(s.localDate)).reduce((a, s) => a + s.totalMinutes, 0);
    const allMins = hSessions.reduce((a, s) => a + s.totalMinutes, 0);
    const overcome = bottlenecksFor(habit.id).filter((b) => b.isOvercome);
    const bnMins = bnMinutesForHabit(habit.id);

    // Weekly all-time progression points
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
          <button class="back-btn" id="btn-stats-back">←</button>
          <span class="h" style="font-size:17px;">${esc(habit.name)} Stats</span>
        </div>
        <button class="mini-pill" id="btn-edit-this-chat">Edit</button>
      </header>
      <div class="hairline"></div>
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
          <div class="h" style="font-size:14.5px;margin-bottom:10px;">Overcome · ${overcome.length}</div>
          ${overcome.length === 0
            ? `<div style="font-size:13px;color:var(--ink3);">No overcome bottlenecks yet.</div>`
            : overcome.map((b) => `
                <div style="display:flex;justify-content:space-between;align-items:center;padding:8px 0;border-top:0.75px solid var(--sep);">
                  <span style="font-size:14px;">${esc(b.title)}</span>
                  <span class="tabular" style="font-size:12.5px;color:var(--ink2);">${formatCompact(bnMins[b.id] || 0)}</span>
                </div>
              `).join("")}
        </div>
      </div>
    `;
  }

  function renderSettings() {
    const isIOS = /iPhone|iPad|iPod/i.test(navigator.userAgent);
    const isStandalone = window.matchMedia("(display-mode: standalone)").matches || navigator.standalone;

    return `
      <header class="sub-header">
        <button class="back-btn" id="btn-settings-back">←</button>
      </header>
      <div class="settings-wrap">
        <div class="settings-title-lg">Settings</div>

        <div class="m3-group">
          <div class="m3-group-title">Account &amp; Sync</div>
          <div class="m3-stack">
            <button class="m3-tile" id="btn-auth-action">
              <div class="m3-badge">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="12" cy="8" r="4"/><path d="M4 20c1.5-4 14.5-4 16 0"/></svg>
              </div>
              <div class="m3-tile-text">
                <div class="m3-tile-title">${auth ? "Zen Account" : "Sign in to Zen"}</div>
                <div class="m3-tile-sub">${auth ? esc(auth.user.email) : "Sync across Android, iOS & Web"}</div>
              </div>
              <span class="m3-status-pill ${auth ? "red" : ""}">${auth ? "Sign out" : "Sign in"}</span>
            </button>
            ${auth ? `
              <button class="m3-tile" id="btn-sync-now">
                <div class="m3-badge">↻</div>
                <div class="m3-tile-text">
                  <div class="m3-tile-title">Sync now</div>
                  <div class="m3-tile-sub">${lastSyncIso ? "Synced with your devices" : "Tap to pull/push latest data"}</div>
                </div>
                <span style="color:var(--ink3);">›</span>
              </button>
            ` : ""}
          </div>
          <div class="m3-footer">Sign in with the same email on Android and Web/iOS to keep all chats, bottlenecks, and stats synced.</div>
        </div>

        <div class="m3-group">
          <div class="m3-group-title">Chats</div>
          <div class="m3-stack">
            ${state.habits.map((h) => {
              const c = colorById(h.calendarColorId);
              return `
                <button class="m3-tile" data-edit-habit="${esc(h.id)}">
                  <div class="m3-badge" style="background:${c.hex}24;">
                    <div style="width:20px;height:20px;border-radius:50%;background:${c.hex};"></div>
                  </div>
                  <div class="m3-tile-text">
                    <div class="m3-tile-title">${esc(h.name)}</div>
                    <div class="m3-tile-sub">${h.goal} min/day · ${c.name}</div>
                  </div>
                  <span style="color:var(--ink3);">›</span>
                </button>
              `;
            }).join("")}
            <button class="m3-tile" id="btn-settings-add-chat">
              <div class="m3-badge">+</div>
              <div class="m3-tile-text">
                <div class="m3-tile-title">Add new chat</div>
                <div class="m3-tile-sub">Create a custom focus chat</div>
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
                <div class="m3-badge">↑</div>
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
              <div class="m3-badge">↑</div>
              <div class="m3-tile-text">
                <div class="m3-tile-title">Export all data as JSON</div>
                <div class="m3-tile-sub">Download or copy a complete local backup</div>
              </div>
              <span style="color:var(--ink3);">›</span>
            </button>
            <button class="m3-tile" id="btn-import-json">
              <div class="m3-badge">↓</div>
              <div class="m3-tile-text">
                <div class="m3-tile-title">Import from JSON</div>
                <div class="m3-tile-sub">Restore from Android, iOS, or Web JSON backup</div>
              </div>
              <span style="color:var(--ink3);">›</span>
            </button>
          </div>
          <div class="m3-footer">Compatible with JSON backups exported from Personal Zen, Zen (Generalized), Zen iOS, and Web.</div>
        </div>

        <div class="m3-group">
          <div class="m3-group-title">About</div>
          <div class="m3-stack">
            <div class="m3-tile" style="cursor:default;">
              <div class="m3-badge">i</div>
              <div class="m3-tile-text">
                <div class="m3-tile-title">App version</div>
                <div class="m3-tile-sub">Zen 1.2.4 (Web &amp; Desktop)</div>
              </div>
            </div>
            <button class="m3-tile" id="btn-send-feedback">
              <div class="m3-badge">
                <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4"><path d="M2.5 3.5h11a1 1 0 0 1 1 1v6.5a1 1 0 0 1-1 1H6l-3.5 2.5V4.5a1 1 0 0 1 1-1Z"/></svg>
              </div>
              <div class="m3-tile-text">
                <div class="m3-tile-title">Send feedback</div>
                <div class="m3-tile-sub">Send straight to the Zen team</div>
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

        <!-- Page 1: Consciousness -->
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

        <!-- Page 2: The Beginning -->
        <section class="wrapped-page" style="justify-content:center;gap:32px;">
          <div style="font-size:22px;color:var(--ink2);">Let's start at the very beginning.</div>
          ${snap.earliestAt ? `
            <div class="h tabular" style="font-size:36px;letter-spacing:-1px;">${snap.earliestAt.toLocaleDateString([], { month: "long", day: "numeric" })} · ${snap.earliestAt.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" })}</div>
            <div style="padding-top:20px;border-top:0.75px solid var(--sep);">
              <div style="font-size:16px;color:var(--ink2);margin-bottom:10px;">The first bottleneck of your life started was:</div>
              <div class="h" style="font-size:32px;letter-spacing:-0.8px;">"${esc(snap.firstTitle)}"</div>
              <div style="display:flex;align-items:center;gap:8px;margin-top:10px;font-size:15px;color:var(--ink2);">
                <span style="width:9px;height:9px;border-radius:50%;background:${snap.firstColor};"></span>
                <span>${esc(snap.firstChatName || "")}</span>
              </div>
            </div>
          ` : `<div style="font-size:18px;color:var(--ink3);">Start your first focus block to begin your timeline.</div>`}
        </section>

        <!-- Page 3: The Week -->
        <section class="wrapped-page" style="justify-content:center;gap:18px;">
          <div style="font-size:20px;color:var(--ink2);">You lived a lot this week. We kept a tally.</div>
          <div style="margin-top:26px;">
            <div class="h" style="font-size:18px;color:var(--ink2);margin-bottom:6px;">Stupendous</div>
            <div class="wrapped-hero tabular">${snap.weekHours} <span style="font-size:32px;color:var(--ink2);letter-spacing:-0.8px;">${snap.weekHours === 1 ? "hour" : "hours"}</span></div>
          </div>
          <div style="font-size:17px;color:var(--ink2);margin-top:14px;">You lived your life.</div>
        </section>

        <!-- Page 4: Bottlenecks -->
        <section class="wrapped-page" style="justify-content:center;gap:28px;">
          <div>
            <div class="wrapped-title">You jumped between ${snap.distinctBnCount} ${snap.distinctBnCount === 1 ? "bottleneck" : "bottlenecks"}.</div>
            <div style="font-size:16px;color:var(--ink2);margin-top:6px;">Your calves must be sore.</div>
          </div>
          ${snap.topBns.length ? `
            <div>
              <div style="font-size:15px;color:var(--ink2);margin-bottom:6px;">But one stood out the most.</div>
              <div class="h" style="font-size:32px;letter-spacing:-0.8px;">${esc(snap.topBns[0].title)}</div>
              <div style="display:flex;align-items:center;gap:8px;margin-top:8px;font-size:14.5px;color:var(--ink2);">
                <span style="width:9px;height:9px;border-radius:50%;background:${snap.topBns[0].color};"></span>
                <span class="tabular">${formatCompact(snap.topBns[0].mins)} dedicated</span>
              </div>
            </div>
            <div>
              ${snap.topBns.map((b, i) => `
                <div style="display:flex;align-items:center;gap:12px;padding:12px 0;border-top:0.75px solid var(--sep);">
                  <span class="tabular" style="font-size:13px;color:var(--ink3);width:22px;">0${i + 1}</span>
                  <span style="width:8px;height:8px;border-radius:50%;background:${b.color};"></span>
                  <span style="flex:1;font-size:15px;${i === 0 ? "font-family:'ZenHeading',sans-serif;" : "color:var(--ink2);"}">${esc(b.title)}</span>
                  <span class="h tabular" style="font-size:14.5px;">${formatCompact(b.mins)}</span>
                </div>
              `).join("")}
            </div>
          ` : `<div style="font-size:15px;color:var(--ink3);">Attach focus blocks to bottlenecks to see your top challenges here.</div>`}
        </section>

        <!-- Page 5: Your Rhythm -->
        <section class="wrapped-page" style="justify-content:center;gap:26px;">
          <div style="font-size:18px;color:var(--ink2);">When you come alive.</div>
          <div class="wrapped-hero" style="font-size:60px;">${snap.dominantRhythm.label}</div>
          <div style="font-size:15px;color:var(--ink2);">${snap.dominantRhythm.win}</div>
          <div style="margin-top:16px;display:flex;flex-direction:column;gap:14px;">
            ${snap.rhythmList.map((r) => `
              <div>
                <div style="display:flex;justify-content:space-between;font-size:14px;margin-bottom:6px;">
                  <span class="${r.id === snap.dominantRhythm.id ? "h" : ""}">${r.label}</span>
                  <span class="tabular" style="color:var(--ink2);">${r.pct}%</span>
                </div>
                <div style="height:4px;border-radius:100px;background:var(--elevated);overflow:hidden;">
                  <div style="height:100%;width:${r.pct}%;background:${r.id === snap.dominantRhythm.id ? "var(--ink)" : "var(--ink3)"};"></div>
                </div>
              </div>
            `).join("")}
          </div>
        </section>

        <!-- Page 6: Top Things (Dynamic 1..N chats, integer hours, ▲/▼ only) -->
        <section class="wrapped-page" style="justify-content:center;gap:24px;">
          <div class="wrapped-title">Top things you dedicated your time.</div>
          <div>
            ${snap.rankedChats.map((c, idx) => `
              <div style="display:flex;align-items:center;gap:14px;padding:18px 0;${idx > 0 ? "border-top:0.75px solid var(--sep);" : ""}">
                <span class="tabular" style="font-size:14px;color:var(--ink3);width:24px;">${String(idx + 1).padStart(2, "0")}</span>
                <span style="width:12px;height:12px;border-radius:50%;background:${c.color};"></span>
                <span class="h" style="flex:1;font-size:20px;">${esc(c.name)}</span>
                ${c.rankDelta !== 0 ? `<span style="font-size:12px;color:${c.rankDelta > 0 ? "var(--green)" : "var(--red)"};">${c.rankDelta > 0 ? "▲" : "▼"}</span>` : ""}
                <span class="h tabular" style="font-size:26px;">${c.allTimeHours}h</span>
              </div>
            `).join("")}
          </div>
        </section>

        <!-- Page 7: Weekly Trajectory -->
        <section class="wrapped-page" style="justify-content:center;gap:24px;">
          <div>
            <div class="wrapped-title">Weekly trajectory.</div>
            <div style="font-size:16px;color:var(--ink2);margin-top:8px;">+${snap.weekHours} hours accumulated this week.</div>
          </div>
          ${renderSvgLineChart(snap.dailyPoints, "cumHours", "label", "var(--ink)")}
        </section>

        <!-- Page 8: All-Time Trajectory -->
        <section class="wrapped-page" style="justify-content:center;gap:24px;">
          <div>
            <div class="wrapped-title">All-time trajectory.</div>
            <div style="font-size:16px;color:var(--ink2);margin-top:8px;">${snap.totalAllHours} hours across ${snap.allTimeWeeks.length} ${snap.allTimeWeeks.length === 1 ? "week" : "weeks"}.</div>
          </div>
          ${renderSvgLineChart(snap.allTimeWeeks, "cumHours", "tag", "var(--ink)")}
        </section>

        <!-- Page 9: Shareable Swiss Poster -->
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
              <div>
                <div style="font-size:11.5px;color:${pSub};">Conscious time</div>
                <div class="h tabular" style="font-size:28px;color:${pInk};margin-top:2px;">${snap.totalAllHours}h</div>
              </div>
              <div>
                <div style="font-size:11.5px;color:${pSub};">This week</div>
                <div class="h tabular" style="font-size:28px;color:${pInk};margin-top:2px;">+${snap.weekHours}h</div>
              </div>
              <div>
                <div style="font-size:11.5px;color:${pSub};">Top chat</div>
                <div class="h" style="font-size:17px;color:${pInk};margin-top:4px;">${esc(snap.rankedChats[0]?.name || "—")}</div>
              </div>
              <div>
                <div style="font-size:11.5px;color:${pSub};">Rhythm</div>
                <div class="h" style="font-size:17px;color:${pInk};margin-top:4px;">${snap.dominantRhythm.label}</div>
              </div>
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

  async function exportBackupJson() {
    reconcileTimers();
    if (auth?.token) {
      await syncWithServer(false);
    }
    const now = new Date();
    const sortedSessions = [...(state.sessions || [])].sort(
      (a, b) => (b.startedAt || 0) - (a.startedAt || 0)
    );
    const sortedBlocks = [...(state.sessionBlocks || [])].sort(
      (a, b) => (b.startedAt || 0) - (a.startedAt || 0)
    );
    const dates = sortedSessions
      .map((s) => String(s.localDate || "").trim())
      .filter(Boolean)
      .sort();
    const earliestDataDate = dates.length ? dates[0] : null;
    const latestDataDate = dates.length ? dates[dates.length - 1] : null;
    const stamp = `${localDateKey(now)}_${String(now.getHours()).padStart(2, "0")}${String(now.getMinutes()).padStart(2, "0")}${String(now.getSeconds()).padStart(2, "0")}`;

    const jsonStr = JSON.stringify(
      {
        exportVersion: 1,
        schemaVersion: 3,
        exportedAt: now.toISOString(),
        exportedLocalDate: localDateKey(now),
        earliestDataDate,
        latestDataDate,
        counts: {
          habits: (state.habits || []).length,
          sessions: sortedSessions.length,
          sessionBlocks: sortedBlocks.length,
          bottlenecks: (state.bottlenecks || []).length
        },
        ...state,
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
    if (navigator.clipboard) {
      navigator.clipboard.writeText(jsonStr).catch(() => {});
    }
    showToast(
      latestDataDate
        ? `Backup exported (up to ${latestDataDate} · ${sortedSessions.length} sessions).`
        : "Backup downloaded & copied to clipboard."
    );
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
      : Array.isArray(parsed.session_blocks)
        ? parsed.session_blocks
        : [];
    const bottlenecks = Array.isArray(parsed.bottlenecks) ? [...parsed.bottlenecks] : [];
    const sessionBottlenecks = { ...(parsed.sessionBottlenecks || {}) };
    const sessionBottleneckNotes = { ...(parsed.sessionBottleneckNotes || {}) };
    const lastBottlenecks = { ...(parsed.lastBottlenecks || {}) };

    // Also parse Android Drift ExportImportService `settings` map cleanly!
    const settingsMap = parsed.settings && typeof parsed.settings === "object" && !Array.isArray(parsed.settings)
      ? parsed.settings
      : {};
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

    state = {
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
      bottlenecks: bottlenecks.map((b) => ({
        ...b,
        solutionNotes: String(b.solutionNotes ?? b.solution ?? "")
      })),
      sessionBottlenecks,
      sessionBottleneckNotes,
      lastBottlenecks
    };
    lastActiveHabitId = state.habits[0]?.id || null;
    saveState(true);
  }

  function openImportSheet() {
    const root = document.getElementById("modal-root");
    root.innerHTML = `
      <div class="sheet-backdrop" id="sheet-bg">
        <div class="sheet">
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
    const close = () => { root.innerHTML = ""; };
    document.getElementById("sheet-bg").addEventListener("click", (e) => { if (e.target.id === "sheet-bg") close(); });
    document.getElementById("import-file-input").addEventListener("change", async (e) => {
      const f = e.target.files?.[0];
      if (!f) return;
      document.getElementById("import-json-text").value = await f.text();
    });
    document.getElementById("btn-do-import").addEventListener("click", () => {
      const raw = document.getElementById("import-json-text").value.trim();
      if (!raw) return;
      try {
        importBackupJson(raw);
        close();
        showToast("Backup restored cleanly.");
        render();
      } catch (err) {
        showToast(err?.message || "Invalid JSON backup.");
      }
    });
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
      if (route.name === "settings") {
        rightHtml = renderSettings();
      } else if (route.name === "stats" && route.habitId) {
        rightHtml = renderStats(route.habitId);
      } else if (route.name === "chat" && route.habitId) {
        rightHtml = renderChat(route.habitId);
      } else if (defaultHabitId) {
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
    // Home events
    document.getElementById("btn-theme")?.addEventListener("click", () => {
      theme = theme === "dark" ? "light" : "dark";
      localStorage.setItem(THEME_KEY, theme);
      render();
    });
    document.getElementById("btn-settings")?.addEventListener("click", () => {
      route = { name: "settings" };
      render();
    });
    document.getElementById("btn-wrapped")?.addEventListener("click", () => {
      route = { name: "wrapped" };
      render();
    });
    document.getElementById("btn-add-chat")?.addEventListener("click", () => openChatEditor(null));
    document.querySelectorAll("[data-open-chat]").forEach((el) => {
      el.addEventListener("click", () => {
        chatTab = "tracker";
        pendingScrollToToday = true;
        route = { name: "chat", habitId: el.dataset.openChat };
        render();
      });
    });

    document.querySelectorAll("[data-toggle-sess]").forEach((el) => {
      el.addEventListener("click", () => {
        const id = el.dataset.toggleSess;
        if (expandedSessionIds.has(id)) expandedSessionIds.delete(id);
        else expandedSessionIds.add(id);
        render();
      });
    });

    // Chat events
    document.getElementById("btn-back")?.addEventListener("click", () => {
      route = { name: "home" };
      render();
    });
    document.getElementById("btn-chat-stats")?.addEventListener("click", () => {
      statsWeekOffset = 0;
      route = { name: "stats", habitId: route.habitId };
      render();
    });
    document.querySelectorAll("[data-sw]").forEach((btn) => {
      btn.addEventListener("click", () => {
        chatTab = btn.dataset.sw;
        render();
      });
    });
    document.querySelectorAll("[data-preset]").forEach((btn) => {
      btn.addEventListener("click", () => {
        selectedPresetByHabit[route.habitId] = Number(btn.dataset.preset);
        render();
      });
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
    document.querySelectorAll("[data-toggle-bn]").forEach((el) => {
      el.addEventListener("click", () => {
        const id = el.dataset.toggleBn;
        if (expandedBnIds.has(id)) expandedBnIds.delete(id);
        else expandedBnIds.add(id);
        render();
      });
    });
    document.querySelectorAll("[data-focus-bn]").forEach((btn) => {
      btn.addEventListener("click", () => {
        state.lastBottlenecks[route.habitId] = btn.dataset.focusBn;
        saveState(true);
        chatTab = "tracker";
        render();
      });
    });
    document.querySelectorAll("[data-edit-bn]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const bn = state.bottlenecks.find((b) => b.id === btn.dataset.editBn);
        if (bn) openBottleneckEditor(route.habitId, bn);
      });
    });
    document.querySelectorAll("[data-overcome-bn]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const bn = state.bottlenecks.find((b) => b.id === btn.dataset.overcomeBn);
        if (bn) {
          bn.isOvercome = true;
          bn.overcomeAtMs = Date.now();
          bn.updatedAtMs = Date.now();
          saveState(true);
          showToast("Marked overcome.");
          render();
        }
      });
    });

    // Stats events
    document.getElementById("btn-stats-back")?.addEventListener("click", () => {
      route = { name: "chat", habitId: route.habitId };
      render();
    });
    document.getElementById("btn-edit-this-chat")?.addEventListener("click", () => {
      const h = state.habits.find((x) => x.id === route.habitId);
      if (h) openChatEditor(h);
    });
    document.getElementById("btn-wk-prev")?.addEventListener("click", () => { statsWeekOffset--; render(); });
    document.getElementById("btn-wk-next")?.addEventListener("click", () => { if (statsWeekOffset < 0) { statsWeekOffset++; render(); } });

    // Settings events
    document.getElementById("btn-settings-back")?.addEventListener("click", () => {
      route = { name: "home" };
      render();
    });
    document.getElementById("btn-auth-action")?.addEventListener("click", () => {
      if (auth) {
        auth = null;
        lastSyncIso = null;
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
    document.getElementById("btn-sync-now")?.addEventListener("click", () => syncWithServer(true));
    document.querySelectorAll("[data-edit-habit]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const h = state.habits.find((x) => x.id === btn.dataset.editHabit);
        if (h) openChatEditor(h);
      });
    });
    document.getElementById("btn-settings-add-chat")?.addEventListener("click", () => openChatEditor(null));
    document.getElementById("btn-export-json")?.addEventListener("click", exportBackupJson);
    document.getElementById("btn-import-json")?.addEventListener("click", openImportSheet);
    document.getElementById("btn-send-feedback")?.addEventListener("click", openFeedbackSheet);

    // Wrapped events
    document.getElementById("btn-wrapped-close")?.addEventListener("click", () => {
      route = { name: "home" };
      render();
    });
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
      const text = `ZEN · Weekly Wrap-Up\n${snap.totalAllHours}h conscious time (+${snap.weekHours}h this week)\nTop: ${snap.rankedChats[0]?.name || "Focus"} · Rhythm: ${snap.dominantRhythm.label}`;
      if (navigator.share) {
        try { await navigator.share({ title: "Zen Weekly Wrap-Up", text }); return; } catch {}
      }
      try { await navigator.clipboard.writeText(text); showToast("Copied summary to clipboard."); } catch {}
    });
  }

  // Live 1-second ticker for running countdowns & stopwatches
  setInterval(() => {
    const changed = reconcileTimers();
    if (changed) {
      render();
      return;
    }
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

  // Register Service Worker for iOS/Desktop PWA offline support
  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("/sw.js").catch(() => {});
  }

  // Re-render smoothly when resizing across mobile <-> desktop breakpoint
  let lastWasDesktop = isDesktop();
  window.addEventListener("resize", () => {
    const nowDesktop = isDesktop();
    if (nowDesktop !== lastWasDesktop) {
      lastWasDesktop = nowDesktop;
      render();
    }
  });

  // Keep Web automatically synced with Android/iOS when returning to tab or periodically
  function maybeBackgroundSync() {
    if (!auth?.token || syncing || document.visibilityState === "hidden") return;
    if (Date.now() - lastAutoSyncMs < 10000) return;
    syncWithServer(false);
  }
  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "visible") maybeBackgroundSync();
  });
  window.addEventListener("focus", maybeBackgroundSync);
  setInterval(maybeBackgroundSync, 30000);

  reconcileTimers();
  render();
  if (auth?.token) syncWithServer(false);
})();
