import SwiftUI

/// Black, white and greys only. A screen is either light (black on white) or
/// inverted (white on black); components read the palette and never name a colour.
struct Palette: Sendable, Equatable {
    var ink: Color
    var paper: Color
    /// Grey body and helper text.
    var secondary: Color
    /// Thin dividers and quiet outlines.
    var hairline: Color
    /// Quiet filled areas, like a search field.
    var fill: Color
    /// A primary button that can't be pressed yet.
    var disabled: Color

    static let light = Palette(
        ink: .black,
        paper: .white,
        secondary: Color(white: 0.42),
        hairline: Color(white: 0.86),
        fill: Color(white: 0.955),
        disabled: Color(white: 0.78)
    )

    static let inverted = Palette(
        ink: .white,
        paper: .black,
        secondary: Color(white: 0.64),
        hairline: Color(white: 0.28),
        fill: Color(white: 0.13),
        disabled: Color(white: 0.36)
    )
}

extension EnvironmentValues {
    @Entry var palette: Palette = .light
}

extension View {
    /// White on black, for the pairing screens.
    func inverted(_ isInverted: Bool = true) -> some View {
        environment(\.palette, isInverted ? .inverted : .light)
    }
}

enum Metrics {
    static let margin: CGFloat = 24
    static let buttonHeight: CGFloat = 56
    static let cornerRadius: CGFloat = 18
    static let rowSpacing: CGFloat = 12
}

extension Animation {
    /// The default spring: quick, physical, a little bounce.
    static let cap = Animation.spring(response: 0.35, dampingFraction: 0.75)
}

extension Font {
    /// Large, light titles, like Oura's setup screens.
    static let screenTitle = Font.system(.largeTitle, weight: .light)
    static let rowTitle = Font.system(.title3, weight: .regular)
}
