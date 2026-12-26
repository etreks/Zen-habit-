# Zen

A calm, local-first conscious-time tracker built around Swiss minimalism, deliberate focus blocks, per-topic bottlenecks, native Google Calendar mirroring, and cross-device sync across Android, Web, and iOS PWA.

## Features (`v1.1.0`)
- **Conscious Time Header**: Organic `ZEN` wordmark + today's accumulated `HH:MM hr` conscious time across all chats.
- **Customizable Focus Chats**: Create, edit, recolor (11 Google Calendar colors), add bios, set daily goals, and choose Short (`10–40m`) or Deep (`25–90m`) timer blocks + Stopwatch.
- **Bottlenecks**: Per-chat collapsible toggles with Solution & Approach notes, photos, cumulative dedicated hours, default pinning across sessions/widgets, and an Overcome archive in Stats.
- **Flow-Protecting Timers**: Timestamp-anchored countdowns, haptic completion cues, minimalistic notifications with 1-tap `+10m / +20m / +30m` Keep Going, and native Android Home Screen widgets.
- **1-Tap Google Calendar Sync (Android)**: Native Android `CalendarContract` integration that writes and extends color-matched blocks directly in the user's Google Calendar.
- **Cross-Device Account & Sync**: Zero-OAuth login synced live with the Zen Web & iOS PWA (`https://zen-focus-app.netlify.app`).
- **Generalized Weekly Wrap-Up**: 8 scrollable Swiss editorial stories + Shareable Zen Poster supporting any number of custom chats (`1..N`), automatically updating at the end of every week.
- **In-App Auto-Updater (Android)**: Checks GitHub Releases (`etreks/Zen-habit`) and installs updates in 1 tap without data loss.
- **Direct In-App Feedback**: Sends feedback straight from Settings → About to the Zen team.

## Project Structure
- `lib/` & `android/` — Flutter + Kotlin Android app (`com.zen.generalized`)
- `zen_web/` — Unified Netlify Functions API (`/api/*`) + Synced Web App & Installable iOS PWA
