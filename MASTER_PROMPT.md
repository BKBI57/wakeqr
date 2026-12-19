# FINAL MASTER PROMPT — WakeQR 2.0 (Personal Operating System)

> Edit this file freely, then paste it into a new session as the starting brief.
> Sections marked **[RULE]** protect things that already work. Change them only on purpose.

## 1. What the app is

One native iOS app called **WakeQR** (SwiftUI, iOS 18+, iPhone, Arabic UI, right-to-left, always dark).
It has two parts that never mix:

1. **Wake QR**: an alarm that only stops when you scan a printed QR code.
2. **My Day dashboard**: daily routine, planning, fitness, nutrition and progress tracking.

The owner has no Mac. GitHub Actions builds an unsigned IPA, and the owner installs it with
Sideloadly using a free Apple ID (the install expires after 7 days). There is no HealthKit, no
server and no account: all data lives on the phone.

## 2. Repository map

| Path | What it holds |
|---|---|
| `project.yml` | XcodeGen spec: targets `WakeQR` (app) and `WakeQRTests` (unit tests). Version 2.0 (build 4). |
| `WakeQR/AppModel.swift` | Alarm state machine: setup → sleeping → ringing → goodMorning. |
| `WakeQR/AlarmAudioEngine.swift`, `NotificationScheduler.swift`, `AlarmKitBridge.swift` | Alarm sound, notification safety net, leftover AlarmKit cleanup. |
| `WakeQR/Views/` | Alarm screens: SetAlarm, SleepMode, Ringing, QRScanner, GoodMorning, and ContentView (navigation). |
| `WakeQR/Life/LifeModels.swift` | All dashboard data types (Codable). |
| `WakeQR/Life/LifeStore.swift` | Loads and saves `life.json`, plus all dashboard logic. |
| `WakeQR/Life/LifeSeed.swift` | First-launch starter data, and sample data for the CI screenshots. |
| `WakeQR/Life/ImageStore.swift` | Saves picked photos to `LifeImages/`; `Thumb` and `PhotoField` views. |
| `WakeQR/Life/RoutineReminders.swift` | Weekly local notifications for routine blocks (`routine-` IDs). |
| `WakeQR/Life/Views/` | Theme, Dashboard, Planning editors, Fitness, Nutrition, Progress. |
| `WakeQRTests/LifeStoreTests.swift` | Unit tests for the dashboard logic and persistence. |
| `.github/workflows/build.yml` | Simulator build → screenshots of every tab → unit tests → device IPA. |
| `previews/` | Latest screenshots, committed by CI on `claude/**` branches. |
| `Ahd/` | A separate app («عهد»). Not part of WakeQR. |

## 3. Navigation [RULE]

- **Sleep Mode** and **Ringing** take the whole screen. No tab bar, and no way to reach anything else.
- In every other state the app shows **5 tabs**: Wake QR · يومي (My Day) · اللياقة (Fitness) · التغذية (Nutrition) · التقدّم (Progress).
- The Wake QR tab shows SetAlarmView, or GoodMorningView after a scan (including the 5-minute follow-up check).
- The "wake your buddy" feature («صحّي صاحبك») was removed on purpose. Do not add it back.

## 4. Wake QR [RULE — do not change without being asked]

- QR payload: `WAKE_UP_BKBI`. The printed code in `qr/` must keep working.
- The app keeps itself alive overnight with a silent audio loop. At fire time it rings, ramping up to full volume.
- A safety net of 61 notifications fires even if the app is killed.
- After a scan there is a follow-up ring after 5 minutes. Cancelling it is locked for the first 2 minutes and needs a 2-second long press.
- The alarm clears **only its own** notification IDs (`wakeqr-net-*`, `wakeqr-followup-unlock`).

## 5. My Day (يومي)

