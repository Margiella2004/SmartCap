import AchooDesignSystem
import SwiftUI

/// The one card between the week strip and the dose (Part 9, section 12).
struct HomeCardView: View {
    @Environment(OnboardingModel.self) private var model
    let card: OnboardingModel.HomeCard
    let onToast: (String) -> Void

    var body: some View {
        switch card {
        case .putBottle(let surface):
            simple(
                title: "Put your bottle on the \(surface)",
                body: "So it's ready for your next dose.",
                primary: ("It's there", { model.bottleIsThere(true) })
            )
        case .finishCapSetup:
            simple(
                title: "Finish cap setup",
                body: "Check that your cap is on tight, so it can count your pills.",
                primary: ("Finish", { model.openCapSetupFromHome(pairing: false) })
            )
        case .pairCap:
            simple(
                title: "Pair your cap",
                body: "Your cap logs each dose for you.",
                primary: ("Pair", { model.openCapSetupFromHome(pairing: true) })
            )
        case .refill(let daysLeft):
            simple(
                title: daysLeft <= 3 ? "\(max(daysLeft, 0)) days of pills left" : "About a week of pills left",
                body: daysLeft <= 3 ? "Ask your pharmacy for a refill today." : "Time to ask for a refill.",
                primary: ("Remind me tomorrow", { model.snoozeRefill() })
            )
        }
    }

    private func simple(
        title: String, body: String,
        primary: (String, () -> Void), secondary: (String, () -> Void)? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.tight) {
            Text(title)
                .achooTypography(BrandType.fieldValue)
                .foregroundStyle(DS.Colour.ink)
                .accessibilityAddTraits(.isHeader)
            Text(body).secondaryStyle().fixedSize(horizontal: false, vertical: true)
            HStack(spacing: BrandSpace.tight) {
                Button(primary.0, action: primary.1).buttonStyle(CapsuleChoiceStyle(isFilled: true))
                if let secondary {
                    Button(secondary.0, action: secondary.1).buttonStyle(CapsuleChoiceStyle(isFilled: false))
                }
            }
            .padding(.top, BrandSpace.micro)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Space.cardPadding)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous).strokeBorder(BrandColor.cardBorder)
        }
    }
}
