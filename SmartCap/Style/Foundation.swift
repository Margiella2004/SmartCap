import AchooDesignSystem
import SwiftUI

/// Lays its children out left to right, wrapping onto new lines: for chip rows.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height)
                )
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if needed > width, !row.indices.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

/// A 44pt capsule that toggles: contributors, side effects, presets, starters.
struct ChoiceChip: View {
    let title: String
    var systemImage: String?
    let isSelected: Bool
    var isDisabled = false
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 17))
                        .accessibilityHidden(true)
                }
                Text(title).achooTypography(BrandType.body)
            }
            .padding(.horizontal, BrandSpace.medium)
            .frame(minHeight: BrandSize.touch)
            .foregroundStyle(isSelected ? BrandColor.onBrand : DS.Colour.ink)
            .background(isSelected ? BrandColor.accentDeep : BrandColor.quiet, in: RoundedRectangle(cornerRadius: BrandRadius.chip, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.chip, style: .continuous).strokeBorder(Color.clear) }
            .contentShape(RoundedRectangle(cornerRadius: BrandRadius.chip, style: .continuous))
        }
        .buttonStyle(ChipPressStyle(reduceMotion: reduceMotion))
        .opacity(isDisabled ? 0.4 : 1)
        .disabled(isDisabled)
        .animation(DS.Motion.springSnappy, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ChipPressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(DS.Motion.springSnappy, value: configuration.isPressed)
    }
}

/// An inset grouped list: one card holding rows with hairlines between them.
struct GroupedCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous)
                    .strokeBorder(BrandColor.cardBorder)
            }
    }
}

/// A row in a `GroupedCard`: a title, with its value beside or under it.
struct GroupedRow<Trailing: View>: View {
    let title: String
    var value: String?
    /// Puts the value on a second line under the title.
    var stacksValue = false
    var showsDivider = true
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: BrandSpace.small) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .achooTypography(BrandType.fieldValue)
                    .foregroundStyle(DS.Colour.ink)
                if stacksValue, let value {
                    Text(value).secondaryStyle()
                }
            }
            Spacer(minLength: BrandSpace.tight)
            if !stacksValue, let value {
                Text(value).secondaryStyle().multilineTextAlignment(.trailing)
            }
            trailing
        }
        .padding(.horizontal, DS.Space.cardPadding)
        .frame(minHeight: stacksValue ? DS.Space.rowHeight : DS.Space.rowHeightCompact)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle().fill(DS.Colour.line).frame(height: 1).padding(.leading, DS.Space.cardPadding)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

extension GroupedRow where Trailing == EmptyView {
    init(title: String, value: String? = nil, stacksValue: Bool = false, showsDivider: Bool = true) {
        self.title = title
        self.value = value
        self.stacksValue = stacksValue
        self.showsDivider = showsDivider
        self.trailing = EmptyView()
    }
}

/// A dashed-outline card that invites adding something: "Add new routine".
struct DashedCard<Content: View>: View {
    var height: CGFloat = 88
    let action: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            content
                .frame(maxWidth: .infinity, minHeight: height)
                .overlay {
                    RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous)
                        .strokeBorder(DS.Colour.inkTertiary, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                }
                .contentShape(RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .foregroundStyle(DS.Colour.ink)
    }
}

/// A one-line message that slides up from the bottom, holds, and fades.
private struct ToastModifier: ViewModifier {
    @Binding var message: String?
    var duration: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let message {
                    Text(message)
                        .achooTypography(BrandType.medium)
                        .foregroundStyle(DS.Colour.inverse)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, BrandSpace.medium)
                        .padding(.vertical, BrandSpace.small)
                        .background(DS.Colour.ink, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                        .padding(.horizontal, DS.Space.margin)
                        .padding(.bottom, BrandSpace.page)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 8)))
                        .accessibilityAddTraits(.isStaticText)
                        .id(message)
                }
            }
            .animation(DS.Motion.fadeIn, value: message)
            .task(id: message) {
                guard let shown = message else { return }
                AccessibilityNotification.Announcement(shown).post()
                do { try await Task.sleep(for: .seconds(DS.Motion.seconds(duration))) } catch { return }
                if message == shown { message = nil }
            }
    }
}

extension View {
    /// Shows `message` as a toast for a few seconds, then clears it.
    func toast(_ message: Binding<String?>, duration: Double = 2.5) -> some View {
        modifier(ToastModifier(message: message, duration: duration))
    }
}
