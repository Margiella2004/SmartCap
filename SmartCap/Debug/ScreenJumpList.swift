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

            ForEach(PlannedScreen.Area.allCases, id: \.self) { area in
                let screens = PlannedScreen.all.filter { $0.area == area && matches($0) }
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
        path = Route.trail(to: route)
    }

    /// Between participants: back to first launch, under the next participant ID.
    func resetEverything() {
        reset()
        log.nextParticipant()
    }
}
