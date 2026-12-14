# Testing Home, the dose module, the Live Activity and Settings

Everything here is driven from the debug menu. Open it with a three-finger
double-tap anywhere, or the "Controls" button in the bottom-right corner. In the
Simulator, shake the device (Device ▸ Shake).

To get to Home without going through setup: debug menu ▸ "Jump to a screen" ▸
"M · Home". The dose state is saved, so it is still there after a relaunch.

## Home

| To see | Do this |
| --- | --- |
| Week strip with taken, late and missed days | "Seed 3 weeks of history", then swipe the strip right for earlier weeks |
| Today's circle filling | Tap "I took it" on the dose module |
| A past day's summary | Tap a past day. "Back to today", or today's circle, returns |
| Medication details | Tap the "Your medication" row or "Edit" |
| History list | "See all" above the week strip |
| No cap paired | Settings ▸ "Remove cap". Home shows the far layout with only "I took it", and a card to pair |

## Dose module

| To see | Do this |
| --- | --- |
| Far layout | Proximity ▸ "Same home" |
| "Your medication is at home" | Proximity ▸ "Out of range" |
| Close layout | Proximity ▸ "Near" |
| The far-to-close transition, hands-free | "Walk to the bottle". The menu closes, and the module switches 2 seconds later |
| The transition slowed down | Turn on "Slow animations ×4" first |
| Each phase in order | "Next phase": About to take → Ringing → Cap open → Pill out → Taken |
| A specific phase | Tap it under "Dose phase" |
| Pill count ticking 25 → 24 | Step to "Pill out" while near |
| Check mark, then the compact taken card | Step to "Taken" while near. The card folds away about a second after the check draws |
| Undo | "Undo" on the taken card goes back to "Pill out" |
| Pause countdown | Set "Ringing", then tap "Pause" on the module. The third button shows the time left. Settings ▸ Pause length changes it |
| "Paused twice" | Pause, tap the countdown button to ring again, pause again, then ring again |
| Away | Triggers ▸ "Away" |
| Missed | Triggers ▸ "Missed". Today's circle changes too |
| Warning line | Turn on one of "Two pills out", "Cap left open", "No pill taken", "Cap not responding", "Battery low". With several on, only the first of that order shows |
| Start again | "Reset today" |

## Live Activity

Live Activities need a real iPhone or a recent Simulator, and "Live Activities"
allowed for the app in iOS Settings.

| To see | Do this |
| --- | --- |
| The lock screen | "Start in 10 seconds", lock the phone, and wait. Or "Start now", then lock |
| It starting by itself | Set "Upcoming", then "About to take" |
| Each phase | Change the phase in the debug menu with the phone unlocked, then lock it. On an iPhone 13 mini, "Ringing" arrives as a banner |
| Buttons | "Pause alert", "I took it" and "Ring now" change the dose without opening the app. Open the app to see Home agree |
| "How are you feeling?" | Shown once taken. It opens the mood check-in |
| The medication's name | Settings ▸ "Medication name on lock screen". Off shows "Morning dose" |
| It ending | "Taken" ends it 15 minutes later. "Missed" ends it at once and sends a notification. "End" in the debug menu, or "Turn off" under the dose module, ends it now |
| Dynamic Island | Run on an iPhone with one (for example the iPhone 16 Pro Simulator), or open `SmartCapWidgets/DoseLiveActivity.swift` in Xcode and use the four previews at the bottom, which show every phase |

## Settings

Open with the gear on Home, the "Cap" button on the dose module, or the "Your cap" row.

| To see | Do this |
| --- | --- |
| Turning the cap | Drag left or right on the 3D cap. It springs back a second after you let go |
| Camera flying to the speaker | Tap "Sound". Back returns the camera |
| Waves following the volume | Drag the Volume knob. Each stop plays the tone at that volume |
| Tone rhythms | Tap Chime, Soft bell, Rising, Pulse and Click |
| Camera flying to the light ring | Tap "Light" |
| Ring brightness and patterns | Drag Brightness; tap Pulse, Breathe, Steady and Off |
| Camera at the base | Tap "Cap name", "Firmware" or "Serial number" |
| Disconnected | Debug menu ▸ Triggers ▸ "Disconnect cap". Settings shows "Not connected", a "Reconnect" row, and Light and Sound as "Unavailable" |
| Confirmations | "New bottle", "Redo the scan", "Remove cap" and "Delete my data" each ask first |

