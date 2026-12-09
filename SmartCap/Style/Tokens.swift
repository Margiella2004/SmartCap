import AchooDesignSystem
import SwiftUI

/// Legacy SmartCap style names backed by the shared Achoo tokens.
enum DS {
    enum Colour {
        static let bg = BrandColor.paper
        static let card = BrandColor.card
        static let ink = BrandColor.ink
        static let inkSecondary = BrandColor.supporting
        static let inkTertiary = BrandColor.muted
        static let line = BrandColor.cardBorder
        static let inverse = BrandColor.card
    }

    @MainActor
    enum Typo {
        static var display: Font { BrandType.hero.font }
        static var hero: Font { BrandType.welcome.font }
        static var section: Font { BrandType.section.font }
        static var title: Font { BrandType.fieldValue.font }
        static var body: Font { BrandType.body.font }
        static var secondary: Font { BrandType.lead.font }
        static var caption: Font { BrandType.metadata.font }
        static var count: Font { BrandType.money.font.monospacedDigit() }
    }

    enum Space {
        static let margin = BrandSpace.page
        static let cardRadius = BrandRadius.card
        static let cardPadding = BrandSpace.financeInset
        static let cardGap = BrandSpace.small
        static let sectionGap = BrandSpace.section
        /// A list row with a title and a value.
        static let rowHeight: CGFloat = 64
        /// A list row with a title only.
        static let rowHeightCompact: CGFloat = 52
    }

    /// Every animation on the new screens. "Slow animations ×4" in the debug menu
    /// stretches all of them, and every delay that goes through `seconds`.
    @MainActor
    enum Motion {
        /// 1 normally, 4 while "Slow animations ×4" is on.
        static var slowFactor: Double = 1

        /// Layout changes, card resizing.
        static var springStandard: Animation {
            .spring(response: 0.45 * slowFactor, dampingFraction: 0.85)
        }

        /// Buttons, knobs, small elements.
        static var springSnappy: Animation {
            .spring(response: 0.3 * slowFactor, dampingFraction: 0.8)
        }

        /// Text swaps, fades out.
        static var fadeQuick: Animation {
            .easeOut(duration: 0.2 * slowFactor)
        }

        /// Fades in.
        static var fadeIn: Animation {
            .easeOut(duration: 0.3 * slowFactor)
        }

        /// What every move and scale becomes under Reduce Motion.
        static var crossfade: Animation {
            .easeInOut(duration: 0.2 * slowFactor)
        }

        /// A duration or delay from the brief, stretched when animations are slowed.
        static func seconds(_ value: Double) -> Double {
            value * slowFactor
        }

        static func easeInOut(_ duration: Double) -> Animation {
            .easeInOut(duration: duration * slowFactor)
        }
    }
}

extension View {
    /// `secondary` text: 15 regular in `inkSecondary`.
    func secondaryStyle() -> some View {
        achooTypography(BrandType.lead).foregroundStyle(DS.Colour.inkSecondary)
    }

    /// `caption` text: 13 regular in `inkSecondary`.
    func captionStyle() -> some View {
        achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
    }
}
