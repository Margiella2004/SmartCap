# SmartCap

SmartCap is an iPhone prototype for setting up a medication routine, choosing where to keep a bottle, and checking in after a dose. You can try the full demo in Xcode’s iPhone Simulator using sample data. A physical iPhone is useful for testing the camera, motion coaching, and haptics.

Download the project from GitHub, open `SmartCap.xcodeproj` on a Mac, choose an iPhone Simulator, and press **⌘R**. Once it opens, tap **Controls → Ready to take · paired cap** for the short daily-dose demo.

- [Get the project](#1-get-the-project)
- [Run in Xcode](#2-run-in-xcode)
- [Ask an AI agent for help](#3-ask-an-ai-agent-for-help)
- [Try the prototype](#4-try-the-prototype)
- [Run on a physical iPhone](#5-run-on-a-physical-iphone)
- [Troubleshoot setup](#6-troubleshoot-setup)
- [Build and test from Terminal](#7-build-and-test-from-terminal)
- [Find your way around the project](#8-find-your-way-around-the-project)

## 1. Get the project

You need a Mac that can run full Xcode and an installed iOS Simulator runtime. SmartCap targets iOS 18 or later and uses Swift 6. Open Xcode once after installation so it can finish setup and install an iOS runtime. XcodeGen is optional and only needed to regenerate the project or run the separate mood UI test suite. [Apple’s Xcode run guide](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)

The repository is public, so you can view the files and download a copy without signing in. [Open SmartCap on GitHub](https://github.com/Margiella2004/SmartCap)

### Option A · Download a ZIP

1. On the repository page, click the green **Code** button and choose **Download ZIP**.
2. In Finder, double-click the downloaded ZIP. Open the extracted folder, usually `SmartCap-main`.
3. Look for `README.md` and `SmartCap.xcodeproj` alongside the `SmartCap/` source folder. This outer folder is the project root. Open this folder in your AI agent if you’re using one.

### Option B · Clone with Git

Use this if you want to pull later updates or work with the project’s Git history. Run these commands from the folder where you want the checkout. Authenticate with your own GitHub account if prompted. [GitHub’s cloning guide](https://docs.github.com/en/repositories/creating-and-managing-repositories/cloning-a-repository)

```sh
git clone https://github.com/Margiella2004/SmartCap.git
cd SmartCap
open SmartCap.xcodeproj
```

If you already use the authenticated GitHub CLI, `gh repo clone Margiella2004/SmartCap` also works. A ZIP download can be opened and built immediately. To update a ZIP copy, download the latest ZIP and extract it to a new folder.

## 2. Run in Xcode

1. Double-click **SmartCap.xcodeproj** in Finder if it isn’t already open.
2. In the Xcode toolbar, select **SmartCap** as the scheme. In the device menu next to it, choose an **iPhone Simulator** such as **iPhone 16**. The exact devices depend on the runtime you installed.
3. If there are no iPhone simulators in the device menu, install an iOS runtime in **Xcode → Settings → Components** (called **Platforms** in some versions). Open **Window → Devices and Simulators → Simulators** to check which devices are available.
4. Press **⌘R** or click **▶ Run**. The first launch can take a little while as the simulator boots and the app compiles.
5. On a fresh install, look for **Let’s set up your cap**. If SmartCap has been used before, it may resume at Home with saved prototype data.

A simulator run uses the included Xcode project and requires no Apple development team, backend, API key, or smart-cap hardware. For a simulator walkthrough, use the sample medication and leave the default test pill count in place. [Apple’s Xcode run guide](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)

## 3. Ask an AI agent for help

Open the extracted or cloned **project root** in an AI coding agent that can use Terminal **on your Mac**. An agent running on a remote Linux machine can read and explain the repository. Building and running in Xcode requires macOS with full Xcode installed.

Copy this prompt into your agent after opening the project folder:

```text
Help me set up and try this SmartCap iPhone prototype. I’m reviewing the app.
Read README.md and use the included SmartCap.xcodeproj. Start with the iPhone
Simulator. Check that you’re in the folder containing SmartCap.xcodeproj,
verify which Xcode and iOS runtimes are available, and try an unsigned
simulator build of the SmartCap scheme. If you can run the app locally,
launch it and confirm that its screen appears.

If I need to do something in Xcode or GitHub, tell me exactly what to click and
wait for me at that step. Let me handle sign-in, Apple account choices, and any
system prompts. Keep project files and Git history untouched during setup.
Report separately whether the app built, whether it launched, and what you
observed. Then walk me through the daily-dose and mood check-in demo in the README.
```

If something breaks, send the agent the **first actual error** from Xcode’s report navigator or the Terminal build output, the action you just took, and the selected device. For example, “I pressed Run with iPhone 16 Simulator selected, and Xcode says it cannot find a destination.” Also say whether you cloned the repo or downloaded a ZIP. If it is a clone, `git rev-parse --short HEAD` identifies the version you’re reviewing.

## 4. Try the prototype

### Short demo · Daily dose and mood check-in

1. Tap **Controls** in the app. Choose **Ready to take · paired cap** under **Bottle scenarios**. This opens Home with a test cap, 30 pills, and no dose taken today.
2. Touch and hold the bottle card for about a second. On a simulator, click and hold with your mouse or trackpad. The app shows a simulated unlock sequence. You can also use **Controls → Simulate bottle tap**.
3. Tap **I took it**. The app records a demo dose, reduces the count from 30 to 29, and opens the mood check-in.
4. Try **Save check-in** before picking a mood. The screen prompts you to select a face. Pick a face and try the **None**, **Mild**, and **Strong** options for the three symptoms.
5. Tap **Save check-in** again to see the preview notice. The current milestone supports selection and validation. Saving entries, editing a saved entry, and the medication timeline are planned for later milestones.
6. Close the check-in. Home shows the recorded dose and offers **Check in with your mood** and **Undo today’s dose**. Repeating the bottle interaction on the same day should keep the pill count at 29 until you undo the dose or reload the demo scenario.

To see just the mood screen, choose **Controls → Open check-in**. Use a physical iPhone if you want to feel the selection haptics.

### Full demo · Setup, room scan, and bottle placement

1. From the welcome screen, tap **Begin setup**. If you’ve used the prototype before and want a clean run, open **Controls → Reset onboarding**. That action clears the app’s saved onboarding state.
2. Tap **Connect** on the pairing screen. Wait for the simulated cap to connect, then continue. The prototype supplies test battery and pill counts.
3. Choose a sample medication, review the pill count, and pick a dose time. On the routine screen, set the order of your daily activities and use each activity’s room menu to change where it happens.
4. Choose **Scan your space** to walk through a simulated room scan. Follow the preparation screens and tap **Start scanning**. On the simulator, wait for the progress to advance. Follow **Done with this room** and **Next: [room]** as they appear. On a phone, allow camera access and pan slowly when prompted.
5. On **Your space is ready**, continue to the list of bottle spots. Select the **Best spot** or a row under **Other spots**, then tap **Use this spot**. Use **Place it in the 3D space** to choose a surface directly on the model. Tap a routine tag in the 3D overview to see the room’s activities.
6. Follow the placement instructions to reach Home. To try the shorter onboarding path, choose **Skip the scan** in step 4 and save the room suggestion.

The camera and motion feedback come from the phone during a physical device run. The resulting apartment and bottle hardware behavior are simulated for this prototype. The simulator lets you review the flow with the same premade apartment and timed progress. App state is stored locally, and test events can be exported manually from **Controls**.

## 5. Run on a physical iPhone

Use the simulator first if you’re reviewing the screens. Use a phone to review the camera preview, motion coaching, or haptics. You’ll need an iPhone running iOS 18 or later and your own Apple Account recognized by Xcode. [Apple’s device run guide](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)

1. Connect the iPhone to the Mac with a data cable, unlock it, and tap **Trust** on the phone if asked. Wait for Xcode to recognize it.
2. Sign in under **Xcode → Settings → Accounts** or **Apple Accounts**, depending on your version.
3. In Xcode’s project navigator, select the blue **SmartCap** project and then **SmartCap** under **Targets**.
4. Open **Signing & Capabilities**. Keep **Automatically manage signing** enabled and choose **your own team or Personal Team** in the **Team** menu. If your team can’t register `design.prototype.smartcap`, change the app’s bundle identifier in your local copy to a unique one your team controls.
5. If Xcode asks for Developer Mode, go to **Settings → Privacy & Security → Developer Mode** on the iPhone, enable it, and follow the restart and confirmation prompts. [Apple’s Developer Mode instructions](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
6. Select the phone in the Xcode run destination menu and press **⌘R**. Open the scan flow and allow camera access when iOS asks.

Keep your local team and bundle identifier changes in your review copy. GitHub access lets you download the project. Signing the app on a physical iPhone uses your Apple development team.

## 6. Troubleshoot setup

| What you see | What to check |
| --- | --- |
| GitHub returns 404 or Git says “Repository not found” | Open the [SmartCap repository](https://github.com/Margiella2004/SmartCap) and use its **Code** menu to copy the current download or clone address. |
| “SmartCap.xcodeproj does not exist” | Check `pwd` and `ls`. Open the outer project folder that contains both `README.md` and `SmartCap.xcodeproj`. |
| “Tool ‘xcodebuild’ requires Xcode” | Open the full Xcode app. If multiple copies are installed, pick one in **Xcode → Settings → Locations → Command Line Tools** and retry `xcodebuild -version`. |
| Xcode asks to finish installation or accept a license | Open Xcode and finish its first-launch setup. Then retry the build. |
| No iPhone simulators appear, or the selected destination is unavailable | Install an iOS runtime from Xcode’s settings and select a device with that runtime. `xcrun simctl list devices available` shows installed options. |
| “Signing for SmartCap requires a development team” | For a simulator, select a named iPhone **Simulator** in the run menu. For a real phone, choose your team in the app target’s **Signing & Capabilities**. |
| The build succeeds but there’s no app window | Select a named iPhone simulator and press **⌘R** to launch the app. Open Simulator from Xcode’s **Open Developer Tool** menu if you need to bring it forward. |
| The bottle card opens “already taken” | Choose **Controls → Ready to take · paired cap** for a fresh demo, or use **Undo today’s dose** on Home. |
| I can’t find Controls | The included scheme runs Debug. If you switched build configurations, use **Product → Scheme → Edit Scheme → Run → Info → Build Configuration → Debug**. |
| Scan progress is paused or the camera is unavailable | On a phone, check camera permission and follow the motion prompts. In the simulator, wait for the timed scan and check that **Controls → Simulate camera denied** is off. |
| Saving the mood shows a preview message | This is the expected outcome in the current milestone. Try Save before choosing a face to see the validation state. |

## 7. Build and test from Terminal

Run the commands from the project root. They also work in a ZIP copy.

### Check Xcode and compile for iPhone Simulator

```sh
xcodebuild -version
xcodebuild -list -project SmartCap.xcodeproj
xcrun simctl list devices available

xcodebuild -project SmartCap.xcodeproj -scheme SmartCap \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$PWD/build/ReadmeCheck" \
  CODE_SIGNING_ALLOWED=NO build
```

Look for `** BUILD SUCCEEDED **`. This compiles the app. To see the screen, press **⌘R** in Xcode with a named device selected, or use the optional launch steps below.

### Launch from Terminal after a successful build

Set `SIMULATOR_ID` to the UUID shown next to an available iPhone. Boot the selected simulator if it is shut down. Use the bundled identifier below for the project’s default simulator build.

```sh
SIMULATOR_ID='paste-iphone-simulator-uuid-here'
# Run this line only if the simulator is shut down.
xcrun simctl boot "$SIMULATOR_ID"

open -a Simulator
xcrun simctl bootstatus "$SIMULATOR_ID" -b
xcrun simctl install "$SIMULATOR_ID" \
  "$PWD/build/ReadmeCheck/Build/Products/Debug-iphonesimulator/SmartCap.app"
xcrun simctl launch "$SIMULATOR_ID" design.prototype.smartcap
```

With the Debug app running, an agent with local simulator access can use these links to open repeatable states. They are helpful for inspecting a screen without doing all of onboarding first.

```sh
xcrun simctl openurl "$SIMULATOR_ID" 'smartcap://debug'
xcrun simctl openurl "$SIMULATOR_ID" 'smartcap://jump/home'
xcrun simctl openurl "$SIMULATOR_ID" 'smartcap://jump/spotChoose'
```

### Run tests

Use **⌘U** in Xcode to run the tests in the shared SmartCap scheme. From Terminal, replace `SIMULATOR_ID` with the same available simulator identifier as above and run:

```sh
xcodebuild -project SmartCap.xcodeproj -scheme SmartCap \
  -destination "platform=iOS Simulator,id=$SIMULATOR_ID" \
  -derivedDataPath "$PWD/build/ReadmeCheck" \
  CODE_SIGNING_ALLOWED=NO test
```

The mood UI suite is part of the same scheme, so ⌘U and the command above run it too. It exercises the dose-to-check-in transition on Home, form validation, and accessibility text. To run only the fast unit tests, add `-only-testing:SmartCapTests`; for only the UI suite, `-only-testing:SmartCapUITests`.

If you add or remove app source files as a developer, `xcodegen generate` regenerates the shared project from `project.yml`. Regeneration can clear the development team you chose locally, so use the checked-in project for ordinary setup.

[TESTING.md](TESTING.md) lists how to reach every Home, dose, Live Activity and Settings state by hand.

## 8. Find your way around the project

| Path | What’s inside |
| --- | --- |
| `SmartCap.xcodeproj` | Shared Xcode project and scheme. Open this to run the app. |
| `SmartCap/App` and `SmartCap/Model` | App startup, navigation, onboarding state, and recommendations. |
| `SmartCap/Screens` | Setup, room scan, bottle placement, Home and its dose module, Settings, History, and the mood check-in. |
| `SmartCap/Cap3D` | The 3D cap shown in Settings, built in code. |
| `SmartCap/Services` and `SmartCap/Space` | Simulated hardware behavior, local storage and event log, camera and motion integration, and the 3D scene. |
| `Shared` and `SmartCapWidgets` | Dose state, its App Group store and the Live Activity's data and buttons (shared by both targets), and the widget extension that draws the lock screen and Dynamic Island. |
| `SmartCapTests` and `SmartCapUITests` | Unit and flow tests, and the mood check-in UI tests. Both run from the SmartCap scheme. |
| [TESTING.md](TESTING.md) | How to trigger every dose, Live Activity and Settings state. |
| `project.yml` | XcodeGen project definition for developers who need to regenerate the project. |
| `design/figma-export` | Earlier screen captures and 3D references. Some flows have changed since these were captured. |
| [AGENT_HANDOFF.md](AGENT_HANDOFF.md) | Implementation history, prototype controls, and prior verification. When an old note and the app disagree, check the current Swift source. |
