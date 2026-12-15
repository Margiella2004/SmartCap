import AchooDesignSystem
import SwiftUI

// The three extras people choose to join in onboarding: the pharmacy (refill
// help), the trusted contact and the routine. Both follow Brilliant's notification prompt
// through one shared layout, so they stay the same. Each picture is a named
// slot for the user's own artwork. Copy for the trusted contact needs
// clinician review.

/// Routine opt-in: start from an example day, then see where to keep the bottle.
struct RoutineIntroScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        OptInLayout(
            art: "art.optin.routine",
            title: "Fit it into your day",
            points: [
                ("sun.max.fill", .coral, "Start from an example day"),
                ("hand.draw.fill", .sky, "Move your pill to where it fits"),
                ("house.fill", .teal, "See where to keep your bottle"),
            ],
            primary: ("Set it up", "routineIntro.yes", {
                model.log.record("routine_optin", ["choice": "yes"])
                model.advanceSetup()
            }),
            secondary: ("Not now", "routineIntro.no", {
                model.skipRoutineSetup()
            })
        )
    }
}

/// Pharmacy opt-in.
struct RefillIntroScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        OptInLayout(
            art: "art.optin.pharmacy",
            title: "Never run out",
            points: [
                ("bell.fill", .coral, "A reminder when it's time to refill"),
                ("clock.fill", .sky, "A heads-up when it should be ready"),
                ("cross.case.fill", .teal, "Your pharmacy saved in one place"),
            ],
            primary: ("Set up refills", "refillIntro.yes", {
                model.log.record("refill_optin", ["choice": "yes"])
                model.advanceSetup()
            }),
            secondary: ("No thanks", "refillIntro.no", {
                model.log.record("refill_optin", ["choice": "no"])
                model.skipRefillSetup()
            })
        )
    }
}

/// Trusted-contact opt-in.
struct ContactIntroScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        @Bindable var model = model

        OptInLayout(
            art: "art.optin.contact",
            title: "Someone to check in",
            points: [
                ("pills.fill", .indigo, "Only after 2 missed doses in a row"),
                ("hand.raised.fill", .coral, "We ask you first, so you can say you're OK"),
                ("message.fill", .teal, "They get one short text, nothing more"),
            ],
            primary: ("Choose someone", "contactIntro.yes", {
                model.log.record("contact_optin", ["choice": "yes"])
                model.isContactSetupPresented = true
            }),
            secondary: ("Another time", "contactIntro.later", {
                model.log.record("contact_optin", ["choice": "later"])
                model.advanceSetup()
            })
        )
        .fullScreenCover(isPresented: $model.isContactSetupPresented, onDismiss: {
            // Picked someone: on with setup. Closed without one: stay here.
            if model.setup.trustedContact != nil, model.currentRoute == .contactIntro { model.advanceSetup() }
        }) {
            ContactSetupFlow()
        }
    }
}

/// Brilliant's prompt: a picture in the middle, a centred title, three short
/// points, then a filled button and an outlined one at the bottom.
private struct OptInLayout: View {
    typealias Action = (title: String, id: String, run: () -> Void)

    let art: String
    let title: String
    let points: [(symbol: String, tint: IconTint, text: String)]
    let primary: Action
    let secondary: Action

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: BrandSpace.tight)
            ArtPanel(name: art)
                .frame(height: 240)

            OnboardingTitle(title: title)
                .padding(.top, BrandSpace.page)

            VStack(alignment: .leading, spacing: BrandSpace.small) {
                ForEach(points, id: \.text) { point in
                    HStack(spacing: BrandSpace.small) {
                        IconBadge(symbol: point.symbol, tint: point.tint, size: 34)
                        Text(point.text)
                            .achooTypography(BrandType.body)
                            .foregroundStyle(DS.Colour.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.top, BrandSpace.medium)

            Spacer(minLength: BrandSpace.page)

            VStack(spacing: BrandSpace.small) {
                PrimaryButton(primary.title, action: primary.run)
                    .accessibilityIdentifier(primary.id)
                AchooAction(secondary.title, style: .outline, action: secondary.run)
                    .accessibilityIdentifier(secondary.id)
            }
            .padding(.bottom, BrandSpace.tight)
        }
        .padding(.horizontal, Metrics.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
    }
}
