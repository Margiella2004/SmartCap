import AchooDesignSystem
import SwiftUI

/// The app's full set of colours for icons, so lists of points aren't all
/// purple. Same hues as the mood calendar (`MoodPalette`), plus the brand purple.
enum IconTint: CaseIterable {
    case indigo, teal, coral, pink, sky, purple

    var color: Color {
        switch self {
        case .indigo: Color(red: 0x3E / 255, green: 0x5B / 255, blue: 0xB8 / 255)
        case .teal: Color(red: 0x2C / 255, green: 0x9F / 255, blue: 0xB4 / 255)
        case .coral: Color(red: 0xE3 / 255, green: 0x6A / 255, blue: 0x3A / 255)
        case .pink: Color(red: 0xC2 / 255, green: 0x48 / 255, blue: 0x9E / 255)
        case .sky: Color(red: 0x2E / 255, green: 0x86 / 255, blue: 0xDE / 255)
        case .purple: BrandColor.accent
        }
    }

    /// The same colour, faded almost to white, behind the symbol.
    var wash: Color { color.mix(with: .white, by: 0.86) }
}

/// A symbol in its own colour on a soft round wash of that colour, like the
/// rows in Meta's and Phantom's connect screens.
struct IconBadge: View {
    let symbol: String
    let tint: IconTint
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .medium))
            .foregroundStyle(tint.color)
            .frame(width: size, height: size)
            .background(tint.wash, in: Circle())
            .accessibilityHidden(true)
    }
}
