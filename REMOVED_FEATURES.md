# Removed features

Features taken out of the prototype, kept here so they can come back. Each
entry says what it did, why it went, and where the code still lives in git.
To look at old code: `git show <commit>:<path>`.

## Learned reminder time ("You usually take it around 8:20")

Removed December 14, 2026. The user: not necessary for now, and too much to
design. Last commit with it: `507cc7c` on `smartcap-v3-user-testing`.

### What it did

A card on Home, above the dose, when the bottle's times showed the person
usually took the pill at a different time from their reminder:

> **You usually take it around 8:20**
> Your reminder is set for 8:00. Move it to match?
> [Move it] [Keep 8:00]
> A strip from 7:15 to 9:15: one dot per day's dose time, a line at the reminder.

- **Move it** moved the anchor time ("when do you usually wake up / have
  coffee") by the difference, rounded to 5 minutes. The reminder window then
  followed through `RoutineCoordinator`. The anchor was marked `confidence = .learned`.
- **Keep 8:00** hid the card for 14 days.
- Settings → Reminder had a "Learn from my cap" switch (`ReminderSettings.learn`, on by default).

### The rules (ScheduleEngine.learnedTime)

| Rule | Value |
|---|---|
| Days looked at | The last 7 days with a dose taken |
| Days needed before it speaks | 5 (3 if the person said they were unsure of the time) |
| How far off before it speaks | 20 minutes or more from the expected time, using the median dose time |
| Quiet after the time was asked or changed | 3 days |
| Quiet after "Keep" | 14 days |
| Weekdays and weekends | Worked out separately when the person had a different weekend time |
| When it showed | Only outside the dose window, and only after Home's first three days |

### Where the code was

- `SmartCap/Engines/ScheduleEngine.swift`: `LearnedSuggestion`, the `learning…` constants, `learnedTime(…)`.
- `SmartCap/Screens/Home/HomeCards.swift`: `LearningCard` (the card and its dot plot).
- `SmartCap/Model/OnboardingModel+Home.swift`: `HomeCard.learning`, `learnedSuggestion()`, `moveReminder(to:)`, `keepReminder()`, debug Home state `usedLearning`.
- `SmartCap/Engines/RoutineCoordinator.swift`: `moveReminder(to:)`, `keepReminder()`, reason `learnedTimeMoved`.
- `Shared/ScheduleModel.swift`: `ScheduleAnchor.lastSuggestionAt`, `lastKeptAt`; `ReminderSettings.learn`.
- `SmartCap/Screens/Settings/SettingsMore.swift`: the "Learn from my cap" switch.
- Tests: `ScheduleEngineTests` (learning section), `RoutineCoordinatorTests` (move and keep), `DailyUseTests` (the card on Home).

### Before bringing it back

- The copy was broken: "Your reminder is set for before wake up at 8:00".
- It depends on the anchor-time question ("When do you usually…?"), which
  setup skips for now, so the time it offered to change was one the person
  never chose.
- The dot plot was drawn in black, not in the design system.

`ScheduleAnchor.Confidence.learned` is kept so saved data still loads.

## Day detail page

Removed December 14, 2026: the user found it old and out of style. Last
commit with it: `507cc7c` (`DayDetailScreen` in
`SmartCap/Screens/Mood/WeekSoFarScreen.swift`, route `Route.dayDetail`).

One day at a time, swiping between days: the date, "Dose taken 8:00", the mood
face with Edit, read-only Sleep / Energy / Anxiety sliders, the symptom chips
and the note. Tapping a day now opens the check-in pop-up to edit it, and the
Journal's calendar brings the Journal to that day's log instead. The sliders
are not shown anywhere now.

## "Your week so far"

Removed December 14, 2026, at the user's request. Last commit with it:
`507cc7c` (`WeekSoFarScreen` and `StageBar` in
`SmartCap/Screens/Mood/WeekSoFarScreen.swift`, now `MoodLineChart.swift`).

An older week page: a black line chart of the week's moods with ‹ ›, the
Starting / Adjusting / Steady stage bar, "N of 7 check-ins" and doses missed,
a row per day, and the milestones. Nothing opened it any more; the Journal
covers the same week.

## "Your first 6 weeks" (summary for your prescriber)

Removed December 14, 2026, at the user's request. Last commit with it:
`507cc7c` (`PrescriberSummaryScreen` and `SummaryPage` in
`SmartCap/Screens/Mood/EducationViews.swift`, `summaryData()` and
`debugSeedSummary()` in `OnboardingModel+Education.swift`).

One page to share with a prescriber: the medication and start, a 6-week dose
grid (taken, late, missed), a mood line, weekly sleep / energy / third-slider
averages, side effects, optional notes (the reason never included), and Share
as a PDF. It was opened from "Your week so far", the phase sheet and "Feeling
nothing yet?" ("Message my prescriber"). The medication history export in
Settings is the way to share records now.

## Old setup screens setup had skipped

Removed December 14, 2026, at the user's request: setup already skipped them,
but they were still in the app and on the app map ("Built, not in setup").
Last commit with them: `507cc7c`.

- Set a schedule (`MedicationScheduleScreen`, morning or night cards)
- When did you start taking it? (`MedicationStartScreen`)
- How many pills are in the bottle? (`MedicationPillsScreen`)
- Things to watch (`MedicationWatchScreen`)
- What's one reason you're taking this? (`ReasonScreen`)
- What kind of place do you live in? (`SpaceTypeScreen`, dorm / apartment / house)
- Where does your medication fit? (`PlaceDoseScreen`, drag the dose into the routine)
- When do you usually…? (`AnchorTimeScreen`; the same form still opens as a sheet from Settings)
- Who could you reach out to on a hard day? (`TrustedContactScreen`), and the Home card
  "Someone for hard days?" that opened it. The trusted contact is only for missed doses now.

Their data stays (start date, pill count, reason, kind of place defaulting to an
apartment, anchor time), and the model functions behind them still work.

## Low-mood check-in endings

Removed December 14, 2026: the user wants every check-in to end the same way,
and the trusted contact used only for missed doses. Last commit with them:
`507cc7c` (`SupportScreen` in `SmartCap/Screens/Mood/SupportScreen.swift`).

After saving today's check-in, a low tier showed its own ending instead of
"Saved.": "Rough day." (message your trusted contact, or add one; "Feeling
nothing yet?") or "It's been a hard few days." (contact my prescriber, or add
their contact; message your trusted contact). Every check-in now ends on
"Saved." The app still works out and stores the tier (`SupportRules.swift`),
so the endings could come back without new data.

## Also removed on December 14, 2026

- **Home scan, AR placement and the 3D space editor.** Last commit with them: `a65a81f`.
- **The old four-row Settings** (Profile, Alarm, Light, Your space), its 3D cap, and the Help tab. Last commit with them: `507cc7c`.
- **Crisis lines** (988, 741741, 911) in the check-in ending, Day detail and the under-25 line, with support tier 3. Last commit with them: `507cc7c`.

## Settings → Room (removed 2026-12-14)

An empty "Room" row under Device settings. The user said there's no need for it. The `.room` settings page, its row and its app-map node were removed.

## Bottle → Device (removed 2026-12-14)

The "Device: Name, firmware, remove bottle" row on the Your bottle screen opened an empty page. The user chose to remove it rather than build it. The row, its destination and the `.device` settings page were removed.

## Your bottle (bottle controls) screen (removed 2026-12-14)

`ControlScreen`: the bottle's state, round Find / Light / Sound buttons, then Where is it, Quiet for today, Battery and Tablets. The user said it was never used. Its doors went with it: the battery chip on Home (now a plain label), "Bottle controls" in the Location tile's menu, and the app-map node. Light and Sound stay in Settings, Find my bottle stays on the Location tile, and the recount/refill page stays on the Supply tile. "Quiet for today" had no other place and is gone. `RoundControl` was only used there and was removed too.

## Dose card on the lock screen (Live Activity)

Taken out December 15, 2026. The user: it doesn't look like the Live Activity
in the design system. The approved style is the black shake card
(`SupplyPeekCard`, pictures in `design/supply-peek/`): black card, white
figure, purple action, white button.

### What it did

A purple card on the lock screen and in the Dynamic Island while a dose was
due: "Please take your medication", pills left, four dots, "Pause alert" and
"I took it". Home showed "Showing on your lock screen · Turn off". When the
cap rang, it also sent a "Your cap is ringing" alert.

### Where the code is

Still in the app, switched off: `DoseActivityCenter.isRetired` in
`Shared/DoseActivity.swift`. The drawing is in
`SmartCapWidgets/DoseLiveActivity.swift`. Redraw it, then set the switch to
`false`. The normal reminder notifications are unchanged.
