import SwiftUI

/// The standard screen: an optional illustration, a large light title, body copy,
/// scrolling content, and the primary action pinned to the bottom safe area.
/// Left-aligned, 24pt margins.
struct IllustratedScreen<Illustration: View, Content: View, Footer: View>: View {
    @Environment(\.palette) private var palette

    let title: String
    var message: String?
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

                Text(title)
                    .font(.screenTitle)
                    .contentTransition(.opacity)
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)

                if let message {
                    Text(message)
                        .font(.body)
                        .padding(.top, 12)
                        .fixedSize(horizontal: false, vertical: true)
                }

                content
                    .padding(.top, 28)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar { footer }
        }
        .foregroundStyle(palette.ink)
        .background(palette.paper.ignoresSafeArea())
    }
}

/// The bottom bar: one primary button, and an optional text link centred under it.
struct FooterBar<Content: View>: View {
    @Environment(\.palette) private var palette
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 4) {
            content
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(palette.paper)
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
