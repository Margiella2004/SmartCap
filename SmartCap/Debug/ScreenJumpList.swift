import SwiftUI

/// Every screen in the brief, searchable: the ones that are built, and the
/// placeholders for the ones that aren't yet.
struct ScreenJumpList: View {
    @Environment(OnboardingModel.self) private var model
    @State private var query = ""

    var body: some View {
        List {
            let built = DebugDestination.allCases.filter { matches($0.label) }
            if !built.isEmpty {
                Section {
                    ForEach(built) { destination in
                        Button(destination.label) { model.jump(to: destination) }
                    }
                } header: {
                    Text("Built").textCase(nil)
                }
            }

            let finished = PlannedScreen.all.filter { $0.isBuilt && matches($0) }
            if !finished.isEmpty {
                Section {
                    ForEach(finished, id: \.route) { screen in
                        Button("\(screen.code) · \(screen.title)") { model.jump(toPlanned: screen.route) }
                    }
                } header: {
                    Text("Built · new onboarding").textCase(nil)
                }
            }

            if query.isEmpty || matches("pairing cap fit tutorial") {
                Section {
                    ForEach(CapStep.allCases, id: \.self) { step in
                        Button("\(step.code) · Add your cap") { model.jump(toCapStep: step) }
                    }
                    ForEach(FitStep.allCases, id: \.self) { step in
                        Button("\(step.code) · Screw on") { model.jump(toFitStep: step) }
                    }
                    ForEach(0..<4, id: \.self) { step in
                        Button("§10 · Cap tutorial \(step + 1)") { model.jump(toTutorialStep: step) }
                    }
                } header: {
                    Text("Cap setup states").textCase(nil)
                }
            }
            if query.isEmpty || matches("scan ar room dose ghost rooms") {
                Section {
                    Button("H3b · Room scanned") { model.debugScanStage(.confirm(.kitchen)) }
                    Button("H3c · Place your routine") { model.debugScanStage(.arRoutine(.kitchen)) }
                    Button("H3e · Your dose in AR") { model.debugScanStage(.arDose(.kitchen)) }
                    Button("H3d · Rooms list") { model.debugRoomsList() }
                } header: {
                    Text("Scan stages").textCase(nil)
                }
            }
            if query.isEmpty || matches("home state") {
                Section {
                    ForEach(OnboardingModel.HomeState.allCases) { state in
                        Button(state.label) { model.debugHome(state) }
                    }
                } header: {
                    Text("Home states").textCase(nil)
                }
            }
            if query.isEmpty || matches("mood tier support help") {
                Section {
                    ForEach(SupportTier.allCases, id: \.self) { tier in
                        Button("Check-in ending on tier \(tier.rawValue)") {
                            model.ensureSampleSetup()
                            model.path = [.home]
                            model.forcedTier = tier
                            model.isDebugMenuPresented = false
                            model.openCheckIn(source: "debug", help: tier == .needsHelpNow)
                        }
                    }
                } header: {
                    Text("Support tiers").textCase(nil)
                }
            }

            ForEach(PlannedScreen.Area.allCases, id: \.self) { area in
                let screens = PlannedScreen.all.filter { $0.area == area && !$0.isBuilt && matches($0) }
                if !screens.isEmpty {
                    Section {
                        ForEach(screens, id: \.route) { screen in
                            Button { model.jump(toPlanned: screen.route) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(screen.code) · \(screen.title)")
                                    Text(subtitle(screen))
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } header: {
                        Text("\(area.rawValue) · not built yet").textCase(nil)
                    }
                }
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search screens")
        .navigationTitle("Jump to a screen")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func subtitle(_ screen: PlannedScreen) -> String {
        let states = screen.states.isEmpty ? "" : " · " + screen.states.joined(separator: ", ")
        return "Milestone \(screen.milestone)\(states)"
    }

    private func matches(_ text: String) -> Bool {
        query.isEmpty || text.localizedCaseInsensitiveContains(query)
    }

    private func matches(_ screen: PlannedScreen) -> Bool {
        matches(screen.title) || matches(screen.code) || screen.states.contains { matches($0) }
    }
}

extension OnboardingModel {
    /// Opens a placeholder, with the placeholders before it on the back stack.
    func jump(toPlanned route: Route) {
        isDebugMenuPresented = false
        isScanPresented = false
        log.record("debug_jump", ["to": route.rawValue])
        // Screens that live after setup open over Home, with the sample person.
        let area = route.catalogued?.area
        if area == .home || area == .mood || area == .education || route == .fixModel || route == .putItThere {
            ensureSampleSetup()
            path = [.home, route]
            return
        }
        path = Route.trail(to: route)
    }

    /// Between participants: back to first launch, under the next participant ID.
    func resetEverything() {
        reset()
        log.nextParticipant()
    }
}
