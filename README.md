# SmartCap

An iPhone prototype that connects a daily medication routine, a simulated smart
bottle cap, room scanning and bottle placement, and a quick mood check-in.

## Run on a Mac

1. Install Xcode with an iOS simulator runtime. The app targets iOS 18 or later.
2. Download this repository using **Code → Download ZIP**, then unzip it, or clone
   the repository with Git.
3. Open **SmartCap.xcodeproj**.
4. Select the **SmartCap** scheme and an **iPhone Simulator** as the run destination.
5. Click **Run** (▶), or press **⌘R**.

The shared Xcode project is included. No XcodeGen installation, server, API keys,
or physical smart cap is required to try the prototype in the simulator.

To run on your own iPhone, select your phone as the destination. Under the
SmartCap app target's **Signing & Capabilities**, keep automatic signing enabled
and choose **your own development team / Personal Team**. Xcode may also ask you
to use a unique bundle identifier. A connected phone may require Developer Mode.

## What to try

- **Setup:** pair the simulated cap, select a medication and pill count, choose
  dose timing, and arrange a routine and its rooms.
- **Room scanning:** follow the scan instructions, finish each room, then review
  the suggested bottle spot or explore the 3D space to choose another surface.
- **Daily dose:** on Home, touch and hold the bottle card to simulate a cap tap.
  Confirm **I took it** to record the dose and decrease the remaining count once.
- **Mood check-in:** dose confirmation opens the check-in. Choose a mood face
  and None/Mild/Strong symptom severities. Closing it returns to Home, where
  **Check in with your mood** can reopen it.

In a Debug build, tap **Controls** to jump to screens and load repeatable bottle
scenarios. **Ready to take · paired cap** starts a fresh daily-dose demo.
**Open check-in** goes directly to the mood screen. Controls also offer reset,
failure scenarios and event-log export. A three-finger double-tap is another way
to open the controller.

## Prototype boundaries

- Cap pairing/unlocking and scan results are simulated; the apartment is premade,
  not a reconstruction of your actual room. On a phone, the scan uses the real
  camera and motion sensors; the simulator uses its fallback.
- Confirming a dose is a test action, not a live hardware detection.
- The mood check-in currently completes **milestone 1**: selection states,
  haptics, validation and entry points. A valid Save displays a preview notice.
  Persisting mood entries, editing today's saved entry, the saved screen,
  medication timeline and support rules are not implemented yet.
- State and test events stay on the device. The prototype does not use a backend
  or send health data to a service. Event logs can be exported manually.

## Project contents

- `SmartCap/` — SwiftUI app source.
- `SmartCap.xcodeproj/` — shared Xcode project and scheme.
- `SmartCapTests/` — model, flow and rendering tests; run with **⌘U** in Xcode.
- `SmartCapUITests/` — mood interaction checks and an isolated test runner.
- `project.yml` — XcodeGen definition, if you want to regenerate the project.
- `design/figma-export/` — earlier design references and captured 3D states.
  These captures predate some scan/navigation changes; the app source is current.
- `AGENT_HANDOFF.md` — development notes and implementation history.

Build products, DerivedData and per-user Xcode settings are excluded from Git.

## Optional developer commands

Build without device signing:

```sh
xcodebuild -project SmartCap.xcodeproj -scheme SmartCap \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

To regenerate the project after adding source files, install XcodeGen and run
`xcodegen generate`. Regeneration can reset a signing-team choice made in Xcode.

To run the separate mood UI checks with XcodeGen installed:

```sh
python3 SmartCapUITests/run.py --device SIMULATOR_UUID
```

For a physical iPhone, verify camera permissions, motion coaching and haptic feel
on-device; simulator checks cannot establish those hardware behaviors.
