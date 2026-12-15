import AchooDesignSystem
import SwiftUI

// The shared pieces behind the refill and trusted-contact flows: a bottom
// sheet that slides up over a dimmed screen and fits its content, the ⓘ
// popover that explains a term, a plain text button, and the Rivian-style
// round button that sits in the corner of a Home tile.

// MARK: Bottom sheet

extension View {
    /// Sizes a sheet to its content and gives it the app's look: a white
    /// surface, rounded top corners and a grabber. The system dims the
    /// screen behind it.
    func fittedSheet() -> some View { modifier(FittedSheet()) }
}

private struct FittedSheet: ViewModifier {
    @State private var height: CGFloat = 420

    func body(content: Content) -> some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .frame(maxHeight: .infinity, alignment: .top)
            .presentationDetents([.height(height)])
            .presentationCornerRadius(BrandRadius.sheet)
            .presentationBackground(BrandColor.sheet)
            .presentationDragIndicator(.visible)
    }
}

/// The inside of a bottom sheet: ✕ at the top right, an optional art slot,
/// a title and a short line, any content, then the buttons.
struct SheetLayout<Content: View, Buttons: View>: View {
    let title: String
    var message: String?
    /// An image slot above the title. `nil` for none.
    var art: String?
    var artSize: CGFloat = 72
    /// `nil` hides the ✕, for sheets that only a button may close.
    var onClose: (() -> Void)?
    @ViewBuilder var content: Content
    @ViewBuilder var buttons: Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                if let onClose {
                    SheetCloseButton(action: onClose)
                }
            }
            .frame(height: BrandSize.touch)

            if let art {
                ArtSlot(name: art, size: artSize)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, BrandSpace.medium)
            }

            Text(title)
                .achooTypography(BrandType.sheet)
                .foregroundStyle(DS.Colour.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let message {
                Text(message)
                    .achooTypography(BrandType.body)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, BrandSpace.tight)
            }

            content

            VStack(spacing: BrandSpace.micro) { buttons }
                .padding(.top, BrandSpace.page)
        }
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, BrandSpace.small)
        .padding(.bottom, BrandSpace.small)
    }
}

extension SheetLayout where Content == EmptyView {
    init(title: String, message: String? = nil, art: String? = nil, onClose: (() -> Void)? = nil,
         @ViewBuilder buttons: () -> Buttons) {
        self.title = title
        self.message = message
        self.art = art
        self.onClose = onClose
        self.content = EmptyView()
        self.buttons = buttons()
    }
}

/// The ✕ in a sheet's top-right corner: a grey circle, 44 points to tap.
struct SheetCloseButton: View {
    var label = "Close"
    var identifier = "sheet.close"
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            HL.close.view(size: 16)
                .foregroundStyle(DS.Colour.ink)
                .frame(width: 32, height: 32)
                .background(BrandColor.quiet, in: Circle())
                .frame(width: BrandSize.touch, height: BrandSize.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

/// The top of a pop-up: its ✕ on the right. Every pop-up closes this way,
/// never with a back arrow or a "Cancel" word.
struct SheetCloseRow: View {
    var label = "Close"
    var identifier = "sheet.close"
    let action: () -> Void

    var body: some View {
        HStack {
            Spacer()
            SheetCloseButton(label: label, identifier: identifier, action: action)
        }
        .frame(height: BrandSize.touch)
    }
}

extension View {
    /// The same ✕ for a pop-up built on a NavigationStack: the right of its bar.
    func sheetCloseToolbar(_ action: @escaping () -> Void) -> some View {
        toolbar {
            ToolbarItem(placement: .topBarTrailing) { SheetCloseButton(action: action) }
        }
    }
}

/// The second choice under a filled button: text only, no background.
struct PlainTextButton: View {
    let title: String
    var color: Color = DS.Colour.ink
    let action: () -> Void

    init(_ title: String, color: Color = DS.Colour.ink, action: @escaping () -> Void) {
        self.title = title
        self.color = color
        self.action = action
    }

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            Text(title)
                .achooTypography(BrandType.action)
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: BrandSize.action)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

/// A small purple tag: "Connects with SmartCap", "Needs renewal".
struct SmallTag: View {
    let title: String
    var symbol: String?
    var isWarning = false

    var body: some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 10, weight: .semibold)).accessibilityHidden(true)
            }
            Text(title).achooTypography(BrandType.badge)
        }
        .foregroundStyle(isWarning ? DS.Colour.ink : BrandColor.accentDeep)
        .padding(.horizontal, 8)
        .frame(height: 22)
        .background(isWarning ? BrandColor.accentSoft : BrandColor.accentWash, in: Capsule())
    }
}

