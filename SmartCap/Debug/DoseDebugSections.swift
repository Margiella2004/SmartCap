import SwiftUI

/// The debug menu's controls for today's dose: where the phone is, which phase
/// the dose is in, and everything that can go wrong with it.
struct DoseDebugSections: View {
    @Environment(OnboardingModel.self) private var model

    private var dose: DoseStore { model.dose }

    var body: some View {
        @Bindable var model = model
        let state = dose.state

        Section {
            Picker("Proximity", selection: proximity) {
                Text("Near").tag(DoseState.Proximity.near)
                Text("Same home").tag(DoseState.Proximity.sameHome)
                Text("Out of range").tag(DoseState.Proximity.outOfRange)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Proximity")

            Button("Walk to the bottle") {
                model.isDebugMenuPresented = false
                dose.walkToBottle()
            }
        } header: {
            Text("Proximity").textCase(nil)
        } footer: {
            Text("Applies at once, with no debounce. \"Walk to the bottle\" closes this menu, starts across the home, and arrives after 2 seconds.")
        }

        Section {
            LabeledContent("Now", value: summary(state))
            Button("Next phase") { dose.nextPhase() }
                .disabled(state.phase == .taken)
            ForEach(Self.phases, id: \.self) { phase in
                Button {
                    dose.setPhase(phase)
                } label: {
                    HStack {
                        Text(Self.label(for: phase))
                        Spacer()
                        if state.phase == phase {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } header: {
            Text("Dose phase").textCase(nil)
        } footer: {
            Text("\"Next phase\" steps About to take → Ringing → Cap open → Pill out → Taken.")
        }

        Section {
            Button("Missed") { dose.setPhase(.missed) }
            Button("Away") { dose.setPhase(.away) }
            Toggle("Cap left open", isOn: flag(\.capLeftOpen))
            Toggle("No pill taken", isOn: flag(\.noPillTaken))
            Toggle("Two pills out", isOn: flag(\.twoPillsOut))
            Toggle("Cap not responding", isOn: issue(.notResponding))
            Toggle("Battery low", isOn: issue(.batteryLow))
            Toggle("Disconnect cap", isOn: Binding(
                get: { !dose.state.isCapConnected },
                set: { dose.setCapConnected(!$0) }
            ))
        } header: {
            Text("Triggers").textCase(nil)
        }

        Section {
            Button("Start now") { DoseActivityCenter.shared.start(dose.state) }
            Button("Start in 10 seconds") {
                let dose = dose
                DoseActivityCenter.shared.start({ dose.state }, after: 10)
                model.isDebugMenuPresented = false
            }
            Button("End") { DoseActivityCenter.shared.end() }
        } header: {
            Text("Live Activity").textCase(nil)
        } footer: {
            Text(DoseActivityCenter.shared.isRunning
                ? "Showing on the lock screen."
                : "Not showing. \"Start in 10 seconds\" gives you time to lock the phone.")
        }

        Section {
            Button("Reset today") { dose.resetToday() }
            Button("Seed 3 weeks of history") { dose.seedHistory() }
            Toggle("Slow animations ×4", isOn: $model.debug.slowAnimations)
        } header: {
            Text("Today and history").textCase(nil)
        } footer: {
            Text("\(state.history.count) days in history.")
        }
    }

    private static let phases: [DoseState.Phase] = [
        .upcoming, .aboutToTake, .ringing, .paused, .capOpen, .pillOut, .taken,
    ]

    private static func label(for phase: DoseState.Phase) -> String {
        switch phase {
        case .upcoming: "Upcoming"
        case .aboutToTake: "About to take"
        case .ringing: "Ringing"
        case .paused: "Paused"
        case .capOpen: "Cap open"
        case .pillOut: "Pill out"
        case .taken: "Taken"
        case .missed: "Missed"
        case .away: "Away"
        }
    }

    /// "Ringing · step 1 · 25 left"
    private func summary(_ state: DoseState) -> String {
        "\(Self.label(for: state.phase)) · step \(state.step) · \(state.pillsLeft) left"
    }

    private var proximity: Binding<DoseState.Proximity> {
        Binding(get: { dose.state.proximity }, set: { dose.setProximity($0) })
    }

    private func flag(_ keyPath: WritableKeyPath<DoseState.Flags, Bool>) -> Binding<Bool> {
        Binding(get: { dose.state.flags[keyPath: keyPath] }, set: { dose.setFlag(keyPath, $0) })
    }

    private func issue(_ issue: DoseState.CapIssue) -> Binding<Bool> {
        Binding(
            get: { dose.state.capIssue == issue },
            set: { dose.setCapIssue($0 ? issue : .none) }
        )
    }
}
