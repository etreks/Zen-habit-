# Zen

A calm, local-first conscious-time tracker built around Swiss minimalism, deliberate focus blocks, per-topic bottlenecks, shared one-time invitation chats, native Google Calendar mirroring, and cross-device sync across Android and Web.

## Download Zen

- **Android APK (Latest — Share with Friends):** [Download Zen.apk](https://github.com/etreks/Zen-habit-/releases/latest/download/Zen.apk)
- **Android APK (Personal Edition):** [Download Zen-Personal.apk](https://github.com/etreks/Zen-habit-/releases/latest/download/Zen-Personal.apk)
- **All GitHub Releases:** https://github.com/etreks/Zen-habit-/releases/latest
- **Web App (Desktop / iOS / Browser):** https://zen-focus-app.netlify.app *(opens the installed Android app automatically when installed)*

## Highlights (`v5.0.1`)
- **One-Time Invitation Shared Chats**: Share selected bottlenecks via one-time links (`https://zen-focus-app.netlify.app/?invite=...`) while keeping each person's focus tracker and dedicated time strictly private.
- **Verified Android App Links**: Opening Zen web or invite links on Android launches the installed Zen app directly instead of the browser.
- **Frosted Minimalist Focus Chats**: 24 curated colors, daily goals, pinned priority chat, and flow-protecting countdown + stopwatch blocks.
- **Structured Bottlenecks**: Collapsible notes, interactive checklists, multiple deadlines, cloud-synced photos, Overcome log, and Settings → Archive.
- **Unified Mobile ↔ Web Sync**: Sign in with the same email on Android and Web with queued piece-level merge sync.
- **Automatic Update Notifications (Android)**: Background + launch release checks notify you whenever a new update ships on GitHub Releases for 1-tap in-app installation.
- **Weekly Wrap-Up**: Per-week Zen Score progression, `#1` bottleneck, daily rhythm, and Obsession deep-dive.

## Project Structure
- `lib/` & `android/` — Flutter + Kotlin Android app (`com.zen.generalized` & `com.satyampanwar.habitchats`)
- `zen_web/` — Unified Netlify Functions API (`/api/*`), Verified App Links (`/.well-known/assetlinks.json`), and Synced Web PWA
