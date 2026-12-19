# Hypnos

**Hypnos** is an offline-first Android student sleep guardian, anti-snooze puzzle alarm, and smart university timetable assistant built with **Flutter** and **native Android (Kotlin)**.

Designed for university students who want to protect their sleep, never miss a morning lecture, and manage their weekly class schedule effortlessly — with **100% offline operation** (no cloud accounts, no internet required).

---

## Download Release APK

- **Latest Android APK:** [releases/Hypnos-release.apk](releases/Hypnos-release.apk)
- Install directly on Android (enable *"Install unknown apps"* if prompted).

---

## Key Features

### Bedtime & Do Not Disturb (DND)
- **Automated Bedtime DND Schedule:** Automatically enables Android Do Not Disturb at bedtime and restores your ringer at wake-up, with separate **Weekday** and **Weekend** schedules.
- **Pre-Bedtime Reminder:** Notifies 15 minutes before bedtime with quick actions: **Delay 10 mins**, **Start Now**, or **Skip Tonight**.
- **Emergency Contact Whitelist:** Allow calls from whitelisted contacts (grouped by Family / Emergency), optional **Emergency Repeat Callers** (2 calls within 3 minutes), and **Priority Conversations**.
- **Wind-Down Media Automation (Optional):** Automatically pauses playing media and mutes media volume when Bedtime DND starts, then restores volume at wake-up.
- **Passive Night Phone-Pickup Tracker:** Passively logs phone unlocks and awake time during active Bedtime DND (zero extra permissions, zero persistent notification) and displays Clean Night / pickup stats in Sleep History.

### Anti-Snooze Wake-Up Alarm
- **Math Puzzle Dismissal:** Wake-up alarm requires solving 3 Math problems (**Easy / Medium / Hard**) to silence — no snooze button.
- **Alarm Anti-Cheat & Reliability:** Locks/restores alarm volume stream while ringing, supports **Gradual Volume Ramp**, custom alarm tones, vibration control, and lock-screen full-screen intent.
- **5-Minute Wake-Up Check (Optional):** Prompts *"Still Awake?"* 5 minutes after dismissing the alarm; restarts the alarm if unconfirmed within 60 seconds.
- **Auto-Link Wake-Up to First Class:** Automatically adjusts your morning wake-up alarm to a configurable lead time before your first scheduled class of the day.
- **Test & Preview in Settings:** Preview the math puzzle or trigger a full test alarm directly from Settings.

### Smart Timetable & Offline OCR Scanner
- **100% Offline Timetable OCR:** Scan your university timetable image (from Gallery or Camera) using on-device **Google ML Kit Text Recognition** + grid geometry detection to automatically extract classes, days, start/end timings, and room numbers (`F-02`, `G-02`, `501`, `Lab-10 (G-05)`, etc.).
- **Review & Duplicate Prevention:** Preview, edit, or uncheck scanned classes before importing, with automatic duplicate detection against your existing schedule.
- **Manual Add / Edit / Delete:** Full manual control to add, edit, toggle, or remove any class (with start & end times and exact interval overlap detection).
- **Weekly Grid & Day Filters:** Switch between **List View** (with `All`, `Today`, `Mon`–`Sun` filters) and a color-coded **Weekly Grid View**.
- **Temporary "Today Only" Overrides:** Long-press or tap `⋮` on any class to **Cancel for Today Only** or **Move Time / Room for Today Only** without altering your permanent weekly timetable.
- **One-Time Makeup Classes:** Schedule a makeup class for today or any future date via the **+ Makeup** option.
- **Auto-DND During Classes & Custom Lead Time:** Optionally silence your phone from class start to end time, and customize class reminder lead time (`5m`, `10m`, `15m`, `20m`, `30m`).
- **Exam Week Pause & Mute Today:** Pause all class notifications during exam weeks or mute today's classes in one tap.
- **Offline QR Timetable Sharing:** Generate a compressed offline QR code of your timetable so classmates can scan and import the entire schedule in seconds.

### Productivity, Profiles & Home Widget
- **Multi-Profile Schedule Switcher:** Switch between saved profiles (**Regular Semester**, **Ramadan Timings**, **Summer Term**, **Finals / Exams**, or custom profiles) in one tap.
- **Smart Power-Nap Mode (Timetable-Aware):** One-tap `20m NASA`, `45m Recharge`, or `90m Cycle` nap with temporary DND — automatically caps nap length so you wake up at least 15 minutes before your next class.
- **Time-Aware Android Home Screen Widget:**
  - **Mon–Fri (08:00–16:30):** Shows ongoing or upcoming university classes with room numbers.
  - **Mon–Fri (16:30–17:00):** Daily shuffled sarcastic "go home & relax" quote.
  - **Mon–Fri (17:00–08:00):** Shows active Bedtime & Wake-Up schedule.
  - **Weekends (Sat–Sun):** Daily shuffled weekend quote.
- **Sleep History & Consistency:** Tracks streak, 7-day consistency score (`/100`), estimated sleep debt, night pickups, and 7-day visual chart.
- **Appearance:** Matte **Obsidian Lime** and **Pure AMOLED Black** themes.
- **JSON Backup & Restore:** Export and import your schedule, classes, and contact whitelist as portable JSON.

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
