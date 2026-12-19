# SmartCap system map

Written December 10, 2026, as an agent's working map. Source code is the authority.
`AGENT_HANDOFF.md` is older and partly stale (it still describes black-and-white
styling and the old hold-to-tap Home); `AUDIT.md` is the latest status against the
master brief; `TESTING.md` lists launch arguments and debug controls.

## What it is

An iPhone prototype (iOS 18, Swift 6, SwiftUI, XcodeGen, no third-party
dependencies) for fitting a daily medication into an existing routine:
set up the medication, describe the routine room by room, pair a smart cap,
then use Home, the reminder ladder, the Live Activity, Settings and a mood
journal. The bottle's spot comes from the routine (a premade home model).

**December 14, 2026: the home scan, AR placement and 3D space editor were
removed** (screens, routes, Home cards, debug shortcuts and their tests). The
last commit that has them is `a65a81f` on `smartcap-v3-user-testing`.

Everything is faked except the label scan. Cap, Bluetooth, the home model
(always premade), location and notifications delivery are simulated.

## Targets

| Target | Sources | Role |
|---|---|---|
| SmartCap (app) | `SmartCap/`, `Shared/` | The app |
| SmartCapWidgets | `SmartCapWidgets/`, `Shared/` | Live Activity and Dynamic Island |
| SmartCapTests | `SmartCapTests/` | Swift Testing unit tests (210) |
| SmartCapUITests | `SmartCapUITests/` | Mood check-in UI tests (4) |
| AchooDesignSystem | local package | Brand tokens, type, controls |

App Group `group.smartcap.prototype` joins the app and the widget (`dose.json`).

## Layers

```text
SmartCapApp ── OnboardingModel (one @Observable, injected via environment)
   │              ├─ extensions: +Setup +Cap +Dose +Plan +Ladder +Home
   │              │              +Mood +Education +Editor +Changes +Stubs
   │              ├─ services: CapService, ScanService, SpaceStore, EventLog
   │              ├─ RoutineCoordinator (recomputes plan → schedule → DoseStore)
   │              └─ DoseStore (Shared, App Group) ── DoseActivityCenter → Live Activity
RootView ── NavigationStack(path: [Route]) ── RouteView (route → screen)
        └─ sheets: DebugMenu, AnchorTimeSheet, CheckInScreen, RoutineEditorSheet
```

### Model (`SmartCap/Model/`)
- `OnboardingModel.swift`: navigation (`path`, `advance()`), legacy answers,
  the premade space and spot data (`ensureSpace`, `spotOptions`, pins),
  persistence snapshot/restore.
- `SetupState.swift`: everything the new onboarding collects (medication draft,
  space type, routine entries, dose position, anchor, trusted contact…).
- `PlanModel.swift`: brief data model, `RoutineEntry`, `ActivityPin`,
  `BottleSpot`, `SpaceType`, `Plan`.
- `CapSetup.swift`: `CapStep` (P1–P7, E1–E4), `FitStep`, `CapSetupState`.
- `Domain.swift`, `SpaceModel.swift`, `Premade*.swift`, `Recommendation.swift`:
  rooms, objects, premade homes, legacy room/spot recommendation.
- `Route.swift`: every screen; `Route.setupFlow` is the new onboarding order.
  `DebugDestination` covers sub-states. `PlannedScreen.swift` backs placeholders.
- Copy files, each marked for review: `ClinicalCopy`, `EducationCopy`,
  `InteractionCopy`, `AnchorCopy`, `MedicationCatalog`.

### Engines (`SmartCap/Engines/`) — pure, unit-tested
- `ScheduleEngine`: anchor → expected time → window and ladder steps. (The learned reminder time was removed; see `REMOVED_FEATURES.md`.)
- `SpotEngine`: best bottle spot from routine, pins and space.
- `RoutineCoordinator`: the one place that recomputes when the plan changes.
- `SupportRules`: treatment phase, mood entries, support tiers (needs clinician review).

### Shared (`Shared/`) — app + widget
- `DoseState` / `DoseStore`: today's dose, phase, proximity, history, cap settings.
- `DoseActivity`: Live Activity attributes, centre and lock-screen intents.
- `ScheduleModel`: `DoseTimeOfDay`, `ClockTime`, `ScheduleAnchor`, `DoseSchedule`.

### Services (`SmartCap/Services/`)
`CapService` (mock), `ScanService` (now only supplies the premade home model),
`SpaceStore` (JSON in Application Support),
`EventLog` (plus the touch heatmap: `Debug/TapRecorder`, `HeatmapExport`, `HeatmapViewer.html`, and the study runner: `Debug/StudyRunner`, `StudyOverlay`; see `TESTING.md`), `Haptics`, `TonePlayer`, `DoseNotifications`,
`BottleNotificationService`, `LocationService` (faked), `LabelParser`,
**`TestMode`** (on by default; blocks real calls/texts to 988, 741741, 911,
contacts and prescriber).

### 3D (`SmartCap/Space/`)
SceneKit: `SpaceSceneBuilder` and `ScanMiniSpaceView` (the space-type setup
screen's miniature), `OrthoCamera` (also `SurfacePoint`, used by the spot
engine). The editor, AR and the Settings 3D cap are gone.

