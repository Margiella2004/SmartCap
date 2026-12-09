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
- **Test mode** is on by default and must stay on. Turning it off asks for confirmation. Nothing uses it yet; the support screens (milestone 14) will.
- **Style samples** (bottom of the controls) now also show the chips, grouped rows and dashed card the new screens use.

## Master brief, milestone 2: data and engines

No screens change in this milestone. To see it, run the unit tests (⌘U in Xcode, or the command in the README) and look at these suites:

- **ScheduleEngine**: the window, the ladder, quiet hours, weekends, early and late, learning, time zones. Tests 1–12 are the brief's list in Part 5.12.
- **SpotEngine**: the suggested spot. Tests 1–10 are the brief's list in Part 7, section 4.
- **Support tiers**: one test per tier and the edge cases. Every threshold is in `SupportRules`.
- **RoutineCoordinator**: the worked examples in Part 8.7 and the propagation rules in Part 8.5.

The numbers to tune are at the top of `SmartCap/Engines/ScheduleEngine.swift` and in `SupportRules`.
