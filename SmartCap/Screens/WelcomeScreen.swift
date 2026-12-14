import AchooDesignSystem
import SwiftUI

/// A. Welcome: the cap on the brand blue, and a paper card that rises over it.
struct WelcomeScreen: View {
    @Environment(OnboardingModel.self) private var model

    /// The blue behind the cap photo, matched to the photo's own edges.
    private static let skyTop = Color(red: 40 / 255, green: 63 / 255, blue: 102 / 255)
    private static let skyBottom = Color(red: 56 / 255, green: 84 / 255, blue: 129 / 255)

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Self.skyTop, Self.skyBottom], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()

            ArtPanel(name: ArtName.welcomeCap, onDark: true)
                .frame(height: 240)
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
