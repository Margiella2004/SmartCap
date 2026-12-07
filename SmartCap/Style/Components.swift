import SwiftUI

/// Progress is a thin line at the very top of the screen. Never a step counter.
struct ProgressLine: View {
    @Environment(\.palette) private var palette
    let value: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(palette.hairline)
                Rectangle().fill(palette.ink)
                    .frame(width: proxy.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 2)
        .animation(.cap, value: value)
        .accessibilityElement()
        .accessibilityLabel("Setup progress")
        .accessibilityValue("\(Int((value * 100).rounded())) percent")
    }
}

/// A large choice row. The selected row is inverted.
struct SelectableRow: View {
    @Environment(\.palette) private var palette

    let title: String
    var detail: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.rowTitle)
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(isSelected ? palette.paper.opacity(0.7) : palette.secondary)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
            .foregroundStyle(isSelected ? palette.paper : palette.ink)
            .background(
                isSelected ? palette.ink : palette.paper,
                in: RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
                    .strokeBorder(isSelected ? palette.ink : palette.hairline, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous))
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
                Text(title)
                    .font(.body)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 12)
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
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
                    .font(.subheadline)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(.body)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .foregroundStyle(isInverted ? palette.paper : palette.ink)
        .background(isInverted ? palette.ink : palette.paper, in: Capsule())
        .overlay(Capsule().strokeBorder(palette.ink, lineWidth: 1))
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
        .background(palette.paper, in: RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
                .strokeBorder(isEmphasised ? palette.ink : palette.hairline, lineWidth: isEmphasised ? 2 : 1)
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
            .font(.subheadline)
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
                .font(.body)
                .foregroundStyle(palette.secondary)
                .frame(width: 26)
                .accessibilityHidden(true)
            Text(text)
                .font(.body)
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
