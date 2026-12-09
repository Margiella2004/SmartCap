import AchooDesignSystem
import SwiftUI

/// A. Welcome.
struct WelcomeScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        IllustratedScreen(
            title: "Let's set up your cap",
            message: "Setup takes about 5 minutes. You'll pair your cap, tell us about your day, and find the best spot for your medication.",
            surface: .brand
        ) {
            CapArt(style: .capOnly, light: .steady)
                .padding(.horizontal, 36)
                .padding(.vertical, 24)
        } content: {
            EmptyView()
        } footer: {
            PrimaryButton("Begin setup") { model.advance() }
        }
    }
}
