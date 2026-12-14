import AchooDesignSystem
import SwiftUI

/// Testing tools, opened with a three-finger double-tap anywhere.
struct DebugMenu: View {
    @Environment(OnboardingModel.self) private var model
    @State private var eventCount = 0
    @State private var notificationStatus: String?
    @State private var showsCheckIn = false
    @State private var showsGallery = false
    @State private var participant = ""
    @State private var testMode = true
    @State private var confirmsResetEverything = false
    @State private var confirmsTestModeOff = false
    @State private var recordsTaps = TapRecorder.isOn
    @State private var heatmapURL: URL?
    @State private var heatmapError: String?

    /// Turning test mode off asks first; turning it on is immediate.
    private var testModeBinding: Binding<Bool> {
        Binding(
            get: { testMode },
            set: { on in
                if on {
                    TestMode.isOn = true
                    testMode = true
                    model.log.record("test_mode", ["on": "true"])
                } else {
                    confirmsTestModeOff = true
                }
            }
        )
    }

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        AppMapScreen()
                    } label: {
                        Label("App map", systemImage: "map")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityIdentifier("debug.appMap")
                    Button {
                        showsGallery = true
                    } label: {
                        Label("State gallery", systemImage: "square.grid.2x2")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityIdentifier("debug.stateGallery")
                    .fullScreenCover(isPresented: $showsGallery) {
                        StateGalleryScreen { showsGallery = false }
                            .environment(model)
                            .preferredColorScheme(.light)
                    }
                    NavigationLink("Jump to a screen") { ScreenJumpList() }
                    LabeledContent("Participant") {
                        TextField("P01", text: $participant)
                            .multilineTextAlignment(.trailing)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .onSubmit { model.log.participantID = participant }
                    }
                    Button("Reset onboarding") {
                        model.reset()
                        model.isDebugMenuPresented = false
                    }
                    Button("Reset today") { model.resetToday() }
                    Button("Reset everything") { confirmsResetEverything = true }
                    Menu("Load profile") {
                        ForEach(OnboardingModel.Profile.allCases) { profile in
                            Button(profile.label) { model.loadProfile(profile) }
                        }
                    }
                    Toggle("Slow animations ×4", isOn: $model.debug.slowAnimations)
                    Toggle("Reduce Motion preview", isOn: $model.debug.previewReduceMotion)
                    Toggle("Haptics", isOn: $model.debug.hapticsEnabled)
                    Toggle("Test mode", isOn: testModeBinding)
                } header: {
                    header("General")
                } footer: {
                    Text("Reset everything returns to first launch and starts the next participant. While test mode is on, no real call or text can be placed.")
                }

                Section {
                    NavigationLink("Run a study") { StudySetupScreen() }
                        .accessibilityIdentifier("debug.runStudy")
                } header: {
                    header("User testing")
                } footer: {
                    Text("Pick a participant and tasks. The phone reads each task to them; you mark it from the task tab.")
                }

                Section {
                    Button("Open check-in") {
                        model.isDebugMenuPresented = false
                        model.openCheckIn(source: "debug")
                    }
                } header: {
                    header("Mood and education")
                }

                Section {
                    Toggle("Fake label scan", isOn: $model.debug.fakeLabelScan)
                    Menu("Prefill a profile") {
                        Button("Apartment, morning") { model.prefillSetup(dorm: false) }
                        Button("Dorm, night") { model.prefillSetup(dorm: true) }
                    }
                    Menu("Set the start date") {
                        Button("Today") { model.setStartDate(daysAgo: 0) }
                        Button("2 weeks ago") { model.setStartDate(daysAgo: 14) }
                        Button("5 weeks ago") { model.setStartDate(daysAgo: 35) }
                        Button("3 months ago") { model.setStartDate(daysAgo: 90) }
                    }
                    Button("Add a dose change today") { model.debugAddDoseChange() }
                    Button("Load the seed routine") { model.loadSeedRoutine() }
                    Button("Load an alternative routine") { model.loadAlternativeRoutine() }
                    Picker("Cap", selection: $model.debug.capBehaviour) {
                        ForEach(CapBehaviour.allCases) { behaviour in
                            Text(behaviour.label).tag(behaviour)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Cap behaviour")
                } header: {
                    header("Medication and onboarding")
                } footer: {
                    Text("The alternative routine puts the dose right after brushing teeth, to test the recommendation fallbacks. The cap setting applies to pairing.")
                }

                Section {
                    Picker("Scan speed", selection: $model.debug.scanSpeed) {
                        Text("×1").tag(1.0)
                        Text("×3").tag(3.0)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Scan speed")

                    Toggle("Require phone motion", isOn: $model.debug.requireScanMotion)
                        .disabled(!ScanSensorMonitor.isAvailable)

                    Toggle("Simulate camera denied", isOn: $model.debug.simulateCameraDenied)

                    Button("Trigger \"Scan paused\"") {
                        model.isDebugMenuPresented = false
                        model.pauseScan()
                    }
                    .disabled(!model.isScanPresented || model.scan.isFinished)

                    Toggle("Show snap radii", isOn: $model.debug.showSnapRadii)
                    Button("Load the flagged-surface routine") { model.loadProfile(.flaggedAnchor) }
                    Button("Show \"Your routine changed\" card") {
                        model.ensureSampleSetup()
                        model.setup.spotNeedsCheck = true
                        model.setup.setupCompletedAt = Calendar.current.date(byAdding: .day, value: -10, to: Date())
                        model.isDebugMenuPresented = false
                        model.path = [.home]
                    }
                } header: {
                    header("Scan, AR and editor")
                } footer: {
                    Text(ScanSensorMonitor.isAvailable
                        ? "When motion is required, panning the phone advances the scan. \"Scan paused\" is available while scanning."
                        : "\"Scan paused\" is available while the scan is on screen.")
                }

                MasterDebugSections()

                DoseDebugSections()

                Section {
                    Button("Send tap notification (4s)") {
                        Task {
                            let result = await BottleNotificationService.shared.scheduleSimulatedTap(
                                medicationName: model.medication?.name
                            )
                            switch result {
                            case .scheduled(let seconds):
                                notificationStatus = "Scheduled (\(seconds)s) — lock your phone or go Home to tap the banner."
                            case .denied:
                                notificationStatus = "Notifications are turned off for this app in Settings."
                            case .failed:
                                notificationStatus = "Could not schedule the test notification."
                            }
                        }
                    }
                } header: {
                    header("Notifications")
                } footer: {
                    if let notificationStatus {
                        Text(notificationStatus)
                    } else {
                        Text("Simulates tapping your phone to the cap from outside the app.")
                    }
                }

                Section {
                    ShareLink(item: model.log.fileURL) {
                        Text("Export the event log")
                    }
                    Button("Clear the event log") {
                        model.log.clear()
                        TapRecorder.shared.clearScreens()
                        eventCount = 0
                    }
                } header: {
                    header("Event log")
                } footer: {
                    Text("\(eventCount) events recorded, one JSON object per line, each with the participant ID. Clearing also deletes the heatmap screenshots.")
                }

                Section {
                    Toggle("Record touches", isOn: $recordsTaps)
                        .onChange(of: recordsTaps) { _, on in
                            TapRecorder.isOn = on
                            model.log.record("tap_recording", ["on": on ? "true" : "false"])
                        }
                    Button("Export the heatmap") {
                        do {
                            heatmapURL = try HeatmapExport.make(log: model.log)
                            heatmapError = nil
                        } catch {
                            heatmapError = "The heatmap viewer is missing from the app bundle."
                        }
                    }
                    .accessibilityIdentifier("debug.exportHeatmap")
                } header: {
                    header("Heatmap")
                } footer: {
                    Text(heatmapError ?? "Every touch is logged with its screen, and each screen is photographed the first time it's touched. The export is one web page: open it on a Mac in any browser.")
                }

                Section {
                    NavigationLink("Style samples") { StyleSamples() }
                } header: {
                    header("Style")
                }
            }
            .alert("Reset everything?", isPresented: $confirmsResetEverything) {
                Button("Reset", role: .destructive) {
                    model.resetEverything()
                    participant = model.log.participantID
                    model.isDebugMenuPresented = false
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This erases this participant's setup and history, and starts the next participant. The event log is kept.")
            }
            .alert("Turn off test mode?", isPresented: $confirmsTestModeOff) {
                Button("Turn off", role: .destructive) {
                    TestMode.isOn = false
                    testMode = false
                    model.log.record("test_mode", ["on": "false"])
                }
                Button("Keep it on", role: .cancel) {}
            } message: {
                Text("With test mode off, support buttons place real calls and texts, including to 988 and 911.")
            }
            .navigationTitle("State controller")
            // After "Capture every screen", the menu reopens on the map.
            .navigationDestination(isPresented: $model.showsAppMapOnOpen) { AppMapScreen() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { model.isDebugMenuPresented = false }
                }
            }
            .onAppear {
                eventCount = model.log.events.count
                participant = model.log.participantID
                testMode = TestMode.isOn
            }
            .onChange(of: participant) { _, value in
                if !value.isEmpty { model.log.participantID = value }
            }
        }
        .tint(.black)
        .preferredColorScheme(.light)
        .sheet(item: $heatmapURL) { url in
            ShareSheet(items: [url]).ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showsCheckIn) {
            CheckInScreen(source: "debug")
                .environment(model)
        }
    }

    private func header(_ title: String) -> some View {
        Text(title).textCase(nil)
    }
}