## Accessibility

- **Reduce Motion** (iOS Settings ▸ Accessibility ▸ Motion): every move and
  scale on Home and Settings becomes a short crossfade, the cap stops pulsing,
  wiggling and swaying, and the light ring holds steady.
- **VoiceOver:** the week strip reads each day and how it went; the progress
  line reads its step; the sliders are adjustable with swipe up and down.

## From the command line

Unit tests only:

```sh
xcodebuild -project SmartCap.xcodeproj -scheme SmartCap \
  -destination "platform=iOS Simulator,id=$SIMULATOR_ID" \
  -only-testing:SmartCapTests test
```

Launch straight into a state (DEBUG builds):

```sh
xcrun simctl launch "$SIMULATOR_ID" design.prototype.smartcap \
  -jumpTo home -dosePhase ringing -doseProximity near
```

Other launch arguments: `-doseWalk YES`, `-slowAnimations YES`,
`-seedHistory YES`, `-doseWarning YES`, `-capDisconnected YES`,
`-startActivity YES`.

## Master brief, milestone 1: foundation

- **Every screen has a route.** Open the controls (three-finger double-tap, shake in the Simulator, or the "Controls" button) and choose **Jump to a screen**. Screens under "Built" are real. The rest are placeholders that name the screen, where the brief specifies it, the milestone that builds it, and the states it will have. Search by title, brief code ("M5", "H3e", "7b") or state ("F2").
- **From the command line:** `xcrun simctl launch <udid> design.prototype.smartcap -jumpTo anchorTime` opens a placeholder by its route name.
- **Between participants:** Controls → **Reset everything**. It returns to first launch and moves to the next participant ID (P01 → P02). The event log is kept.
- **Event log:** Controls → Event log → **Export the event log**. It is one JSON object per line (`event-log.jsonl`), each with the time, the participant ID, the event name and its details. Every screen records a view and the time spent on it.
- **Touch heatmap:** Controls → Heatmap → **Export the heatmap** writes one web page (open it in any browser on a Mac; AirDrop or Save to Files gets it there). In DEBUG builds every touch is logged as a `touch` event: screen, position, tap/hold/swipe, and whether anything on screen changed 0.65 s later (`response`). Each screen is photographed the first time it's touched in a launch. Screens are named by route (`medicationPills`), Home tab (`home.journal`), known sheet (`home.refill.pickedUp`, `scan.arDose.kitchen`); a sheet the model doesn't track adds `.sheet`, and a page that looks nothing like its saved picture (a step inside one route) adds `~2`, `~3`. The page shows a heatmap or each touch over the picture, filters by participant, lists taps where nothing changed and bursts of repeated taps, and **Copy summary for AI** puts a written summary on the clipboard to paste into Claude with **Save this image** pictures. Drop several exports on the page to combine phones. Turn recording off with **Record touches**; **Clear the event log** also deletes the pictures. Code: `Debug/TapRecorder.swift`, `Debug/HeatmapExport.swift`, viewer `Debug/HeatmapViewer.html`.
- **Run a study:** Controls → User testing → **Run a study**. Pick the participant, the tasks (mood check-in, order a refill, add a medication, find the bottle and log the dose) and whether touches are recorded, then hand the phone over. Each task sets the app up behind a full-screen card that reads the task to the participant; **Start** drops them into the app. A thin purple tab on the right edge stays above everything: a tap shows the task again, a **long-press** opens the moderator's panel (goal, time, touches, taps that did nothing) where you mark **Completed**, **Completed with help** or **Not completed**, restart the task, or end the study. The Controls tab is hidden while a study runs. The last screen lists each result and exports the heatmap. Touches carry their task, so the heatmap page filters by task and shows a task table (success, median time, each person's result). Events: `study_started`, `task_started`, `task_reread`, `task_restarted`, `task_result`, `study_ended`. Code: `Debug/StudyRunner.swift` (tasks and their setup), `Debug/StudyOverlay.swift` (the window and screens).
- **Test mode** is on by default and must stay on. Turning it off asks for confirmation. Nothing uses it yet; the support screens (milestone 14) will.
- **Style samples** (bottom of the controls) now also show the chips, grouped rows and dashed card the new screens use.

