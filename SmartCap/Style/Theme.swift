import AchooDesignSystem
import SwiftUI

/// The Achoo workflow palette. The live camera uses an inverse overlay with
/// light text to keep instructions readable against the camera feed.
struct Palette: Sendable, Equatable {
    var ink: Color
    var paper: Color
    var card: Color
    var secondary: Color
    var hairline: Color
    var fill: Color
    var disabled: Color
    var accent: Color
    var onAccent: Color
    var controlLine: Color
    var selection: Color

    static let light = Palette(
        ink: BrandColor.ink,
        paper: BrandColor.paper,
        card: BrandColor.card,
        secondary: BrandColor.supporting,
        hairline: BrandColor.cardBorder,
        fill: BrandColor.quiet,
        disabled: BrandColor.disabled,
        accent: BrandColor.accent,
        onAccent: BrandColor.ink,
        controlLine: BrandColor.controlBorder,
        selection: BrandColor.successSurface
    )

    static let inverted = Palette(
        ink: BrandColor.card,
        paper: BrandColor.ink,
        card: BrandColor.ink,
        secondary: BrandColor.paper,
        hairline: BrandColor.controlBorder,
        fill: BrandColor.supporting,
        disabled: BrandColor.disabledInk,
        accent: BrandColor.accent,
        onAccent: BrandColor.ink,
        controlLine: BrandColor.controlBorder,
        selection: BrandColor.supporting
    )
}

typealias BrandColor = AchooTokens.Palette
typealias BrandType = AchooTokens.Typography
typealias BrandSpace = AchooTokens.Space
typealias BrandRadius = AchooTokens.Radius
typealias BrandSize = AchooTokens.Size

extension EnvironmentValues {
    @Entry var palette: Palette = .light
}

extension View {
    func inverted(_ isInverted: Bool = true) -> some View {
        environment(\.palette, isInverted ? .inverted : .light)
    }
}

enum Metrics {
    static let margin = BrandSpace.page
    static let buttonHeight = BrandSize.action
    static let cornerRadius = BrandRadius.field
    static let rowSpacing = BrandSpace.small
}

extension Animation {
    static let cap = Animation.spring(response: 0.35, dampingFraction: 0.75)
}

extension Font {
    @MainActor static var screenTitle: Font { BrandType.hero.font }
    @MainActor static var rowTitle: Font { BrandType.fieldValue.font }
}
