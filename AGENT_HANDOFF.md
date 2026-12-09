# SmartCap: project and agent handoff

Last reviewed: December 7, 2026.

## Purpose and how to use this document

This is a model-independent handoff for coding and design agents, including Codex, Claude, and Gemini. Read it before continuing this project, then inspect the relevant source files. Source code is the authority for current behavior; this document describes the reviewed state and agreed product direction.

This filename is not automatically loaded by every agent. Ask the agent to read `AGENT_HANDOFF.md` at the start of a new session. No particular agent service, plugin, or prior conversation is needed to understand the workflow below.

Suggested starting prompt:

> Read AGENT_HANDOFF.md, inspect the current implementation, and summarize the relevant state before working on my next request. Preserve the established minimalist mid-fi aesthetic and unrelated work.

## Product and current focus

SmartCap is a native iPhone prototype for fitting medication-taking into an existing daily routine. Onboarding gathers a medication, pill count, time of day, and activities assigned to rooms. An optional simulated home scan produces a space for placing activities and eventually suggesting a bottle location.

The current requested focus is the pill-bottle interaction. The user approved a **long-press gesture to simulate an NFC tap**. Do not assume real NFC or cap hardware is connected.

The user's testing phone is an **iPhone 13 mini**. The project currently requires **iOS 18 or later**.

## Agreed design direction

Use the existing minimalist, mid-fidelity aesthetic across future screens:

- Black, white, and neutral grays.
- Generous whitespace and large, light-weight screen titles.
- Simple outline illustrations of the bottle and cap.
- Rounded cards, thin borders, and restrained gray fills.
- Full-width black primary buttons with white text; quiet secondary text actions.
- Short, clear status messages and restrained spring motion.
- A light haptic at detection and a success haptic at completion.
- Respect accessibility, small screens, and Reduce Motion.

Reuse `Palette`, `Metrics`, `.screenTitle`, `.cap`, `PrimaryButton`, `LinkButton`, and `FooterBar`. Do not introduce a separate visual system for the bottle flow.

Current tokens in `SmartCap/Style/Theme.swift`:

| Token | Value |
| --- | --- |
| Horizontal margin | 24 pt |
| Primary button minimum height | 56 pt |
| General component corner radius | 18 pt |
| Row spacing | 12 pt |
| Screen title | System large title, light weight |
| Default spring | Response 0.35, damping fraction 0.75 |

The home bottle card uses a 28 pt corner radius and a quiet gray fill. The dose interaction uses a native large sheet with a drag indicator.

### Sketch interpretation

The user's paper sketch showed a compact medication card before interaction, then a confirmation with a checkmark, remaining-pill count, and actions for going home or entering a mood journal. It also proposed animating the count change.

The agreed refinement adds an **unlocked, not yet taken** state. Unlocking must not itself record a dose. The medication name stays visible after confirmation. The ambiguous sketch label resembling “3 of 27” has not been implemented because its meaning was not established. Medication strength is not currently modeled; do not invent a strength from the sketch.

The reference image was supplied at `/Users/memoryiswar/Downloads/unnamed.jpg`; that path is machine-specific and is not a bundled project asset.

## Implemented bottle workflow

Entry point: `.home` routes to `HomeScreen`.

```text
Home: medication card (or smartcap://tap notification)
  └─ Hold the bottle/card for 0.65 seconds (or open via simulated notification)
      ├─ Already recorded today → Medication taken sheet (with Undo option)
      ├─ No cap paired (cap == nil) → Log today's dose sheet (manual confirmation)
      └─ Paired cap → Detecting cap… → Unlocking… (via CapService.unlock())
          ├─ Failure (Bluetooth off / Never found) → Try again or Log dose manually
          └─ Unlocked (cap lifts, capUnlocked haptic) → Bottle unlocked
              ├─ Not now / dismiss → Home, no dose recorded
              └─ I took it → Cap closes + capClosed/success haptics → Medication taken
                  ├─ Done → Home with Taken today status
                  ├─ Undo today's dose → Restores pill count & clears today's timestamp
                  └─ Check in with your mood → Dismiss sheet and show placeholder notice
```

