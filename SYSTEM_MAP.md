# SmartCap system map

Written December 10, 2026, as an agent's working map. Source code is the authority.
`AGENT_HANDOFF.md` is older and partly stale (it still describes black-and-white
styling and the old hold-to-tap Home); `AUDIT.md` is the latest status against the
master brief; `TESTING.md` lists launch arguments and debug controls.

## What it is

An iPhone prototype (iOS 18, Swift 6, SwiftUI, XcodeGen, no third-party
dependencies) for fitting a daily medication into an existing routine:
set up the medication, describe the routine room by room, pair a smart cap,
optionally scan the home and place routine pins and the dose in AR, then use
Home, the reminder ladder, the Live Activity, Settings and a mood journal.

Everything is faked except AR placement and the label scan. Cap, Bluetooth,
scan geometry (always a premade model), location and notifications delivery
are simulated.

## Targets

| Target | Sources | Role |
|---|---|---|
| SmartCap (app) | `SmartCap/`, `Shared/` | The app |
| SmartCapWidgets | `SmartCapWidgets/`, `Shared/` | Live Activity and Dynamic Island |
| SmartCapTests | `SmartCapTests/` | Swift Testing unit tests (216) |
| SmartCapUITests | `SmartCapUITests/` | Mood check-in UI tests (4) |
| AchooDesignSystem | local package | Brand tokens, type, controls |

App Group `group.smartcap.prototype` joins the app and the widget (`dose.json`).

## Layers

```text
SmartCapApp ── OnboardingModel (one @Observable, injected via environment)
   │              ├─ extensions: +Setup +Cap +AR +Dose +Plan +Ladder +Home
   │              │              +Mood +Education +Editor +Changes +Stubs
   │              ├─ services: CapService, ScanService, SpaceStore, EventLog
   │              ├─ RoutineCoordinator (recomputes plan → schedule → DoseStore)
   │              └─ DoseStore (Shared, App Group) ── DoseActivityCenter → Live Activity
RootView ── NavigationStack(path: [Route]) ── RouteView (route → screen)
        ├─ fullScreenCover: ScanScreen (scan + AR stages)
        └─ sheets: DebugMenu, AnchorTimeSheet, CheckInScreen, RoutineEditorSheet
```

### Model (`SmartCap/Model/`)
- `OnboardingModel.swift` (1.3k lines): navigation (`path`, `advance()`), legacy
  answers, scan state machine (`ScanState`, `startScan`, `finishCurrentRoom`,
  `finishScan`), 3D space and spot choice, persistence snapshot/restore.
- `SetupState.swift`: everything the new onboarding collects (medication draft,
  space type, routine entries, dose position, anchor, trusted contact…).
- `PlanModel.swift`: brief data model, `RoutineEntry`, `ActivityPin`,
  `BottleSpot`, `SpaceType`, `Plan`.
- `CapSetup.swift`: `CapStep` (P1–P7, E1–E4), `FitStep`, `CapSetupState`.
- `ScanStages.swift`: `ScanStage` (`scanning`, `confirm`, `arRoutine`, `arDose`),
  `ARPlacementState`, furniture strip.
- `Domain.swift`, `SpaceModel.swift`, `Premade*.swift`, `Recommendation.swift`:
  rooms, objects, premade homes, legacy room/spot recommendation.
- `Route.swift`: every screen; `Route.setupFlow` is the new onboarding order.
  `DebugDestination` covers sub-states. `PlannedScreen.swift` backs placeholders.
- Copy files, each marked for review: `ClinicalCopy`, `EducationCopy`,
  `InteractionCopy`, `AnchorCopy`, `MedicationCatalog`.

### Engines (`SmartCap/Engines/`) — pure, unit-tested
- `ScheduleEngine`: anchor → expected time → window and ladder steps; learned time.
- `SpotEngine`: best bottle spot from routine, pins and space.
- `RoutineCoordinator`: the one place that recomputes when the plan changes.
- `SupportRules`: treatment phase, mood entries, support tiers (needs clinician review).

### Shared (`Shared/`) — app + widget
- `DoseState` / `DoseStore`: today's dose, phase, proximity, history, cap settings.
- `DoseActivity`: Live Activity attributes, centre and lock-screen intents.
- `ScheduleModel`: `DoseTimeOfDay`, `ClockTime`, `ScheduleAnchor`, `DoseSchedule`.

### Services (`SmartCap/Services/`)
`CapService` (mock), `ScanService` (fake, scripted), `ScanSensorMonitor`
(CoreMotion), `CameraFeed`, `SpaceStore` (JSON in Application Support),
`EventLog` (plus the touch heatmap: `Debug/TapRecorder`, `HeatmapExport`, `HeatmapViewer.html`, and the study runner: `Debug/StudyRunner`, `StudyOverlay`; see `TESTING.md`), `Haptics`, `TonePlayer`, `DoseNotifications`,
`BottleNotificationService`, `LocationService` (faked), `LabelParser`,
**`TestMode`** (on by default; blocks real calls/texts to 988, 741741, 911,
contacts and prescriber).

