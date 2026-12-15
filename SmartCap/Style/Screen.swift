import AchooDesignSystem
import SwiftUI

/// The standard screen: an optional illustration, a large title, body copy,
/// scrolling content, and the primary action pinned to the bottom safe area.
/// Left-aligned, 24pt margins.
struct IllustratedScreen<Illustration: View, Content: View, Footer: View>: View {
    @Environment(\.palette) private var palette

    let title: String
    var message: String?
    var surface: AchooSurface = .workflow
    /// How much of the screen's height the illustration takes.
    var illustrationHeight: CGFloat = 0.42
    @ViewBuilder var illustration: Illustration
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if Illustration.self != EmptyView.self {
                    illustration
                        .frame(maxWidth: .infinity)
                        .containerRelativeFrame(.vertical) { length, _ in
                            length * illustrationHeight
                        }
                        .padding(.bottom, 20)
                }

                OnboardingTitle(title: title, message: message)

                content
                    .padding(.top, 32)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar(brandSurface: surface == .brand) { footer }
        }
        .foregroundStyle(palette.ink)
        .background { AchooBackdrop(surface) }
    }
}

/// The bottom bar: one primary button, and an optional text link centred under it.
struct FooterBar<Content: View>: View {
    @Environment(\.palette) private var palette
    var brandSurface = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 4) {
            content
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(brandSurface ? BrandColor.brandBase : palette.paper)
    }
}

/// A screen with no illustration.
struct Screen<Content: View, Footer: View>: View {
    let title: String
    var message: String?
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        IllustratedScreen(title: title, message: message) {
            EmptyView()
        } content: {
            content
        } footer: {
            footer
        }
    }
}

extension Screen where Content == EmptyView {
    init(title: String, message: String? = nil, @ViewBuilder footer: () -> Footer) {
        self.title = title
        self.message = message
        self.content = EmptyView()
        self.footer = footer()
    }
}

/// An onboarding step's title, centred, with a short grey line under it.
struct OnboardingTitle: View {
    let title: String
    var message: String?
    var color = DS.Colour.ink
    /// A two-tone heading: the title in black, then this in purple.
    var highlight: String?

    var body: some View {
        VStack(spacing: BrandSpace.tight) {
            Group {
                if let highlight {
                    (Text(verbatim: title + " ").foregroundStyle(color)
                        + Text(verbatim: highlight).foregroundStyle(BrandColor.accent))
                        .achooTypography(BrandType.onboardingTitle)
                } else {
                    AchooText(title, BrandType.onboardingTitle, color: color)
                }
            }
            .accessibilityAddTraits(.isHeader)
            .contentTransition(.opacity)
            if let message {
                AchooText(message, BrandType.onboardingMessage, color: DS.Colour.inkSecondary)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, BrandSpace.tight)
    }
}
