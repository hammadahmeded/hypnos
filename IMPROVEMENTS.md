# Wakey Wakey by H&J — Improvement Plan

Planned feature and UX improvements for future implementation.

---

## 1. Classes & Daily Flow

- **Next Class Countdown on Home Screen**
  - Display a compact summary pill on the Home tab whenever a class is upcoming today (e.g., `Algorithms in Room 302 - in 42m`), without requiring a tab switch.
- **Class Overlap & Conflict Detection**
  - Detect and warn when two classes overlap on the same day or when a class falls inside the active Bedtime window.
- **One-Tap "Mute Today's Classes"**
  - Add a single-day mute toggle on the Classes tab for holidays or cancelled days, keeping the recurring weekly timetable unchanged.

---

## 2. Bedtime & Alarm Reliability

- **Auto-Link First Class to Wake-Up**
  - Optional setting to automatically set the wake-up alarm 45-60 minutes before the first scheduled class of that day.
- **Alarm Stream Anti-Cheat**
  - Lock or restore the `USAGE_ALARM` stream volume to target level if lowered while the puzzle is active, ensuring the alarm cannot be silenced before solving.
- **Sarcastic Wake-Up Roast**
  - Display a short, dry sarcastic line on the puzzle screen and/or briefly upon solving the puzzle.

---

## 3. DND & Contact Exceptions

- **Contact Groups / Quick Presets**
  - Allow grouping whitelisted contacts (e.g., `Family`, `Emergency`) with one-tap group toggling.
- **Whitelisted App Notifications**
  - Optional per-app exception list during Bedtime DND (or keep strict calls-only mode).

---

## 4. History & Data Portability

- **Weekly Sleep Summary Card**
  - Add a minimal 7-day bar chart in Sleep History visualizing `Completed`, `Delayed`, and `Skipped` nights in lime yellow and muted tones.
- **Export & Backup Schedule**
  - Export and import bedtime settings, contact whitelist, and class timetable as a portable JSON file.

---

## 5. UI & Visual Improvements

- **Secondary Blue Accent in Color Scheme**
  - Pair the greyish-black (`#1A1B1F` / `#0D0E11`) and lime yellow (`#D4F440`) palette with a crisp cool blue (`#5B9EFF`, dim `#172233`) for secondary indicators, night/DND cues, and class room badges.
- **Interactive Circular Sleep Dial**
  - Pair or toggle the 24-hour bar with a sleek radial clock arc on the Home screen showing Bedtime to Wake-Up in lime yellow with perimeter tick marks.
- **Micro-Haptic Feedback**
  - Add subtle `HapticFeedback` on day pills, time cards, bottom nav tabs, and puzzle keypad presses.
- **Animated Tab Transitions & Sliding Pill Indicator**
  - Animate a sliding lime-yellow pill indicator across the bottom navigation bar and smoothly cross-fade/slide tab contents.
- **Today's Timeline View on Classes Tab**
  - Add a "Today" filter chip on the Classes tab with a vertical timeline connecting today's classes in order and highlighting the next upcoming class.
- **Puzzle Screen Visual Polish**
  - Add a segmented lime-yellow progress bar (`1/3`, `2/3`, `3/3`), a subtle shake animation on wrong answers, and a brief confirmation state before closing the alarm.
- **Custom Styled Time Picker Sheet**
  - Replace the default Material time picker with a matte-black, lime-yellow, and blue wheel picker bottom sheet (`ListWheelScrollView`).
- **Status Bar & Card Hierarchy**
  - Add subtle `LIVE` / `ARMED` corner micro-tags on active cards and consistent `tabular-nums` alignment across all countdowns and class times.
