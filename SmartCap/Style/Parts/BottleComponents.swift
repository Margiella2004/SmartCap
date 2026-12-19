import AchooDesignSystem
import SwiftUI

// SmartCap design-system parts, moved out of the screen files on 2026-12-17
// so the sketch lab and the screens share one copy.

// From Screens/Bottle/BottleScreens.swift
/// The orange back arrow and the small grey title of every pushed screen.
struct PushedTopBar: View {
    let title: String
    var onBack: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Text(title)
                .achooTypography(BrandType.medium)
                .foregroundStyle(DS.Colour.ink)
            HStack {
                BackCircle { (onBack ?? { dismiss() })() }
                    .accessibilityIdentifier("pushed.back")
                Spacer()
            }
        }
        .frame(height: BrandSize.touch)
        .padding(.horizontal, BrandSpace.tight)
    }
}

// From Screens/Bottle/BottleScreens.swift
/// A two-line status: the state in black, the detail in grey.
struct StatusPair: View {
    let title: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .achooTypography(BrandType.hero)
                .foregroundStyle(DS.Colour.ink)
                .contentTransition(.opacity)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail)
                    .achooTypography(BrandType.hero)
                    .foregroundStyle(DS.Colour.inkTertiary)
                    .contentTransition(.numericText(countsDown: true))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// From Screens/Bottle/BottleScreens.swift
/// The bottle's picture for a state, in a grey square panel. The artwork is a
/// named image slot: `art.bottle.due`, `.taken`, `.missed`, `.open`.
struct BottlePanel: View {
    enum Look: String { case due, taken, missed, open, idle }
    let look: Look
    var height: CGFloat = 280

    var body: some View {
        ArtPanel(name: "art.bottle.\(look.rawValue)")
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder) }
            .overlay(alignment: .topTrailing) {
                if look == .taken {
                    HL.check.view(size: 22)
                        .foregroundStyle(BrandColor.ink)
                        .padding(BrandSpace.medium)
                        .transition(.opacity)
                }
            }
    }
}

// From Screens/Bottle/FindBottleScreens.swift
/// A round glass button for the bottom corners.
struct RoundFindButton: View {
    let systemImage: String
    let label: String
    var isOn = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(isOn ? .white : DS.Colour.ink)
                .frame(width: 64, height: 64)
                .findGlass(Circle())
                .background(isOn ? DS.Colour.ink : .clear, in: Circle())
                .opacity(isEnabled ? 1 : 0.35)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(label)
    }
}

// From Screens/Bottle/FindBottleScreens.swift
/// The big two-tone reading at the bottom of Find my bottle: the figure
/// bright, the words around it dim. The state gallery uses it too.
struct FindReading: View {
    let stage: FindStage
    let feet: Double
    let bearing: Double
    /// "Updated 5 min ago", for when it's out of range.
    let updated: String

    var body: some View {
        let dim = DS.Colour.ink.opacity(0.45)
        VStack(alignment: .leading, spacing: 0) {
            switch stage {
            case .searching:
                Text("Searching")
                Text("move around").foregroundStyle(dim)
            case .outOfRange:
                Text("Not in range")
                Text(updated.lowercased()).foregroundStyle(dim)
            case .finding:
                let direction = FindCopy.direction(bearing)
                Text("\(Int(feet.rounded()))") + Text(" ft").foregroundStyle(dim)
                Text(direction.lead).foregroundStyle(dim) + Text(direction.word) + Text(direction.tail).foregroundStyle(dim)
            case .here:
                Text("Right here")
                Text("within reach").foregroundStyle(dim)
            }
        }
        .achooTypography(BrandType.money)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .contentTransition(.numericText())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(spoken)
        .accessibilityIdentifier("locate.reading")
    }

    private var spoken: String {
        switch stage {
        case .searching: "Searching. Move around."
        case .outOfRange: "Not in range. \(updated)."
        case .finding: "\(Int(feet.rounded())) feet, \(FindCopy.direction(bearing).spoken)"
        case .here: "Right here, within reach."
        }
    }
}