### Home state

- Shows date, “Your daily moment,” medication name, optional brand, dose period, and remaining pills.
- Includes an inline “Edit” / “Refill” pill-count button (opening a `CountStepper` sheet) so counts can be updated at any time, including from the zero-pills state.
- Uses the medication selected during onboarding; default is Sertraline / Zoloft, 30 pills, morning.
- Touch-down on the card plays a subtle initial haptic (`capTapStart`), pulses `CapArt`, and animates a bottom progress bar across the 0.65-second hold (unless Reduce Motion is enabled).
- Releasing too early plays a `.nudge` haptic, subtle shake, and displays a brief reminder to touch and hold.
- When `cap == nil` (the user chose “Don't have a cap yet?”), Home shows a “Pair your smart cap” card that opens `PairingScreen` in a sheet without leaving Home, and bottle confirmation uses manual wording instead of fake cap-unlock copy.
- A VoiceOver action named “Simulate bottle tap” offers an alternative to the gesture.
- Toolbar controls open the existing debug menu.

### Unlocking and unlocked states

- A custom SwiftUI sheet driven by `OnboardingModel.bottlePhase` appears; this is not Apple's NFC system sheet.
- `CapService.unlock()` (implemented in `MockCapService`) streams `.identifying` → `.unlocking` → `.unlocked` (or `.failed(CapUnlockFailure)`), respecting `DebugSettings.capBehaviour`.
- `CapArt` pulses while identifying/unlocking inside an `OrbitRing`, then lifts the cap (`capLift = 24`) and plays `Haptics.play(.capUnlocked)` when unlocked, posting a VoiceOver announcement.
- “I took it” explicitly confirms a dose. “Not now,” cancellation, or sheet dismissal leaves the count unchanged.
- With zero pills, confirmation is disabled and an “Update pill count” button lets the user adjust the count directly.
- Failure states (`.bluetoothOff`, `.notFound`) offer “Open Settings” / “Try again” plus a “Log dose manually” fallback.

### Taken state

- Confirming triggers `Haptics.playCapClosedThenSuccess()` (a rigid `capClosed` latch click followed ~180 ms later by `.success` notification vibration) while `CapArt`'s `capLift` animates back to `0` (cap closed).
- Shows “Medication taken,” the medication name, bouncing checkmark, recorded time (`Cap closed · Recorded at …` for paired cap), and new remaining count.
- Numeric text transitions animate the pill count downward when motion is enabled.
- Closing returns to a card marked “Taken today.”
- Long-pressing again shows the existing confirmation without subtracting another pill; “Undo today's dose” restores the pill count and clears `lastDoseTakenAt`.
- The mood-journal action currently shows an alert explaining that the journal will be designed later. No mood entry is collected or saved.

### Simulated tap notifications & deep link

- `smartcap://tap` routes directly to Home and triggers `OnboardingModel.triggerBottleTap(source: "notification")`.
- `BottleNotificationService` schedules a 4-second local `UNUserNotificationCenter` banner from Testing tools (“Send tap notification (4s)”) and routes notification taps into `smartcap://tap`, letting testers lock the phone or go to the iOS Home Screen and tap the banner to enter the unlock sheet.

## State and persistence

`OnboardingModel` is a main-actor observable model injected into SwiftUI's environment.

Bottle-specific behavior:

- `lastDoseTakenAt: Date?` stores the latest confirmation timestamp.
- `hasRecordedDose(on:)` compares that timestamp with a date using `Calendar.current`.
- `recordDose(at:)` returns false if a dose was already recorded on that calendar day or if no pills remain.
- Successful confirmation decrements the count by exactly one, updates any in-memory cap count through `setPillCount`, saves a snapshot, and logs `dose_confirmed`.
- `reset()` clears the dose timestamp along with onboarding data.
- Home refreshes its date when the app becomes active and periodically while displayed.

- `SavedOnboarding` now includes optional `lastDoseTakenAt` and `cap`, allowing older JSON without these keys to decode. The JSON store uses `onboarding.json` in the app's Application Support directory. The event log is a separate local JSON file.

Important limits:

- This is a **single-dose-per-local-calendar-day prototype**, not a general medication schedule.
- Only the most recent dose timestamp is stored; there is no dose-history database.
- The count assumes one pill per confirmation; dosage quantity and medication strength are not modeled.
- The current store ignores encoding/read/write failures; save success is not surfaced to the interface.
- Debug jumping to Home can bypass onboarding. Confirming from that state saves a snapshot that will restore to Home on relaunch.
- Clock/time-zone changes can affect calendar-day comparison. Do not represent this prototype rule as production duplicate-dose protection.

## Architecture and files to read

Paths below are relative to the repository root so they work across machines.

| File or directory | Responsibility |
| --- | --- |
| `project.yml` | XcodeGen project definition; Swift 6, iOS 18+, iPhone target |
| `SmartCap/App/SmartCapApp.swift` | App entry and shared model injection |
| `SmartCap/App/RootView.swift` | Navigation, route-to-screen mapping, sheets, debug URL handling |
| `SmartCap/Screens/HomeScreen.swift` | Home bottle card, long press, unlock sheet, confirmation, journal notice |
| `SmartCap/Art/CapArt.swift` | Canvas bottle illustration; animatable `capLift` |
| `SmartCap/Model/OnboardingModel.swift` | Flow intents, shared state, dose recording, persistence snapshot/restore |
| `SmartCap/Model/Domain.swift` | Medication, dose period, routine items, room categories |
| `SmartCap/Model/Route.swift` | Navigation routes and debug destinations |
| `SmartCap/Services/SpaceStore.swift` | Saved data and local JSON persistence |
| `SmartCap/Services/Haptics.swift` | Named haptic feedback |
| `SmartCap/Services/EventLog.swift` | Local testing events and exportable log |
| `SmartCap/Services/CapService.swift` | Protocol and simulated cap pairing & unlock (`MockCapService`) |
| `SmartCap/Services/BottleNotificationService.swift` | Simulated local tap notifications and `smartcap://tap` dispatch |
| `SmartCap/Services/ScanService.swift` | Protocol, `ScanUpdate` progress, and scripted `FakeScanService` |
| `SmartCap/Services/ScanSensorMonitor.swift` | CoreMotion gyroscope pan/speed tracking for live scanning on device |
| `SmartCap/Services/CameraFeed.swift` | Live camera preview and coarse frame-luminance dark-room detection |
| `SmartCap/Space/ScanMiniSpaceView.swift` | Compact bottom-corner 3D SceneKit dollhouse built live during scanning |
| `SmartCap/Style/` | Palette, typography, spacing, reusable controls and screen layouts |
| `SmartCap/Space/` | SceneKit apartment rendering, camera, springs, hit testing |
| `SmartCap/Screens/SpaceScreen.swift` | Existing 3D space and activity-placement UI |
| `SmartCap/Screens/PlaceholderScreens.swift` | Remaining stand-in routes, including bottle-spot flow |
| `SmartCap/Debug/` | Debug menu and three-finger double-tap installer |
| `SmartCapTests/FlowTests.swift` | Swift Testing model, flow, recommendation, placement, and dose tests |

`CapArt` conforms to `@preconcurrency Animatable` for Swift 6 compatibility with its SwiftUI actor isolation. Its default `capLift` is zero, preserving other screens' illustrations.

### Broader implementation status

Implemented: onboarding screens, routine editing, room recommendation for skipping the scan, debug tooling, local persistence, 3D space/activity-placement implementation, and the new home bottle flow.

Simulated: cap connection and room scanning. On a real phone, `ScanSensorMonitor` (CoreMotion gyroscope) and `CameraFeed` frame luminance drive scan progress and dark-room/speed coaching while `ScanMiniSpaceView` builds the 3D apartment model live in the bottom corner so the full camera view stays open; the resulting space is still `SpaceModel.premade` (non-Pro phones like the iPhone 13 mini do not have hardware LiDAR for `RoomPlan`). Simulator and unit tests use `FakeScanService`'s timed fallback.

Still incomplete: mood journaling is not designed or implemented. The bottle-spot recommendation and placement screens are now real; see "Scan and bottle-placement update" at the end of this document, which supersedes older descriptions of the scan, processing and spot screens above.

Earlier project analysis described the space UI and Home as placeholders. That assessment is now stale: `SpaceScreen` and `HomeScreen` are wired into `RootView`. Inspect current code before repeating older findings.

## Local build workflow

Requirements: macOS, Xcode with an iOS SDK, and XcodeGen if regenerating the project.

```sh
# Run from the repository root.
xcodegen generate

# Compile for the simulator without configuring a physical-device signing team.
xcodebuild \
  -project SmartCap.xcodeproj \
  -scheme SmartCap \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/SmartCapBuild \
  build

# Find an available simulator destination.
xcrun simctl list devices available

# Replace SIMULATOR_UUID with an available device identifier.
xcodebuild \
  -project SmartCap.xcodeproj \
  -scheme SmartCap \
  -destination 'platform=iOS Simulator,id=SIMULATOR_UUID' \
  -derivedDataPath /tmp/SmartCapBuild \
  -parallel-testing-enabled NO \
  test
```

The `.xcodeproj` is generated and ignored by Git. Change `project.yml` for durable project settings. If files are added, regenerate the project. Regeneration can replace settings configured only in Xcode, including a local signing-team choice.

## Testing on the user's iPhone 13 mini

1. Use iOS 18 or later and an Xcode version supporting the installed iOS version.
2. Generate the project if needed, then open `SmartCap.xcodeproj` in Xcode.
3. Connect the iPhone by cable, unlock it, and accept the computer-trust prompt.
4. Sign into Xcode's Apple Accounts settings with the user's own Apple Account.
5. Select the SmartCap app target → Signing & Capabilities. Enable automatic signing and select the user's team. Use a unique bundle identifier if signing reports a conflict.
6. Enable Settings → Privacy & Security → Developer Mode on the phone, following restart prompts. If the option is absent, first connect the phone to Xcode and attempt device setup.
7. Select the phone as Xcode's run destination and press Run. Follow any device-side developer-trust prompts.
8. Complete onboarding or open testing tools with a three-finger double-tap and choose “M · Home.”
9. Hold the bottle illustration for about 0.65 seconds, wait for the unlocked state, then press “I took it.”

A personal Apple Account can be used for local testing with a Personal Team; this simulated flow does not require NFC entitlements or NFC hardware. Physical haptics need a real phone.

Apple references:

- [Running your app on physical or simulated devices](https://developer.apple.com/documentation/Xcode/running-your-app-on-simulated-or-physical-devices)
- [Enabling Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)

## Debugging and repeatable demos

- Three-finger double-tap opens testing tools from anywhere.
- Home also has a visible prototype-controls toolbar button.
- Choose “M · Home” to jump directly to the bottle experience.
- `smartcap://tap` jumps to Home and opens the bottle tap/unlock sheet.
- `smartcap://jump/home` is an existing debug deep link. The OS may ask before opening it.
- `smartcap://debug` opens testing tools (which also include “Simulate bottle tap” and “Send tap notification (4s)”).
- “Reset onboarding” clears the saved onboarding and dose timestamp. Then jump to Home again for a fresh demo. This resets other onboarding choices too; it is not a dedicated dose-only reset.
- Repeated taps on an already-recorded day deliberately reopen the taken state.
- Event logs include `bottle_tap_simulated` and `dose_confirmed`; export from testing tools.

### Manual acceptance checklist

- Hold the bottle: unlock sheet appears; a regular short tap does not record a dose.
- Cancel or dismiss before confirming: count remains unchanged.
- Confirm: count decreases once, checkmark/time appear, and Home reads “Taken today.”
- Repeat the interaction: no additional decrement.
- Relaunch: count and confirmation remain.
- Mood button: placeholder notice appears; the dose stays saved.
- Zero pills: confirmation is unavailable and count never becomes negative.
- Verify layout on the 13 mini, including larger text and bottom safe area.
- Verify VoiceOver's “Simulate bottle tap” action and Reduce Motion behavior.

## Validation performed during implementation

- Simulator `build-for-testing` (`SmartCap` and `SmartCapTests` targets): **passed** for the bottle/notification/haptic/refill updates (`xcodegen generate` + `xcodebuild build-for-testing` targeting iPhone 17 Pro simulator).
- After the subsequent scanner & 3D corner mini-model changes, `xcodegen generate` **passed**, while `xcodebuild build-for-testing` was blocked because `/Applications/Xcode.app` updated to `Xcode 27.2` (`27B52`) during the session and requires accepting the new Xcode license before compiling (`sudo xcodebuild -license` or opening Xcode). Do not report the post-scanner changes as built/tested until compiled after accepting the license.
- Automated tests were added for duplicate prevention, decrementing, relaunch persistence, next-day confirmation, empty-bottle rejection, loading legacy JSON without `cap` or `lastDoseTakenAt`, `CapService.unlock()`, failure fallback, dose undo, pill-count clamping, `smartcap://tap`, `resumeScan(restartingRoom:)` progress preservation/reset, and scan object reveal.
- **Test execution did not run on simulator** in this environment: `xcodebuild test` / `test-without-building` previously failed to launch on simulator (`DTServiceHubClient` on iPhone 17 Pro, and `No space left on device` creating `IXPlaceholder` staging directory on iPhone 17 because the host disk had <500 MB free). Do not report the test suite as executed/passing until run with sufficient disk space or on a physical iPhone.
- No physical iPhone test has been performed by the agent. The user plans to test their phone.

## Real NFC and cap hardware: future boundary

Do not confuse these separate events:

1. Bottle identified.
2. Physical cap unlocked.
3. Bottle opened or pill dispensed.
4. Person confirms taking medication.

The prototype simulates the first two and uses explicit confirmation for the fourth. It does not sense opening, dispensing, or ingestion.

For a future implementation, Core NFC can identify a compatible tag in an app-initiated reader session. Background tag reading can offer an iOS notification leading into the app through an appropriate universal link. It does not let an ordinary tag automatically display this app's custom sheet above the lock screen or another app. The Apple Pay sheet is not the custom medication interface.

A passive tag alone does not unlock a physical cap. That requires suitable cap electronics, authentication, a lock mechanism, and a command/acknowledgment channel. Show “Bottle unlocked” only after genuine hardware acknowledgment when moving beyond simulation.

The volume-up/down combination was discussed and rejected as the prototype trigger. The approved trigger is long press. Apple's camera hardware-button APIs are intended for camera capture, not general bottle shortcuts.

References to recheck when implementing real NFC:

- [Apple NFC interface guidance](https://developer.apple.com/design/human-interface-guidelines/nfc/)
- [Background tag reading](https://developer.apple.com/documentation/CoreNFC/adding-support-for-background-tag-reading)
- [Camera hardware-button API context](https://developer.apple.com/videos/play/wwdc2025/253/?time=374)

## Continuing work

The user has not yet chosen the next implementation milestone. Potential follow-ups are physical-phone layout testing, refinement of the bottle transition, mood-journal design, and later real NFC/hardware integration. These are possibilities, not authorization to implement all of them.

Before editing:

1. Read the current files and any applicable repository instructions.
2. Preserve the agreed aesthetic and existing workflows.
3. Keep dose confirmation distinct from detection/unlocking.
4. Do not invent medication strength, progress metrics, journal content, or hardware capabilities.
5. Preserve backward compatibility for existing saved data when adding fields.
6. Keep model mutations in explicit model intents; use the existing shared styles.
7. Run relevant build/tests, distinguish environment failures from code failures, and report the exact validation limits.
8. Update this handoff when behavior or workflow changes.

There may be concurrent or unrelated work in the parent repository. Do not discard or overwrite it. Paths, simulator UUIDs, temporary build logs, and local signing choices are environment-specific; discover them rather than assuming they match a previous agent's session.

## State controller update

The testing menu is now titled **State controller**. Open it with the persistent
**Controls** button on the main flow or scan screen, the Home toolbar icon,
the Controls button inside the bottle sheet, or a three-finger double-tap.
Power + volume down is reserved for iOS power/SOS behavior and is not intercepted.

`SmartCap/Debug/PrototypeScenario.swift` defines repeatable bottle presets:
paired and ready, unpaired/manual, low stock (3), empty, already taken (29 left),
unlocked, cap not found, Bluetooth off, and timed out. Add future scenarios to
this enum and its model-extension switch. Existing navigation destinations remain
in `DebugDestination`; existing cap behavior and scan-speed controls remain available.

Selection queues `pendingPrototypeScenario`, closes the controller, and applies
the scenario from the controller sheet's `onDismiss`. This avoids opening a bottle
sheet while its controller is still being dismissed. It cancels active model flow
tasks through `dismissBottleSheet()` and `jump(to: .home)`. Presets are applied in
memory and logged as `prototype_scenario`; they do not write an onboarding snapshot.
Subsequent dose, refill, or other save actions can persist the resulting test data.
Select **Ready to take · paired cap** for a fresh 30-pill demo without today's dose.
Direct failure presets show the failure immediately. Existing Cap settings control
subsequent simulated attempts; the timed-out preset's Retry uses the success setting.

The Home implementation has evolved since the earlier sections: bottle phases now
live in `OnboardingModel`, cap unlocking uses the service event stream, unpaired
bottles use manual entry, and refill/undo actions and notification testing exist.
Read the current model and Home screen before modifying these flows.

## Mood check-in — milestone 1 (December 7, 2026)

The user requested the mood journal in the iPhone app only, using the attached
"Mood check-in: build brief". That brief asks to stop after each milestone for
testing on an iPhone 13 mini. Work currently stops at milestone 1; do not describe
the journal as fully implemented. The named reference image and main prototype
prompt were not present in the workspace, so the written brief guides the layout.

`CheckInScreen` was already built and reachable from Controls. Home's coming-soon
alert is now replaced with that actual screen. Confirming a dose dismisses the
bottle sheet, then its `onDismiss` opens the check-in; this avoids overlapping
modal presentations. After closing it, Home's "Check in with your mood" button
can open it again. Controls → Open check-in still works.

The screen has five path-drawn mood faces, None/Mild/Strong symptom selections,
light selection haptics, and an always-enabled Save action. Save without a mood
shakes the faces (unless Reduce Motion is enabled) and shows the inline prompt.
Selecting a face clears the prompt. A valid Save currently displays the explicit
milestone preview alert; it does not persist answers or show a saved timeline.
Saving/editing today's entry is milestone 2, followed by the saved screen,
timeline logic, support/copy rules and remaining debug controls.

The top question band now includes the status-bar region. Accessibility text uses
a wider two-column face grid, vertical symptom cards and a fitted Save label.
Basic `checkin_opened`, `mood_selected`, `symptom_changed` and `save_without_mood`
events use the existing exportable event log; the remaining event additions are
not yet implemented.

`SmartCapUITests/MoodCheckInUITests.swift` covers empty-save validation, default
symptom values, exclusive selections, closing, automatic dose → check-in,
reopening from Home and large accessibility text. It is a normal UI test target
in the SmartCap scheme (`-only-testing:SmartCapUITests`); the old isolated
`run.py` runner is gone.

The runner creates a temporary XcodeGen project with a separate fake-app bundle
identifier. It does not regenerate the main `.xcodeproj` or reset device signing.
All three UI tests passed on an iPhone 13 mini / iOS 18.5 simulator. Physical-device
compilation also passed without signing. Review images and attachment manifests
are under `verification/mood-checkin/`; the latest default-size captures are in
`final/`, with the final large-text refinement in `large-text/`.

Phone test: run the app, use Controls → Open check-in, try Save with no face,
select a face and symptom severities, and close. Then load the paired-ready bottle
scenario, hold the bottle and confirm a dose: the check-in should open after the
dose sheet closes. Haptic feel requires a real phone.

Verification note: after the passing UI runs and earlier device build, concurrent
edits arrived in `Route.swift`, `Domain.swift`, `SpaceModel.swift` and
`Recommendation.swift` (around 15:59). The latest main-project build failed with
`SpotMode` missing from the new route file while the unchanged model and placeholder
screens still reference it. The route file also adds `routineLocation` and
`scanComplete`. Do not undo those edits to restore the old flow; coordinate with
the ongoing navigation work before calling the combined current tree buildable.

## Scan and bottle-placement update

This section describes the current scan and placement flow. Where it differs from
earlier sections, this section is right. The scan is still simulated.

Flow after the routine:

```text
E  Routine (order, add, remove, room per activity)
F  Scan choice ── skip ──> G Room suggestion ──> Home
H1 Get ready ─> H2 Hold it like this ─> H3 Scan (one room at a time)
H5 Scan complete (finished model)
L1 Best spot + other spots ── Use this spot ───────> L3 Put it there ─> Home
        └─ Place it in the 3D space ─> 3D space ─ Keep it here ─> L3
```

- **Rooms from names.** `RoomKind.suggested(forActivityNamed:)` in `Model/Domain.swift`
  matches an activity to a room by keyword. No match is `.other`, shown as
  "Unassigned". The routine screen's per-row room menu can change it.
- **Routine tags in the 3D space.** There is no separate "Routine location"
  screen; one was built and removed at the user's request. The tag above each
  room in the 3D overview (`RoutineTag` in `Screens/SpaceScreen.swift`) reads
  "2 routines · Bedroom", opens in place to list the activities, and its pencil
  turns them into checkboxes to move or remove. `OnboardingModel.routineGroups`
  feeds it. Unassigned activities get a tag in the corner of the overview.
- **Scan.** A room still completes by itself or with "Done with this room", but
  the next room starts only from `startNextRoom()` ("Next: Kitchen").
  `ScanState.isAwaitingNext`, `celebratedRoom` (the 1.5 s "Done with the bedroom"
  card) and `isBlockedByCamera` are the new sub-states. There is no Pause button
  (removed at the user's request); the paused panel still appears when the app
  goes to the background. After the last room's
  card the scan closes itself (`finishScan()`).
- **Miniature model.** `ScanMiniSpaceView` draws a pending room as a faint
  blueprint, a room being built as an outline, and a built room solid. A room
  turns blue for 0.5 s when it completes, then fades back; Reduce Motion skips
  that. Outline and tint are uniforms on `EdgedMaterial`'s shader modifier
  (`setOutlineOnly`, `setTint`). The blue is the one deliberate exception to the
  black, white and grey palette; the user asked for it.
- **Processing screen removed.** `Route.processing` is now `Route.scanComplete`
  (`ScanCompleteScreen`). `buildSpace()` runs as that screen opens.
- **Recommendation.** `recommendSpot(routine:space:pins:)` in
  `Model/Recommendation.swift` reuses `recommendRoom` for the room, then takes an
  eligible surface in it (a pinned one, then a table, then the first). It never
  returns a surface with a heat or humidity flag. `recommendSpots` adds every
  other unwarned surface after it; L1 shows the best spot, then "Other spots",
  and "Use this spot" applies to whichever row is selected (`useSpot(_:)`).
- **No default spot.** `ensureBottleSpot()` and the kitchen-table default are
  gone. "Choose a different spot" clears `chosenSpotID`; the bottle stands in a
  tray until it is placed, and "Keep it here" is disabled until then.
  `SpotMode` is gone: L1 is `Route.spot`, the alternative is `Route.space`.
- **Back stack.** "Keep it here" builds `… .spot, .space, .placeBottle`, so back
  from the instruction returns to the 3D space. "Use this spot" builds
  `… .spot, .placeBottle`.
- **3D space.** Inside a room, carrying the bottle out over a neighbouring room
  and holding it there for 0.5 s moves the camera to that room
  (`BottleSession.roomHoverDelay`); there is no menu or chips. There is no
  "Choose from a list" (removed at the user's request), so VoiceOver has no way
  to place the bottle in the 3D space; the L1 list is the accessible route.
  A warned surface is confirmed in a sheet. The scene is
  framed between the measured heading and controls, not fixed offsets.
  `SpaceSceneController.reduceMotion` removes camera and bottle animation.
- **Denied camera.** The scan holds still and offers "Open Settings" or "Skip
  scanning". The debug menu's "Simulate camera denied" shows it in the Simulator.
- **Outlines.** Model outlines are hairlines (0.3 to 0.4 pt per face), and the
  miniature halves that again (`SpaceSceneBuilder(edgeScale:)`). The user found
  heavier lines too prominent, especially small.
- **Paused panel.** Scan progress is not saved to disk; the panel says rooms are
  kept for the session.
- **Prototype controls** exist only in DEBUG builds, or with the
  `prototypeControls` flag (`-prototypeControls YES`). See `Debug/PrototypeControls.swift`.
- `Screens/PlaceholderScreens.swift` keeps its name but now holds real screens:
  `RecommendedSpotScreen`, `PlaceBottleScreen` and `SpotPreview`.

Validation for this update: `xcodebuild build` and `xcodebuild test` on an
iPhone 16 simulator both passed (79 tests, 7 suites), including offscreen render
checks of the outline and tint shader. No screen was looked at in a running
Simulator, and nothing was run on a phone. Two older tests had fixtures that
could never pass and were corrected (`olderJsonWithoutCapOrDoseDateStillDecodes`
was missing `pins`; `tappingBareFloorFindsTheRoom` aimed at floor hidden behind the sofa).


## Home, dose module, Live Activity and Settings (December 2026)

Built from the "Home, dose module, Live Activity and Settings" brief, restyled
with the Achoo design system (the brief's black-and-white tokens were replaced;
`DS` in `Style/Tokens.swift` maps the brief's token names onto Achoo).

- **One source of truth:** `Shared/DoseState.swift` and `Shared/DoseStore.swift`
  (App Group `group.smartcap.prototype`, file `dose.json`). `DoseStore.shared`
  is used by the app and by the lock-screen intents; every change calls
  `DoseActivityCenter.shared.sync`, so Home and the Live Activity agree.
- **Home:** `Screens/Home/`. `DoseModule` holds the far and close layouts, the
  proximity transition (`matchedGeometryEffect` ids `cap` and `count`), the
  taken and missed cards and the warning line. `CapPhaseView` animates the cap
  by phase; `DoseProgressLine` and `DoseActionRow` are the four-node line and
  the three round buttons. `WeekStrip` pages through weeks and selects a day.
- **Live Activity:** `Shared/DoseActivity.swift` (attributes, centre, intents)
  and `SmartCapWidgets/DoseLiveActivity.swift` (lock screen, Dynamic Island,
  previews of every phase). It uses system fonts: custom fonts are not reliable
  in views the system renders out of process.
- **Settings:** `Screens/Settings/`. One screen keeps the 3D cap header
  (`Cap3D/CapScene.swift`) in place and swaps the list for a detail page;
  `CapScene.fly(to:)` moves the camera between `defaultView`, `grilleView`,
  `ringView` and `baseView`. `Services/TonePlayer.swift` makes the five tones.
- **Removed:** the old Home (hold-to-tap bottle card, dose sheet, bottle
  scenarios) and `PrototypeScenario`. `OnboardingModel.lastDoseTakenAt` is only
  read once, to carry an old saved dose into the dose store.
- **Testing shortcuts:** launch arguments `-jumpTo home`, `-dosePhase`,
  `-doseProximity`, `-doseWalk YES`, `-slowAnimations YES`, `-seedHistory YES`,
  `-doseWarning YES`, `-capDisconnected YES`, `-startActivity YES` (DEBUG
  builds, or with the prototype flag). See `TESTING.md`.
- **Not done:** phases are driven by the debug menu, not the clock; proximity
  never comes from a real cap; the cap lid lifts but does not tilt.
