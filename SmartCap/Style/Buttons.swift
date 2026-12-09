import AchooDesignSystem
import SwiftUI

/// The quiet secondary action: plain text, centred under the primary button.
struct LinkButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .achooTypography(BrandType.action)
            .foregroundStyle(palette.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

/// A round icon button, for back and rotate controls over the 3D space.
struct RoundIconButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .achooTypography(BrandType.action)
            .foregroundStyle(palette.ink)
            .frame(width: BrandSize.compactAction, height: BrandSize.compactAction)
            .background(palette.fill, in: Circle())
            .overlay(Circle().strokeBorder(palette.hairline, lineWidth: 1))
            .frame(width: BrandSize.touch, height: BrandSize.touch)
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.cap, value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        AchooAction(title, icon: .arrow, action: action)
    }
}

struct LinkButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(title, action: action)
            .buttonStyle(LinkButtonStyle())
    }
}
