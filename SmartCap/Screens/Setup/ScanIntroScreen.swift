import AchooDesignSystem
import SwiftUI

/// #3. The first step of onboarding, like Grab's scan prompt and Apple
/// Health's: a big picture of the bottle, a title and one line, then a filled
/// "Scan label" (this is what asks for the camera) and a light "Type it in".
struct ScanIntroScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: BrandSpace.tight)
            ArtPanel(name: "art.scan.bottle")
                .frame(height: 300)
                .frame(maxWidth: .infinity)
            Spacer(minLength: BrandSpace.page)

            VStack(alignment: .leading, spacing: BrandSpace.tight) {
                Text("Scan your pill bottle")
                    .achooTypography(BrandType.onboardingTitle)
                    .accessibilityAddTraits(.isHeader)
                Text("We'll fill in the name and strength. You can fix anything after.")
                    .achooTypography(BrandType.body)
                    .foregroundStyle(DS.Colour.inkSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: BrandSpace.small) {
                PrimaryButton("Scan label") { model.push(.labelScan) }
                    .accessibilityIdentifier("scanIntro.scan")
                AchooAction("Type it in", style: .quiet) { model.push(.addMedication) }
                    .accessibilityIdentifier("scanIntro.type")
            }
            .padding(.top, BrandSpace.page)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.bottom, BrandSpace.tight)
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
    }
}
