import AchooDesignSystem
import SwiftUI

/// Setup progress: a few short segments in a row beside the back button.
/// Each segment fills in turn as the steps go by. Never a step counter.
struct ProgressLine: View {
    let value: Double
    var segments = 4

    var body: some View {
        let clamped = min(max(value, 0), 1)
        HStack(spacing: 4) {
            ForEach(0..<segments, id: \.self) { index in
                let fill = min(max(clamped * Double(segments) - Double(index), 0), 1)
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(BrandColor.unvisited)
                        Capsule().fill(BrandColor.accent)
                            .frame(width: fill == 0 ? 0 : max(proxy.size.height * 2, proxy.size.width * fill))
                            .opacity(fill == 0 ? 0 : 1)
                    }
                }
            }
        }
        .frame(height: 8)
        .animation(DS.Motion.springStandard, value: value)
        .accessibilityElement()
        .accessibilityLabel("Setup progress")
        .accessibilityValue("\(Int((clamped * 100).rounded())) percent")
    }
}

/// A large choice row with the Achoo selected surface and radio marker.
struct SelectableRow: View {
    @Environment(\.palette) private var palette

    let title: String
    var detail: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: detail == nil ? .center : .top, spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: BrandSpace.micro) {
                    AchooText(title, BrandType.fieldValue, color: palette.ink)
                    if let detail { AchooText(detail, BrandType.reading, color: palette.secondary) }
                }
                Spacer(minLength: 0)
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(isSelected ? palette.accent : palette.controlLine)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 17)
            .padding(.trailing, 19)
            .padding(.vertical, 18)
            .foregroundStyle(palette.ink)
            .background(
                isSelected ? palette.card : palette.card,
                in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                    .strokeBorder(isSelected ? palette.accent : palette.hairline, lineWidth: isSelected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .animation(.cap, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A plain list row with a checkmark on the selected one and a hairline under it.
struct CheckRow: View {
    @Environment(\.palette) private var palette

    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                AchooText(title, isSelected ? BrandType.fieldValue : BrandType.searchLabel, color: palette.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 12)
                Image(systemName: "checkmark")
                    .font(.body)
                    .foregroundStyle(palette.accent)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(palette.ink)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            Rectangle().fill(palette.hairline).frame(height: 1)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A rounded tag. Outlined by default; the dose and selected tags are inverted.
struct TagChip: View {
    @Environment(\.palette) private var palette

    let title: String
    var systemImage: String?
    var isInverted = false

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .achooTypography(BrandType.guidance)
                    .accessibilityHidden(true)
            }
            Text(title)
                .achooTypography(BrandType.medium)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .foregroundStyle(palette.ink)
        .background(isInverted ? palette.selection : palette.card, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).strokeBorder(palette.controlLine, lineWidth: 1))
    }
}

/// A bordered card. `isEmphasised` gives it the black outline used for a default choice.
struct Card<Content: View>: View {
    @Environment(\.palette) private var palette

    var isEmphasised = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .foregroundStyle(palette.ink)
        .background(palette.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                .strokeBorder(isEmphasised ? palette.accent : palette.hairline, lineWidth: isEmphasised ? 2 : 1)
        )
    }
}

/// Grey helper text under a control.
struct HelperText: View {
    @Environment(\.palette) private var palette
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .achooTypography(BrandType.guidance)
            .foregroundStyle(palette.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A short line of guidance with a small monochrome symbol beside it.
struct IconRow: View {
    @Environment(\.palette) private var palette
    let systemImage: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: systemImage)
                .achooTypography(BrandType.body)
                .foregroundStyle(palette.secondary)
                .frame(width: 26)
                .accessibilityHidden(true)
            Text(text)
                .achooTypography(BrandType.body)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A light press-down, for rows and cards that act as buttons.
struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.cap, value: configuration.isPressed)
    }
}
