import AchooDesignSystem
import SwiftUI

/// The medication as a row: inverted, so it stands out in the routine.
struct MedicationChip: View {
    let name: String
    /// The words on the right: "Your dose", or the anchor time.
    var trailing: String? = "Your dose"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "pills")
                .font(.system(size: 18))
                .frame(width: 25, height: 25)
                .accessibilityHidden(true)
            Text(name).achooTypography(BrandType.fieldValue)
            Spacer(minLength: BrandSpace.tight)
            if let trailing {
                Text(trailing)
                    .achooTypography(BrandType.footnote)
                    .contentTransition(.numericText())
            }
        }
        .foregroundStyle(DS.Colour.inverse)
        .padding(.leading, 15)
        .padding(.trailing, 14)
        .frame(minHeight: 50)
        .background(DS.Colour.ink, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
    }
}