- **Kept simple on purpose:** only three small cards (weight, today's calories, routine done/total). The details live in the other tabs.
  - Tap the weight card to edit the day's measurements and all targets.
- **Date strip:** yesterday plus the next 6 days. Choosing «بكرا» (tomorrow) is how you plan tomorrow tonight.
- **The + menu:** one-off activity, this day's plan (morning workout / gym override, note), weight and targets, fixed routine, weekly plan.
- **Routine timeline:**
  - Sorted by time. When two items share a time, the order of the routine list decides.
  - Each item shows time, duration, icon or photo, description and a checkbox.
  - Tap to edit. Long press to mark done, skip it today, edit, or remove it from this day only.
  - The gym block appears only on days that have a gym workout.
- **Fixed routine manager:** reorder, delete, choose weekdays (none selected means every day), and turn reminders on or off.
- **Weekly plan (Sunday → Saturday):** morning workout, gym workout, recovery, food plan and priorities for each weekday.
- **Tasks:**
  - Each task belongs to a date and has a priority (عادي / مهم / مهم جدًا).
  - Unfinished tasks from earlier days show at the top of today's list, with a button to move them to today.

## 6. Fitness (اللياقة)

- Shows today's morning workout and today's gym session (tap to log it).
- A horizontal week view; tap any day to edit it.
- **Gym programs** contain exercises. Each exercise has: name, sets, reps, planned weight, rest, notes, and an optional photo.
- **Session logging:**
  - Each exercise is logged as real sets (weight × reps) for the date.
  - The screen shows the previous session, this session, and the difference in top weight and in volume.
  - A chart shows the top weight of every session.
- **Progressive overload [RULE]:** weights never go up automatically. The app only *suggests* an increase when every planned set reached the planned reps last time: +2.5 kg at 40 kg and above, +1 kg below that.

## 7. Nutrition (التغذية)

- **Targets** (all editable): 2600 kcal, 130 g protein, 350 g carbs, 75 g fat, 8 glasses of water.
- **Weekly meal plan (Sunday → Saturday), like the workouts:** every weekday has planned foods (name + grams) for each meal.
  - Values come from the saved food with the same name, so filling a label in once updates every day.
  - On the day, an empty meal shows its plan with «أكلتها» (log it as planned) or «أكلت شي تاني» (log something else).
  - Starter plan: breakfast bread + full-fat milk + dates; snack 1 nuts + fruit; lunch rice or potatoes + chicken (the biggest meal); snack 2 whey + milk; dinner a chicken sandwich (light), with popcorn on Friday.
  - The starter foods have no values (0) until the user fills them in. A notice links to them.
- **Meals:** الفطور (breakfast), سناك ١ (snack 1), الغدا (lunch), سناك ٢ (snack 2), العشا (dinner). An option merges snack 1 into breakfast.
- **Food values:**
  - Each food stores its values per 100 g plus a gram amount, so totals update whenever the grams change.
  - **No invented values [RULE]:** the user types the values in from the label.
  - The only preset values are the two supplements. Whey starts at 0 and must be filled in from its label. Creatine is 0 because it has no calories or macros.
- **Supplements:** one-tap chips for Applied Nutrition Critical Whey (chocolate) and Fit Fusion Creatine. They are added to snack 2.
- **Tools:** saved foods library, meal templates, copy a meal from the most recent earlier day, photos, and progress bars.
- **Preferences:** editable lists of liked and disliked foods. Any food whose name contains a disliked word shows 👎.
  - Disliked: bananas, Greek yogurt, sweet peppers, broccoli, green beans, toast, boiled eggs.
  - Liked: regular bread, rice, chicken, potatoes, popcorn, fruit, nuts, dates, sandwiches, chocolate protein shake, full-fat milk.

## 8. Progress (التقدّم)

- Range picker: 2 weeks, 1 month or 3 months.
- **Summary cards:** latest weight, 7-day average (with its change from the week before), and the change over the last month.
- **Charts:**
  - Weight, with a 7-day average line.
  - Waist (measured weekly).
  - Steps against the target.
  - Calories against the target, with the share of days within ±10% and the average protein.
  - Routine completion over the last 14 days.
  - Gym progress for each exercise.
- **History:** all measurements, which you can edit, delete, or add for a past date.
- Weigh-in rule shown in the app: in the morning, after the bathroom, before breakfast.

## 9. Data and persistence [RULE]

- **Dashboard data:** one JSON file, `Application Support/life.json`, written on every change. Photos go to `Application Support/LifeImages/`.
- **Alarm settings:** stay in UserDefaults, the same as before 2.0.
- **Adding fields:** every new field needs a default in the custom `init(from:)`, so older files still load. There is a test for this.
- **Keeping data:** installing over the old app keeps everything. Deleting the app erases it.
- **Starter data (first launch):**
  - Routine: wake → Fajr → bathroom and weigh-in → morning workout → shower → Quran → Duha → Spanish → breakfast → work → gym → evening wind-down.
  - Three gym programs (push, pull, legs and core) with no weights filled in.
  - A weekly plan.
  - The food preferences above.

## 10. Reminders

- Any routine block with «تذكير» turned on gets a weekly local notification at its time, for each selected weekday.
- At most 24 reminders, because iOS keeps only 64 pending notifications and the alarm needs 61 on the night it is armed.
- Reminders and the alarm use separate notification IDs and never clear each other's.
- **Not yet tested on a real phone.**

## 11. Design system

- Graphite background `#0B0C0F`. Cards `#15171C` with a 6% white hairline, rounded 20 pt. Generous spacing (20 pt side margins, 20–24 pt between sections).
- Muted accents, all defined in `Theme.swift` only: My Day mint `#6FD3C1`, Fitness amber `#E9A66B`, Nutrition sage `#8CCB9B`, Progress periwinkle `#94A3F5`; calories `#F0B987`, protein `#E88C8C`, carbs `#E6C36F`, fat `#B3A3EE`, water `#7FB8E6`, steps `#7FC8D6`, waist `#E39AB5`.
- Charts always run left → right in time, even though the app is right-to-left.
- Icons are SF Symbols, or the user's own photos (meals, foods, exercises, routine blocks).
- Arabic text everywhere except the "Wake QR" name. Numbers use Western digits; input also accepts Arabic digits and ٫ or , as the decimal mark.
- Compact horizontal layouts for stats and the week. No long vertical lists of statistics.

## 12. Build, test and preview

- Every push to `main` or `claude/**` (except the `Ahd/` folder, Markdown files and `previews/`) runs `build.yml`:
  1. Builds for the iPhone simulator.
  2. Launches every tab and takes a screenshot. The first launch seeds sample data with `-seedDemo YES`; later launches read it back from disk, which tests persistence.
  3. Commits the screenshots to `previews/`.
  4. Runs `WakeQRTests`.
  5. Builds the unsigned device IPA (artifact `WakeQR.ipa`). On `claude/**` branches it commits the screenshots and `previews/WakeQR.ipa`.
- Launch arguments, used only by CI: `-startTab N` (0 = Wake QR … 4 = Progress), `-seedDemo YES`, `-uiPreview YES` (skips the notification permission prompt).
- Compile errors show up as annotations on the check run (`tools/annotate_errors.py`).

## 13. Known limits and next ideas

- Steps are entered by hand. HealthKit would need a paid developer account to sign reliably.
- No nutrition database is built in. One could be added later behind manual entry, without inventing values.
- CI only screenshots the top of each tab. Deeper screens (session log, editors) would need UI tests.
- Ideas: a home-screen widget for today's routine, rest timer during gym sessions, export/backup of `life.json` to Files.
