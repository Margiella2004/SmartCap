import AchooDesignSystem
import SwiftUI

/// The placeholder for a screen that has a route but isn't built yet: its
/// title, where the brief specifies it, and the states that will share it.
struct PlannedScreenView: View {
    @Environment(OnboardingModel.self) private var model
    let route: Route

    var body: some View {
        let screen = route.planned

        Screen(
            title: screen?.title ?? route.rawValue,
            message: screen.map { "This screen isn't built yet. It arrives in milestone \($0.milestone)." }
        ) {
            if let screen {
                VStack(alignment: .leading, spacing: BrandSpace.small) {
                    GroupedCard {
                        GroupedRow(title: "In the brief", value: "\(screen.code) · \(screen.brief)")
                        GroupedRow(title: "Area", value: screen.area.rawValue, showsDivider: false)
                    }

                    if !screen.states.isEmpty {
                        FlowLayout(spacing: BrandSpace.tight) {
                            ForEach(screen.states, id: \.self) { state in
                                TagChip(title: state)
                            }
                        }
                        .padding(.top, BrandSpace.tight)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("States: \(screen.states.joined(separator: ", "))")
                    }
                }
            }
        } footer: {
            if screen?.next != nil {
                PrimaryButton("Next") { model.advance() }
            }
        }
    }
}