### Style (`SmartCap/Style/`)
**Design system v3 (December 12, 2026, see `DESIGN_SYSTEM_V3_PLAN.md`):** the
package keeps its `Achoo…` names but holds the user's Figma system: off-white
page, white rounded cards, one purple, Inter, radii by role, a purple button
with a pressable edge. (It replaced the Polestar-style system of December 10.)
**Shared parts (December 17, 2026):** 61 reusable views that lived inside
screen files (`MoodTile`, `SymptomChip`, `WeekStrip`, `HomeStatusBlock`,
`SettingsRow`, `ChoiceRow`, `LogRow`…) were moved, unchanged, into
`Style/Parts/` (`HomeComponents`, `MoodComponents`, `SetupComponents`,
`SettingsComponents`, `RefillComponents`, `BottleComponents`), so the screens and the
sketch lab (`../sketch-lab`) share one copy. Five private helpers they use
(`NotchedCircle`, `DiagonalLine`, `DashedLine`, `CardFrameKey`, `medicationFrameKey`)
lost their `private`. The lab reads `Style/` to build its component list.
The app shell is `MainTabScreen` (`Screens/Home/HomeTiles.swift`): icon-only
tabs for Today (`HomeScreen`: week strip, `HomeStatusBlock`, four `HomeTile`s),
Journal (`JournalScreen`, summary words in `Model/JournalCopy.swift`) and
Settings (`SettingsHomeScreen`; its pages are `SettingsPageView`, which Home's Nudge tile
also pushes). The old four-row Settings and the Help tab were
removed December 14, 2026, and so was the bottle's Control screen (REMOVED_FEATURES.md). The crisis lines (988, 741741, 911) and support tier 3 were removed the same day;
the low-mood endings went too: every check-in now ends on the "Mood logged" screen (`SupportScreen.swift`; see REMOVED_FEATURES.md).
The trusted contact is only for missed doses.
Icons are Hairline line icons (MIT) in `Assets.xcassets/Icons`, used through
`HL` (`Style/Icons.swift`); add more by generating SVGs from the registry item
`@hairline/icons`. The check-in (`Screens/Mood/MoodCheckIn.swift`) is one screen. Symptoms are
followed from the day they're ticked until the person says they're gone: rules in
`Engines/SymptomTracker.swift`, the "Still noticing?" pop-up in `Screens/Mood/StillNoticingSheet.swift`.
The bottle's screens (Control, Find my bottle, Not taken yet, Confirmation)
live in `Screens/Bottle/BottleScreens.swift` and are pushed from Home's tiles.

Achoo tokens via `BrandColor`, `BrandType`, `BrandSpace`; `DS` maps brief token
names to Achoo. Shared components: `PrimaryButton`, `SelectableRow`,
`ChoiceCard`, `EditPill`, `RoutineIconTile`, `ArtSlot`/`ArtPanel` (named image
slots — the user supplies all artwork; never draw illustrations).

## The user journey (current)

```text
Welcome
 → scan intro (or type the name / label scan) → type → strength → review
 → refills (method → pharmacies) → routine list (+ add-routine sheet, 2 steps)
 → add cap (press / connect / connected) → screw-on → cap tutorial
 → "Go to Home" (the spot is saved from the routine's room suggestion) → Home
Home: week strip, compact dose card → dose module sheet, check-in, Settings
Mood: check-in (symptom sliders) → "Still noticing?" pop-up → "Mood logged"; Journal, week so far
```

Legacy routes still exist and are partly reachable from the debug menu:
`pairing`, `medication`, `timing`, `routine` (older onboarding, ending on Home, using
`RoutineItem` and `RoomKind`). The new onboarding uses `RoutineEntry` and
`SpaceRoom` ids. Both models coexist; `syncDose()`/`commitSetup()` bridge them.

## Testing and tools

- Build: `xcodegen generate` after adding files; then `xcodebuild` (see `TESTING.md`).
- Launch args (DEBUG or `-prototypeControls YES`): `-jumpTo <route|destination>`,
  `-prefill apartment|dorm`,
  `-capStep P1…P7`, `-homeState …`, `-ladderSpeed 60 -anchorSoon YES`, and more.
- Presenting: `-gameLink 5173` lets the Afterlight game (its dev server's port) drive
  Find my bottle (`Services/GameLink.swift`).
- Sketch lab: `-labRender 8765` replaces the whole app with `Debug/SketchLab/LabCanvas`,
  which draws layout specs from `../sketch-lab` with the real Style components.
  `LabFactory.generated.swift` is written by `sketch-lab/tools/gen_swift_factory.py`
  (don't edit it; rerun the generator after changing a component's inputs).
  Sample models for it are in `LabSamples.swift`.
- State controller: right-edge "Controls" tab or three-finger double-tap.
- Sim note: iPhone 17 Pro (402×874) matches Figma frames; avoid `smartcap://`
  URLs in the iPhone 13 mini simulator; the user's phone is a 13 mini (no LiDAR).

## Design source

Figma file `t8iDP4U3ZD4GYikvq4ebLE`: onboarding section `112:10440`,
AR/LiDAR section `121:6393`. Only the desktop Figma MCP works, and
`get_design_context` is blocked until a project folder is added under
Dev Mode → MCP → Allowed directories; the four cap/welcome photos are 1x stand-ins.

## Open threads (December 10, 2026)

- Full-resolution images from Figma.
- Figma note: confirm the pill count was read correctly (not done).
- Team ID for device signing and the Time Sensitive Notifications capability.
- `AUDIT.md` gaps: motion loops, maquette look (its AR and editor items no longer apply).
- Nothing from the Figma pass is committed; `AGENT_HANDOFF.md`/`TESTING.md` not updated for it.
