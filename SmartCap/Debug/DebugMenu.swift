import SwiftUI

/// Testing tools, opened with a three-finger double-tap anywhere.
struct DebugMenu: View {
    @Environment(OnboardingModel.self) private var model
    @State private var eventCount = 0
    @State private var notificationStatus: String?
    @State private var showsCheckIn = false

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            List {
                Section("Mood check-in") {
                    Button("Open check-in") { showsCheckIn = true }
                }
                Section {
                    ForEach(PrototypeScenario.allCases) { scenario in
                        Button(scenario.title) { model.selectPrototypeScenario(scenario) }
                    }
                } header: {
                    header("Bottle scenarios")
                } footer: {
                    Text("Loads a repeatable scenario in memory. Dose and refill actions can save this test data. Ready to take resets the demo count to 30. Power + volume down is reserved by iOS; use Controls or a three-finger double-tap.")
                }
                Section {
                    Button("Reset onboarding") {
                        model.reset()
                        model.isDebugMenuPresented = false
                    }
                    Button("Load the seed routine") { model.loadSeedRoutine() }
                    Button("Load an alternative routine") { model.loadAlternativeRoutine() }
                } header: {
                    header("Session")
                } footer: {
                    Text("The alternative routine puts the dose right after brushing teeth, to test the recommendation fallbacks.")
                }

                Section {
                    Picker("Cap", selection: $model.debug.capBehaviour) {
                        ForEach(CapBehaviour.allCases) { behaviour in
                            Text(behaviour.label).tag(behaviour)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Cap behaviour")
                } header: {
                    header("Cap")
                } footer: {
                    Text("Applies to both pairing and Home bottle unlock.")
                }

                Section {
                    Button("Simulate bottle tap") {
                        model.isDebugMenuPresented = false
                        if model.currentRoute != .home {
                            model.jump(to: .home)
                        }
                        model.triggerBottleTap(source: "debug_menu")
                    }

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
                    header("Bottle & notifications")
                } footer: {
                    if let notificationStatus {
                        Text(notificationStatus)
                    } else {
                        Text("Simulates tapping your phone to the cap from outside the app.")
                    }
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
                } header: {
                    header("Scan")
                } footer: {
                    Text(ScanSensorMonitor.isAvailable
                        ? "When motion is required, panning the phone advances the scan. \"Scan paused\" is available while scanning."
                        : "\"Scan paused\" is available while the scan is on screen.")
                }

                Section {
                    Toggle("Show snap radii", isOn: $model.debug.showSnapRadii)
                    Toggle("Haptics", isOn: $model.debug.hapticsEnabled)
                } header: {
                    header("Interaction")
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
                    Text("\(eventCount) events recorded.")
                }

                Section {
                    ForEach(DebugDestination.allCases) { destination in
                        Button(destination.label) { model.jump(to: destination) }
                    }
                } header: {
                    header("Jump to a screen")
                }

                Section {
                    NavigationLink("Style samples") { StyleSamples() }
                } header: {
                    header("Style")
                }
            }
            .navigationTitle("State controller")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { model.isDebugMenuPresented = false }
                }
            }
            .onAppear { eventCount = model.log.events.count }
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