## Master brief, milestone 2: data and engines

No screens change in this milestone. To see it, run the unit tests (⌘U in Xcode, or the command in the README) and look at these suites:

- **ScheduleEngine**: the window, the ladder, quiet hours, weekends, early and late, learning, time zones. Tests 1–12 are the brief's list in Part 5.12.
- **SpotEngine**: the suggested spot. Tests 1–10 are the brief's list in Part 7, section 4.
- **Support tiers**: one test per tier and the edge cases. Every threshold is in `SupportRules`.
- **RoutineCoordinator**: the worked examples in Part 8.7 and the propagation rules in Part 8.5.

The numbers to tune are at the top of `SmartCap/Engines/ScheduleEngine.swift` and in `SupportRules`.

## Master brief, milestone 3: onboarding part 1

The new onboarding now runs from Welcome: Add a medication (M1–M9) → Your reason → Your space → Your routine. After the routine it passes through two placeholders (Place your dose, the anchor-time question), then the earlier pairing, scan and Home.

- **Search:** type "zol" or "lexa" to match by brand; type "buprop" for the not-an-SSRI row.
- **Label scan:** the camera button on Add a medication. On the phone it reads a real label. In the Simulator, or with Controls → **Fake label scan** on, it returns "Sertraline 50 mg · 30 tablets" after 2 seconds. "Use this" skips to the first step the label couldn't answer.
- **Fluoxetine** has two forms, so its type isn't preselected; the others are.
- **Review:** each "Edit" opens its step and "Next" returns to the review.
- **Your space:** Dorm changes the 3D illustration and the rooms offered in the routine form.
- **Routine:** add with the dashed card or the plus; tap a row to edit; long-press to reorder; swipe left to delete, then "Undo". Confirm needs 3.
- **Profiles:** Controls → Medication and onboarding → **Prefill a profile** (apartment morning, dorm night) and **Set the start date**.
- **Jump:** `-jumpTo medicationSchedule` (any route name) opens a step directly.

### Image slots
Illustrations are not drawn in code. Each slot shows a dashed placeholder until an image set with its name is added to `SmartCap/Assets.xcassets`:

| Name | Where | Size |
|---|---|---|
| `art.medication.search` | Add a medication | 56 pt |
| `art.medication.type` | Choose the medication type | 56 pt |
| `art.medication.strength` | Choose the strength | 56 pt |
| `art.medication.schedule` | Set a schedule | 56 pt |
| `art.medication.start` | When did you start taking it? | 56 pt |
| `art.medication.bottle` | How many pills are in the bottle? | 56 pt |
| `art.medication.tablet`, `art.medication.capsule` | Review details | 80 pt |
| `art.medication.watch` | Things to watch | 56 pt |
| `art.reason` | Your reason | 56 pt |

## Master brief, milestones 4 to 16

Open the test controls with the small tab on the right edge, or a three-finger double-tap. Everything below is in that menu unless it says otherwise. **Test mode must stay on**: with it on, no call or text can leave the app.

### Milestone 4: Place your dose and the time question
- Jump to a screen → "§7 · Where does your medication fit?". Prefill a profile first (Apartment or Dorm).
- Long-press the dark medication chip, drag it between two rows and let go. A line opens where it will land.
- Tap the chip instead to get the "Place after…" list (the accessibility fallback).
- Continue: the other rows fold away and the question names the activity next to the dose.
- Seed check: Coffee at 8:00 reads "We'll remind you around 8:20 if you haven't taken it. Your window closes at 10:00."
- Put the dose first to see relation "after"; put it after Brush teeth to see the bathroom note.