/// Every piece of the style system on one page, light and inverted.
struct StyleSamples: View {
    @State private var selection = "Morning"
    @State private var checked = "Sertraline (Zoloft)"
    @State private var progress = 0.5

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                samples.inverted(false)
                samples.inverted(true)
            }
        }
        .navigationTitle("Style samples")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var samples: some View {
        SamplePage(selection: $selection, checked: $checked, progress: $progress)
    }

    private struct SamplePage: View {
        @Environment(\.palette) private var palette
        @Binding var selection: String
        @Binding var checked: String
        @Binding var progress: Double

        var body: some View {
            VStack(alignment: .leading, spacing: 20) {
                ProgressLine(value: progress)

                Text("A large light title")
                    .font(.screenTitle)
                Text("Body copy in regular weight, left-aligned, with generous space around it.")
                HelperText("Grey helper text for secondary information.")

                VStack(spacing: Metrics.rowSpacing) {
                    ForEach(["Morning", "Evening"], id: \.self) { option in
                        SelectableRow(title: option, isSelected: selection == option) {
                            selection = option
                            Haptics.play(.select)
                        }
                    }
                }

                VStack(spacing: 0) {
                    ForEach(["Sertraline (Zoloft)", "Escitalopram (Lexapro)"], id: \.self) { option in
                        CheckRow(title: option, isSelected: checked == option) { checked = option }
                    }
                }

                HStack(spacing: 8) {
                    TagChip(title: "Coffee")
                    TagChip(title: "Your dose", systemImage: "pills", isInverted: true)
                }

                FlowLayout(spacing: 8) {
                    ForEach(["Work", "Sleep", "Family"], id: \.self) { chip in
                        ChoiceChip(title: chip, isSelected: chip == "Sleep") {}
                    }
                }

                GroupedCard {
                    GroupedRow(title: "Medication", value: "Sertraline 50 mg")
                    GroupedRow(title: "Reminder", value: "After coffee", showsDivider: false)
                }

                DashedCard(action: {}) {
                    Text("Add new routine").achooTypography(BrandType.fieldValue)
                }

                Card(isEmphasised: true) {
                    Text("Scan your space").font(.rowTitle)
                    HelperText("An emphasised card has a black outline.")
                }
                Card {
                    Text("Your cap").font(.rowTitle)
                    HelperText("30 pills · Connected")
                }

                HStack(spacing: 12) {
                    Button { progress = max(0, progress - 0.25) } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .buttonStyle(RoundIconButtonStyle())
                    .accessibilityLabel("Decrease progress")

                    Button { progress = min(1, progress + 0.25) } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(RoundIconButtonStyle())
                    .accessibilityLabel("Increase progress")
                }

                PrimaryButton("Primary action") {}
                PrimaryButton("Disabled action") {}
                    .disabled(true)
                LinkButton("A secondary link") {}
                    .frame(maxWidth: .infinity)
            }
            .padding(Metrics.margin)
            .foregroundStyle(palette.ink)
            .background(palette.paper)
        }
    }
}
