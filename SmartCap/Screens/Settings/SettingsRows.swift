import AchooDesignSystem
import SwiftUI

// Rows and groups shared by the settings-style pages (Control, history, refills).

struct SettingsGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        _VariadicView.Tree(DividedRows()) { content }
            .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                    .strokeBorder(BrandColor.cardBorder)
            }
    }

    private struct DividedRows: _VariadicView_MultiViewRoot {
        func body(children: _VariadicView.Children) -> some View {
            VStack(spacing: 0) {
                ForEach(children) { child in
                    child.padding(.horizontal, BrandSpace.page)
                    if child.id != children.last?.id {
                        Rectangle().fill(DS.Colour.line).frame(height: 1)
                            .padding(.horizontal, BrandSpace.page)
                    }
                }
            }
        }
    }
}

/// A 64pt row: a title, its current value under it, and a chevron.
struct SettingsRow: View {
    let title: String
    var value: String?
    var showsChevron = true
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(isEnabled ? DS.Colour.ink : DS.Colour.inkTertiary)
                    if let value {
                        Text(value)
                            .achooTypography(BrandType.lead)
                            .foregroundStyle(isEnabled ? DS.Colour.inkSecondary : DS.Colour.inkTertiary)
                            .lineLimit(2)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if showsChevron {
                    HL.chevronRight.view(size: 16)
                        .foregroundStyle(DS.Colour.inkTertiary)
                }
            }
            .padding(.vertical, BrandSpace.tight)
            .frame(maxWidth: .infinity, minHeight: value == nil ? DS.Space.rowHeightCompact : DS.Space.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .disabled(!isEnabled)
        .accessibilityElement(children: .combine)
    }
}

/// A row on its own card that starts something: a plus, a title and one line.
struct SettingsRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.55 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct CheckmarkRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            HStack {
                Text(title).achooTypography(BrandType.fieldValue)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(DS.Colour.ink)
            .padding(.horizontal, BrandSpace.panel)
            .frame(maxWidth: .infinity, minHeight: DS.Space.rowHeightCompact)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A 72pt row: a title, one line of explanation, and a toggle.
struct ToggleRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
                Text(detail)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(DS.Colour.ink)
        .padding(.horizontal, BrandSpace.panel)
        .padding(.vertical, BrandSpace.small)
        .frame(minHeight: 72)
    }
}
