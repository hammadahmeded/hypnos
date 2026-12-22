# Hypnos

**Hypnos** is an offline-first Android student sleep guardian, anti-snooze puzzle alarm, and smart university timetable assistant built with **Flutter** and **native Android (Kotlin)**.

Designed for university students who want to protect their sleep, never miss a morning lecture, and manage their weekly class schedule effortlessly — with **100% offline operation** (no cloud accounts, no internet required).

---

## Download Release APK

- **1. Recommended (`arm64-v8a`, ~37 MB — fastest for modern Android phones):** [Download Hypnos-v1.0.0.3-arm64.apk](https://github.com/hammadahmeded/hypnos/releases/latest/download/Hypnos-v1.0.0.3-arm64.apk)
- **2. Universal Fallback (~97 MB — download this if the 1st APK doesn't install on your device):** [Download Hypnos-v1.0.0.3-universal.apk](https://github.com/hammadahmeded/hypnos/releases/latest/download/Hypnos-v1.0.0.3-universal.apk)
- **All Releases & Changelogs:** [GitHub Releases](https://github.com/hammadahmeded/hypnos/releases)
- **Package ID:** `com.hj.hypnos`
- Install directly on Android (enable *"Install unknown apps"* if prompted).

---

## Key Features

### Bedtime & Do Not Disturb (DND)
- **Automated Bedtime DND Schedule:** Automatically enables Android Do Not Disturb at bedtime and restores your ringer at wake-up, with separate **Weekday** and **Weekend** schedules.
- **Pre-Bedtime Reminder:** Notifies 15 minutes before bedtime with quick actions: **Delay 10 mins**, **Start Now**, or **Skip Tonight**.
- **Emergency Contact Whitelist:** Allow calls from whitelisted contacts (grouped by Family / Emergency), optional **Emergency Repeat Callers** (2 calls within 3 minutes), and **Priority Conversations**.
- **Wind-Down Media Automation (Optional):** Automatically pauses playing media and mutes media volume when Bedtime DND starts, then restores volume at wake-up.
- **Passive Night Phone-Pickup Tracker:** Passively logs phone unlocks and awake time during active Bedtime DND (zero extra permissions, zero persistent notification) and displays Clean Night / pickup stats in Sleep History.

### Anti-Snooze Wake-Up Alarm & Morning Briefing
- **Math Puzzle Dismissal:** Wake-up alarm requires solving 3 Math problems (**Easy / Medium / Hard**) to silence — no snooze button.
- **Post-Puzzle Morning Briefing & Launchpad:** Immediately after solving the alarm, displays a 3D-tiltable briefing card with your first exam or class today, total classes, deadlines due today, last night's Clean Night / pickup stats, and 1-tap **Morning Launchpad** shortcuts (**WhatsApp**, **Music**, or auto-launch preference).
- **Hostel / Roommate-Safe Alarm Mode (Optional):** Starts with silent escalating vibration pulses for `30s / 45s / 60s` (extending while you're solving the puzzle) and only ramps in audio if unsolved — so you don't wake roommates.
- **Alarm Anti-Cheat & Reliability:** Locks/restores alarm volume stream while ringing, supports **Gradual Volume Ramp**, custom alarm tones, vibration control, and lock-screen full-screen intent.
- **5-Minute Wake-Up Check (Optional):** Prompts *"Still Awake?"* 5 minutes after dismissing the alarm; restarts the alarm if unconfirmed within 60 seconds.
- **Auto-Link Wake-Up to First Class:** Automatically adjusts your morning wake-up alarm to a configurable lead time before your first scheduled class of the day.
- **Test & Preview in Settings:** Preview the math puzzle or trigger a full test alarm directly from Settings.

### Smart Timetable, Exam Hub & Offline OCR
- **100% Offline Timetable OCR:** Scan your university timetable image (from Gallery or Camera) using on-device **Google ML Kit Text Recognition** + grid geometry detection to automatically extract classes, days, start/end timings, and room numbers (`F-02`, `G-02`, `501`, `Lab-10 (G-05)`, etc.).
- **Exam Admit Card OCR & Smart Auto-Routing:** Scan your university exam admit card offline (extracting **Title, Date, Time, Room, and Seat No**). If you accidentally upload an admit card inside regular Classes, Hypnos automatically detects it, adds it to your **Finals / Exams** profile, and prompts you.
- **Optional Exam Bedtime & Night-Before Auto-Switch:** Automatically switches from regular Classes to your **Exams** profile 1 hour before bedtime on the night before your first exam and notifies you — using your normal bedtime by default, or an optional custom Exam Bedtime in Settings.
- **Auto-Delete Expired Exams & Semester End:** Automatically clears the exam schedule once your last exam finishes, and includes a verified **Semester End** action in Classes to wipe the ended term's timetable cleanly.
- **Deadlines Tracker:** Track assignments, labs, and project submissions alongside your exams in the **Exams & Deadlines Hub**.
- **Review & Duplicate Prevention:** Preview, edit, or uncheck scanned classes before importing, with automatic duplicate detection against your existing schedule.
- **Manual Add / Edit / Delete:** Full manual control to add, edit, toggle, or remove any class (with start & end times and exact interval overlap detection).
- **Weekly Grid & Day Filters:** Switch between **List View** (with `All`, `Today`, `Mon`–`Sun` filters) and a color-coded **Weekly Grid View**.
- **Temporary "Today Only" Overrides:** Long-press or tap `⋮` on any class to **Cancel for Today Only** or **Move Time / Room for Today Only** without altering your permanent weekly timetable.
- **One-Time Makeup Classes:** Schedule a makeup class for today or any future date via the **+ Makeup** option.
- **Auto-DND During Classes & Custom Lead Time:** Optionally silence your phone from class start to end time, and customize class reminder lead time (`5m`, `10m`, `15m`, `20m`, `30m`).
- **Exam Week Pause & Mute Today:** Pause all class notifications during exam weeks or mute today's classes in one tap.
- **Offline QR Timetable Sharing:** Generate a compressed offline QR code of your timetable so classmates can scan and import the entire schedule in seconds.

### Productivity, Profiles, Onboarding & Home Widgets
- **First-Run Guided Onboarding:** 4-step setup wizard covering Android permissions, bedtime/wake-up schedule, puzzle difficulty, and home widget tips.
- **Multi-Profile Schedule Switcher:** Switch between saved profiles (**Regular Semester**, **Ramadan Timings**, **Summer Term**, **Finals / Exams**, or custom profiles) in one tap.
- **Smart Power-Nap Mode (Timetable-Aware):** One-tap `20m NASA`, `45m Recharge`, or `90m Cycle` nap with temporary DND — automatically caps nap length so you wake up at least 15 minutes before your next class.
- **Clickable Free-Gap Planner:** Automatically highlights free gaps between classes on Today / single-day timelines, showing which saved friends are free with 1-tap **Safe Power Nap** and **Deep Study DND** actions.
- **3 Interactive Android Home Screen Widgets:**
  - **4×1 Smart Schedule Widget:** Time-aware classes, bedtime, daily after-uni/weekend quotes, and a 1-tap **DND** toggle.
  - **2×2 Compact Widget:** Next upcoming exam/class, bedtime, quotes, plus 1-tap **DND** and **20m Nap** controls.
  - **4×2 Today Timeline Widget:** Interactive **`‹` / `›` Day Switcher** (peek at Tomorrow or any upcoming day without opening the app) plus **DND** and **20m Power Nap** controls.
- **Sleep History & Consistency:** Tracks streak, 7-day consistency score (`/100`), estimated sleep debt, night pickups, and 7-day visual chart.
- **Automatic "Updated Timetable" Visual Diff:** Scanning a revised v2/v3 timetable over an existing schedule automatically highlights **Moved**, **Added**, and **Removed** classes so you can apply only what changed in one tap.
- **Android "Share to Hypnos" (1-Tap PDF & Image Import):** Share any Admit Card or Timetable PDF/screenshot directly from WhatsApp, Chrome, or Files to Hypnos for instant offline rendering & OCR import.
- **"Free Together" Friend Timetable Matcher (Offline QR + OCR):** Share your QR or scan a friend's Hypnos QR / timetable image via OCR to find shared free gaps across Mon–Fri without touching your own classes.
- **Appearance & Custom Accent Themes:** Matte **Obsidian** and **Pure AMOLED Black** themes paired with 5 switchable **Accent Palettes** (*Electric Lime*, *Cyber Cyan*, *Violet Pulse*, *Crimson Night*, *Emerald Mint*) and interactive 3D tilt cards.
- **Manual Check for Updates:** Opt-in GitHub Releases update checker in Settings (only connects when tapped).
- **Calendar (`.ics`) & JSON Backup:** Export your classes, exams, and deadlines as standard `.ics` (for Google Calendar / Outlook) or full portable JSON backup.

---

## Tech Stack
- **Frontend:** Flutter (Dart)
- **Native Android Layer:** Kotlin (`AlarmManager`, `NotificationManager` DND Policy, `ForegroundService`, `BroadcastReceiver`, `AppWidgetProvider`, `TileService`)
- **Offline Vision / QR:** `google_mlkit_text_recognition`, `google_mlkit_barcode_scanning`, `qr_flutter`, `image_picker`
- **Local Storage:** `shared_preferences` + native Android `SharedPreferences`

---

## Building From Source

```bash
flutter pub get
flutter build apk --release
```

The release APK is generated at `build/app/outputs/flutter-apk/app-release.apk`.
