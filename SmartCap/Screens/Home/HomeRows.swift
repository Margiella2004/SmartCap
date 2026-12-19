import AchooDesignSystem
import SwiftUI

/// A card that acts as one row: it darkens slightly while pressed.
struct RowCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, BrandSpace.appointmentInset)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background(
                configuration.isPressed ? BrandColor.quiet : BrandColor.card,
                in: RoundedRectangle(cornerRadius: BrandRadius.card)
            )
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(BrandColor.cardBorder) }
            .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card))
    }
}

