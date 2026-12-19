import AchooDesignSystem
import SwiftUI
import UIKit

/// The names of the image slots, so they can be listed in one place.
enum ArtName {
    static let search = "art.medication.search"
    static let type = "art.medication.type"
    static let strength = "art.medication.strength"
    static let bottle = "art.medication.bottle"
    static let tablet = "art.medication.tablet"
    static let capsule = "art.medication.capsule"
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