### Milestone 5: Cap setup
- "Cap setup" section: choose what the fake cap does (found, never found, several; Bluetooth off; permission denied; pairing fails; fit result; count mismatch), then "Jump to a pairing step" P1–P7, E1–E4, or a fit step S1–S3, F1–F4.
- "Never found" and "Pairing fails" take 15 seconds, as in the brief.
- A fit error shown twice adds "Skip for now"; Home then shows "Finish cap setup".
- Tutorial: "Simulate" on screens 2 and 3, or "Fire cap opened" / "Fire cap closed". The pill count doesn't change.
- Close (X) → "Set up later" carries on with no cap; Home shows "Pair your cap".

### Milestone 6: Spaces
- Choose Dorm, Apartment or House on "What kind of place do you live in?". The room list, the 3D preview and the scan's model follow.
- A dorm's common area and kitchenette only appear when a routine activity uses them.

### Milestones 7 and 8: Scan, room confirm, AR
- "Scan stages and AR" → "Jump to a scan stage": H3b room scanned, H3c place your routine, H3e your dose in AR, H3d rooms list, H5 processing.
- The Simulator has no AR, so it shows a still backdrop and every step still works. On the phone, turn "Fake AR" off (the default) to use the camera.
- On the phone, in a real room: aim at a table until the ring is solid, tap the tick, and the pin drops with the activity's name. The strip "This is the…" picks which piece of furniture it was; it accepts its default after 2.5 seconds.
- In the spot anchor's room, after the last pin: "One more thing", then the ghost bottle. Tick keeps it; the arrows button moves it; "Decide later" leaves it to the 3D editor.
- Toggles: AR picker (carousel or fixed), Ask which furniture (always, auto-accept, never), Dose ghost in AR, No furniture detected.

### Milestone 9: 3D editor
- After processing the editor opens. With a spot kept in AR the bottle is already on it; otherwise "Use our suggestion: the kitchen table" places it.
- The routine ribbon at the bottom: tap a chip to go to its room; the clock opens the routine editor.
- The wrench opens "Fix your model": change a category or remove a piece. Turning the bottle's surface into something that can't hold it shows "Your spot changed. Pick a new one?".
- Drag the bottle to a surface that belongs to another activity to see "Take your dose after … instead?".
- "Save spot" → "Put your bottle on the …" with "It's there" and "Later".

### Milestones 10 and 11: The reminder ladder, notifications, Live Activity
- "Schedule and ladder": "Ladder speed ×60", then "Set anchor time to now + 1 min". Leave the app on Home and watch: cap light (about 11 s), reminder (about 21 s), cap sound (about 46 s), last call, then missed at about 2 minutes.
- During quiet hours (11:30 pm–7 am by default) the cap sound and last call are skipped. That is correct. Test in the daytime, or change quiet hours in Settings.
- "Jump to ladder step" 0–5 moves the clock to just before a step. "Back to the real clock" undoes the speed-up.
- Away: set Proximity to "Out of range" before the reminder step. The phase becomes Away and the cap stays silent. Set it back to "Same home" before the window closes for "You're home".
- Notifications need permission (asked when onboarding finishes). Long-press one for "Ring my cap", "I took it", "Remind me in 15 min".
- From the command line: `-homeState usedUpcoming -ladderSpeed 60 -anchorSoon YES`.

### Milestone 12: Home states
- "Home states" has all nine: new (before first window, window open, scan skipped) and used (upcoming, ringing close, taken + mood, missed yesterday, learning card, refill low).
- Learning card: "Seed 7 days of taken times" → "25 min late", then "Move it" or "Keep".
- "Bottle was moved" (under Scan stages and AR) shows "Did your bottle move?".