// MARK: ⓘ popover

/// A small ⓘ beside a term. Tapping it shows a short definition in a popover
/// with an arrow, below the term. Its own 44-point tap area keeps it from
/// selecting the card it sits on.
struct InfoTip: View {
    let title: String
    let text: String
    var color: Color = DS.Colour.inkSecondary
    @State private var isShown = false

    var body: some View {
        Button {
            Haptics.play(.select)
            isShown = true
        } label: {
            HL.info.view(size: 17)
                .foregroundStyle(color)
                .frame(width: BrandSize.touch, height: BrandSize.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("About \(title)")
        .accessibilityIdentifier("info.\(title)")
        .popover(isPresented: $isShown, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
            VStack(alignment: .leading, spacing: BrandSpace.micro) {
                Text(title).achooTypography(BrandType.strong).foregroundStyle(DS.Colour.ink)
                Text(text)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(BrandSpace.medium)
            .frame(width: 260, alignment: .leading)
            .presentationCompactAdaptation(.popover)
            .presentationBackground(BrandColor.card)
        }
    }
}

// MARK: Tile glyphs

/// An icon from the Hairline set, or an SF Symbol where the set has none.
enum TileGlyph: Equatable {
    case line(HL)
    case symbol(String)
    /// The check-in face for a mood, 1 very low … 5 great.
    case mood(Int)

    @ViewBuilder
    func view(size: CGFloat) -> some View {
        switch self {
        case .line(let icon): icon.view(size: size)
        case .symbol(let name):
            Image(systemName: name)
                .font(.system(size: size * 0.82, weight: .regular))
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        case .mood(let mood):
            MoodFaceShape(value: Double(mood))
                .stroke(style: StrokeStyle(lineWidth: max(size / 17, 1.3), lineCap: .round, lineJoin: .round))
                .padding(size * 0.08)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}

// MARK: Settings card with a toggle

/// The Personalization card's shape, with a toggle in place of the chevron.
/// Turned off, everything but the toggle goes grey.
struct SettingsToggleCard: View {
    let initials: String
    let title: String
    let subtitle: String
    @Binding var isOn: Bool
    var identifier: String
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onOpen) {
                HStack(spacing: 14) {
                    Text(initials)
                        .achooTypography(BrandType.section)
                        .foregroundStyle(isOn ? BrandColor.accentDeep : BrandColor.muted)
                        .frame(width: 58, height: 58)
                        .background(isOn ? BrandColor.accentWash : BrandColor.quiet, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).achooTypography(BrandType.fieldValue)
                            .foregroundStyle(isOn ? DS.Colour.ink : BrandColor.muted)
                        Text(subtitle)
                            .achooTypography(BrandType.metadata)
                            .foregroundStyle(DS.Colour.inkSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(SettingsRowStyle())
            .opacity(isOn ? 1 : 0.55)
            .accessibilityHint("Change or remove them")

            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .tint(BrandColor.accent)
                .accessibilityLabel("\(title) check-ins")
        }
        .padding(.horizontal, BrandSpace.medium)
        .frame(height: 82)
        .settingsCard()
        .animation(DS.Motion.fadeQuick, value: isOn)
        .accessibilityIdentifier(identifier)
    }
}
