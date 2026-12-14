import AchooDesignSystem
import SwiftUI

/// The quiet secondary action: plain text, centred under the primary button.
struct LinkButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .achooTypography(BrandType.action)
            .foregroundStyle(palette.ink)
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
            .background(palette.card, in: Circle())
            .overlay(Circle().strokeBorder(palette.hairline, lineWidth: 1))
            .frame(width: BrandSize.touch, height: BrandSize.touch)
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.cap, value: configuration.isPressed)
    }
}

/// The back button on every pushed screen: a white circle with a chevron.
struct BackCircle: View {
    var label = "Back"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HL.chevronLeft.view(size: 18)
                .foregroundStyle(DS.Colour.ink)
                .frame(width: 36, height: 36)
                .background(BrandColor.quiet, in: Circle())
                .frame(width: BrandSize.touch, height: BrandSize.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(label)
    }
}

/// The setup steps' title: the medication's name over its strength.
struct MedicationContextTitle: View {
    let name: String
    let strength: String?

    var body: some View {
        VStack(spacing: 0) {
            Text(name).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.ink)
            if let strength {
                Text(strength).achooTypography(BrandType.badge).foregroundStyle(DS.Colour.inkSecondary)
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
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
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                HL.arrowRight.view(size: 16)
                    .foregroundStyle(BrandColor.accent)
            }
        }
        .buttonStyle(LinkButtonStyle())
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
