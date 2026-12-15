import AchooDesignSystem
import SwiftUI

/// A. Welcome: an image slot at the top, then the title and Begin setup.
/// The blue background and the cap photo were taken out on Dec 14, 2026;
/// the user will supply the new picture and background.
struct WelcomeScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        ZStack(alignment: .top) {
            BrandColor.paper.ignoresSafeArea()

            ArtPanel(name: ArtName.welcome)
                .frame(height: 240)
                .padding(.horizontal, Metrics.margin)
                .padding(.top, 3)

            VStack(alignment: .leading, spacing: 0) {
                OnboardingTitle(
                    title: "Let's set up your cap",
                    message: "Setup takes about 5 minutes. You'll set up your medication and routine, pair your cap, and find the best spot for your bottle."
                )

                Spacer(minLength: BrandSpace.medium)

                PrimaryButton("Begin setup") { model.advance() }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 45)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                Rectangle()
                    .fill(BrandColor.paper)
                    .ignoresSafeArea(edges: .bottom)
            }
            .padding(.top, 262)
        }
    }
}
