import AchooDesignSystem
import SwiftUI

/// Testing tools, opened with a three-finger double-tap anywhere.
struct DebugMenu: View {
    @Environment(OnboardingModel.self) private var model
    @State private var eventCount = 0
    @State private var notificationStatus: String?
    @State private var showsCheckIn = false
    @State private var participant = ""
    @State private var testMode = true
    @State private var confirmsResetEverything = false
    @State private var confirmsTestModeOff = false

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
                    Button("Reset everything") { confirmsResetEverything = true }
                    Toggle("Haptics", isOn: $model.debug.hapticsEnabled)
                    Toggle("Test mode", isOn: testModeBinding)
                } header: {
                    header("General")
                } footer: {
                    Text("Reset everything returns to first launch and starts the next participant. While test mode is on, no real call or text can be placed.")
                }

                Section {
                    Button("Open check-in") { showsCheckIn = true }
                } header: {
                    header("Mood and education")
                }

                Section {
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
                } header: {
                    header("Scan, AR and editor")
                } footer: {
                    Text(ScanSensorMonitor.isAvailable
                        ? "When motion is required, panning the phone advances the scan. \"Scan paused\" is available while scanning."
                        : "\"Scan paused\" is available while the scan is on screen.")
                }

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
                        eventCount = 0
                    }
                } header: {
                    header("Event log")
                } footer: {
                    Text("\(eventCount) events recorded, one JSON object per line, each with the participant ID.")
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
