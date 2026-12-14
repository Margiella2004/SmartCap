import SwiftUI

// Prototype only: a static recreation of the breathing-exercise gradient
// (cream page, an orange ring, a wide magenta ring, a hot orange centre).
// No motion or interaction yet. Open it with the launch argument
// `-gradientLab YES`.

/// The glow, sized to the width of whatever holds it.
struct BreathGradient: View {
    /// Where the centre sits, as a fraction of the width and height.
    var center = UnitPoint(x: 0.53, y: 0.49)
    /// Pins the centre to this height on screen (global points), with the
    /// glow centred left to right. Used to sit it behind a view.
    var centerY: CGFloat?

    /// Colour stops, from the centre out. Locations are fractions of
    /// `outerRadius`, which is 0.78 × the width.
    static let stops: [Gradient.Stop] = [
        .init(color: Color(hex: 0xFF550A), location: 0.00),
        .init(color: Color(hex: 0xFC5818), location: 0.15),
        .init(color: Color(hex: 0xF2506E), location: 0.26),
        .init(color: Color(hex: 0xDC45C8), location: 0.36),
        .init(color: Color(hex: 0xD141E6), location: 0.44),
        .init(color: Color(hex: 0xD849CC), location: 0.54),
        .init(color: Color(hex: 0xEC6862), location: 0.62),
        .init(color: Color(hex: 0xF4782C), location: 0.70),
        .init(color: Color(hex: 0xF79C5A), location: 0.80),
        .init(color: Color(hex: 0xFAC7A3), location: 0.90),
        .init(color: Color(hex: 0xFCE4D3), location: 1.00),
    ]

    static let page = Color(hex: 0xFCE7D8)

    var body: some View {
        GeometryReader { proxy in
            let outerRadius = proxy.size.width * 0.78
            let frame = proxy.frame(in: .global)
            let center = centerY.map {
                UnitPoint(x: 0.5, y: ($0 - frame.minY) / max(frame.height, 1))
            } ?? self.center
            ZStack {
                Self.page
                RadialGradient(
                    gradient: Gradient(stops: Self.stops),
                    center: center,
                    startRadius: 0,
                    endRadius: outerRadius
                )
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

#Preview("Breath gradient") {
    BreathGradient()
}
