import AchooDesignSystem
import SwiftUI
import UIKit

/// A slot for an illustration that is supplied as an image, not drawn in code.
/// Add an image set with this name to `Assets.xcassets` and it appears here;
/// until then the slot shows a quiet placeholder.
struct ArtSlot: View {
    /// The image set's name: "art.medication.search".
    let name: String
    var size: CGFloat = 56

    var body: some View {
        Group {
            if UIImage(named: name) != nil {
                Image(name)
                    .resizable()
                    .scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                    .fill(BrandColor.quiet)
                    .overlay {
                        RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                            .strokeBorder(DS.Colour.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The names of the image slots, so they can be listed in one place.
enum ArtName {
    static let search = "art.medication.search"
    static let type = "art.medication.type"
    static let strength = "art.medication.strength"
    static let schedule = "art.medication.schedule"
    static let start = "art.medication.start"
    static let bottle = "art.medication.bottle"
    static let tablet = "art.medication.tablet"
    static let capsule = "art.medication.capsule"
    static let watch = "art.medication.watch"
    static let reason = "art.reason"
}

/// One step of "Add a medication": a small illustration slot, a large title,
/// the answer, and the button pinned to the bottom.
struct StepScreen<Content: View, Footer: View>: View {
    let art: String?
    let title: String
    var message: String?
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        IllustratedScreen(title: title, message: message, illustrationHeight: 0.085) {
            if let art {
                ArtSlot(name: art).frame(maxWidth: .infinity)
            }
        } content: {
            content
        } footer: {
            footer
        }
    }
}

extension View {
    /// "Skip" in the nav bar's top-right corner, the one place Skip goes.
    /// Pass nil to hide it.
    func skipButton(_ action: (() -> Void)?) -> some View {
        toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let action {
                    Button {
                        Haptics.play(.buttonPress)
                        action()
                    } label: {
                        Text("Skip")
                            .achooTypography(BrandType.action)
                            .foregroundStyle(DS.Colour.ink)
                            .frame(minWidth: BrandSize.touch, minHeight: BrandSize.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("skip")
                }
            }
        }
    }

    /// The compact header once a medication is chosen: its name, then the
    /// form or strength as each step adds it.
    func medicationHeader(_ draft: MedicationDraft) -> some View {
        // During setup the progress bar sits where this title was.
        self
    }
}

/// "From your label", under an answer the label scan filled in.
struct FromLabelCaption: View {
    var body: some View {
        Text("From your label")
            .captionStyle()
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A heading over a grouped list inside a step.
struct GroupLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .achooTypography(BrandType.fieldValue)
            .foregroundStyle(DS.Colour.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A row in a grouped list with a checkmark when chosen.
struct ChoiceRow: View {
    let title: String
    var detail: String?
    let isSelected: Bool
    var isDisabled = false
    var showsDivider = true
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(isDisabled ? DS.Colour.inkTertiary : DS.Colour.ink)
                    if let detail {
                        Text(detail).secondaryStyle()
                    }
                }
                Spacer(minLength: BrandSpace.tight)
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(BrandColor.accent)
                    .scaleEffect(isSelected ? 1 : 0.6)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.Space.cardPadding)
            .frame(minHeight: detail == nil ? DS.Space.rowHeightCompact : DS.Space.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle().fill(DS.Colour.line).frame(height: 1).padding(.leading, DS.Space.cardPadding)
            }
        }
        .animation(DS.Motion.springSnappy, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