### 3D (`SmartCap/Space/`, `SmartCap/Cap3D/`, `Screens/AR/`)
SceneKit: `SpaceSceneBuilder/Controller` (editor), `ScanMiniSpaceView` (miniature
during scan), `BottleSession`, `OrthoCamera`; `CapScene` (Settings cap);
`ARPlacementView` + `ARSceneController` (real ARKit, still backdrop in Simulator).

### Style (`SmartCap/Style/`)
**Design system v3 (December 12, 2026, see `DESIGN_SYSTEM_V3_PLAN.md`):** the
package keeps its `Achoo…` names but holds the user's Figma system: off-white
page, white rounded cards, one purple, Inter, radii by role, a purple button
with a pressable edge. (It replaced the Polestar-style system of December 10.)
The app shell is `MainTabScreen` (`Screens/Home/HomeTiles.swift`): icon-only
tabs for Today (`HomeScreen`: week strip, `HomeStatusBlock`, four `HomeTile`s),
Journal (`JournalScreen`, summary words in `Model/JournalCopy.swift`), Help (`SupportScreen`, test mode still applies) and
Settings (`SettingsScreen(isTab:)`: Profile, Alarm, Light, Your space).
Icons are Hairline line icons (MIT) in `Assets.xcassets/Icons`, used through
`HL` (`Style/Icons.swift`); add more by generating SVGs from the registry item
`@hairline/icons`. The check-in (`Screens/Mood/MoodCheckIn.swift`) is one screen.
The bottle's screens (Control, Find my bottle, Not taken yet, Confirmation)
live in `Screens/Bottle/BottleScreens.swift` and are pushed from Home's tiles.

Achoo tokens via `BrandColor`, `BrandType`, `BrandSpace`; `DS` maps brief token
names to Achoo. Shared components: `PrimaryButton`, `SelectableRow`,
`ChoiceCard`, `EditPill`, `RoutineIconTile`, `ArtSlot`/`ArtPanel` (named image
slots — the user supplies all artwork; never draw illustrations).

## The user journey (current)

```text
Welcome
 → Add medication (or label scan) → type → strength → schedule (morning/night)
 → start date → pills → review → watch → reason
 → space type → routine list (+ add-routine sheet, 2 steps) → place dose
 → anchor time → add cap (press / connect / connected) → screw-on → cap tutorial
 → trusted contact
 → scan choice ─ skip → room suggestion → Home
              └ scan → ready → hold → ScanScreen cover:
                   per room: scanning → confirm → AR routine pins → (anchor room) AR dose
                   paused panel (rooms list, edit)
                 → scan complete → recommended spot (L1) → [3D space] → put it there → Home
Home: week strip, compact dose card → dose module sheet, check-in, Settings
Mood: check-in → factors → support ending; week so far, day detail
```

Legacy routes still exist and are partly reachable from the debug menu:
`pairing`, `medication`, `timing`, `routine` (older onboarding, using
`RoutineItem` and `RoomKind`). The new onboarding uses `RoutineEntry` and
`SpaceRoom` ids. Both models coexist; `syncDose()`/`commitSetup()` bridge them.

## Testing and tools

- Build: `xcodegen generate` after adding files; then `xcodebuild` (see `TESTING.md`).
- Launch args (DEBUG or `-prototypeControls YES`): `-jumpTo <route|destination>`,
  `-prefill apartment|dorm`, `-scanStage confirm|arRoutine|arDose|roomsList`,
  `-capStep P1…P7`, `-homeState …`, `-ladderSpeed 60 -anchorSoon YES`, and more.
- State controller: right-edge "Controls" tab or three-finger double-tap.
- Sim note: iPhone 17 Pro (402×874) matches Figma frames; avoid `smartcap://`
  URLs in the iPhone 13 mini simulator; the user's phone is a 13 mini (no LiDAR).

## Design source

Figma file `t8iDP4U3ZD4GYikvq4ebLE`: onboarding section `112:10440`,
AR/LiDAR section `121:6393`. Only the desktop Figma MCP works, and
`get_design_context` is blocked until a project folder is added under
Dev Mode → MCP → Allowed directories; the four cap/welcome photos are 1x stand-ins.

## Open threads (December 10, 2026)

- Scanner and AR interactions: waiting for the user's walkthrough; current
  confirm card, between-rooms card, paused edit and "Resume scanning" are guesses.
- Full-resolution images from Figma.
- Figma note: confirm the pill count was read correctly (not done).
- Team ID for device signing and the Time Sensitive Notifications capability.
- `AUDIT.md` gaps: AR ghost details, editor intro orbit, motion loops, maquette look.
- Nothing from the Figma pass is committed; `AGENT_HANDOFF.md`/`TESTING.md` not updated for it.