### Milestone 13: Settings
- Settings → Dose → Reminder: tap the Coffee row for the time wheel; drag Window length; switch ladder steps off; Different on weekends; Learn from my cap.
- Settings → Your space: Your spot (opens the editor), Routine (the combined editor; changing the dose's neighbour asks the time again), Home location, Fix your model.
- Settings → Support: Trusted contact, Prescriber, Need help now, Check-in reminders, Your reason, Summary for your prescriber, Age range.

### Milestone 14: Mood journal
- "Mood journal" → "Open the check-in". Continue with no mood shakes the card. Drag the mood slider: the face bends with it.
- "Set phase" changes the third slider (Anxiety, Enjoyment, Feeling flat) and when side effects are asked (daily in Starting, Mondays after).
- "Force the support tier" 0–3, then save a check-in to see each ending. Tier 0 closes itself after 2.5 seconds.
- Tier 3 and "Open Need help now": every Call, Text and Message button shows "Test mode: this would …" and nothing else happens.
- "Seed a mixed week" then "Open Your week so far": checked-in days, a missed check-in with "Add", missed doses, an "Added later" entry. "Seed an empty week" shows the empty state.
- Tap a day for its page; swipe sideways between days; "Edit" reopens the form.
- From the command line: `-homeState usedUpcoming -checkIn YES`, `-helpNow YES`, `-tier 2`, `-moodSeed mixedWeek -open weekSoFar`.

### Milestone 15: Teaching and motivation
- The phase chip under Home's date opens "Where you are".
- "Show this week's card for week" 0–8. "Treat as under 25" adds the safety line in the Starting phase.
- "Flat mood for 5 days", then save a low check-in (tier 1) to see the "Feeling nothing yet?" link.
- "Trigger milestone" puts its line on today's taken card.
- "Open prescriber summary with seed data" → Share makes a PDF. Nothing leaves the phone unless Share is tapped.

### Milestone 16: Polish
- "Slow animations ×4" for checking motion; Reduce Motion in iOS Settings turns moves into fades.
- VoiceOver: sliders are adjustable; the dose chip has a "Place after…" list; the AR tick reads its current meaning.

### More image slots
Add an image set with these names to `Assets.xcassets`; each shows a dashed box with its name until then.
`art.cap.entry`, `art.cap.card`, `art.cap.hold`, `art.cap.press`, `art.cap.bluetooth`, `art.cap.failed`, `art.cap.screw`, `art.cap.notTight`, `art.cap.noFit`, `art.cap.empty`, `art.cap.lostConnection`, `art.cap.open`, `art.cap.waiting`, `art.milestone.firstDose`, `art.milestone.firstWeek`, `art.milestone.weekThree`, `art.milestone.weekSix`, `art.milestone.firstBottle`.

## State gallery

Every component that changes with state, on one scrolling page: pick a state
on each card, or "All states" to stack them. Open it from the debug menu
(Design → State gallery) or launch with `-stateGallery YES`.

It is live: each card draws the app's own component, and its words come from
the same functions the app uses (`HomeHeadline`, `SupplyTileContent`,
`HomeTileCopy`, `SupplyPeek.make`, `SupplyHeading`, `FindReading`), so a change
to a component shows up in the gallery too. Add new components as a
`StateCard` in `SmartCap/Debug/StateGallery.swift`.

## App map screen pictures

The app map (state controller → App map) shows a picture of each screen above
its box, like frames on a Figma canvas. To refresh them all by themselves:

    scripts/capture-app-map.sh

It builds the app, launches it with `-captureMap YES` so it opens and
photographs every box in turn (about two seconds a screen, hands off the
simulator), and copies the pictures to `design/app-map/`. The camera button on
the map does the same from inside the app, and opening a single box from the
map refreshes that box's picture. Capturing taps through the app like a person
would, so it leaves sample data behind (today's dose marked taken, and so on).

### Edit requests from the map

The pencil button on the app map turns on edit mode: tap screens to tick
them, write what should change, then "Send to Claude". The request is saved
as Markdown with each screen's code reference and picture path, in
`Documents/app-map/latest-request.md` (every one is also kept in
`Documents/app-map/requests/`). Tell Claude "check the map request"; it reads
the newest one with `scripts/map-request.sh`. The app also copies the text to
the clipboard, but the simulator doesn't always pass that on to the Mac.
