import SwiftUI

/// The cap, alone or on its pill bottle, drawn in code as a clean outline in the
/// screen's ink colour. Seen from slightly above, so the top of the cap and its
/// light are visible.
struct CapArt: View, @preconcurrency Animatable {
    enum Style {
        case capOnly
        case onBottle
    }

    enum Light: Equatable {
        case off
        case steady
        case pulsing(period: Double)
    }

    var style: Style = .onBottle
    var light: Light = .steady
    var capLift: CGFloat = 0

    var animatableData: CGFloat {
        get { capLift }
        set { capLift = newValue }
    }

    @Environment(\.palette) private var palette

    var body: some View {
        TimelineView(.animation(paused: !isAnimated)) { timeline in
            Canvas { context, size in
                draw(in: &context, size: size, time: timeline.date.timeIntervalSinceReferenceDate)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(style == .onBottle ? "Your cap on a pill bottle" : "Your cap")
        .accessibilityAddTraits(.isImage)
    }

    private var isAnimated: Bool {
        if case .pulsing = light { return true }
        return false
    }

    // MARK: Drawing

    private func draw(in context: inout GraphicsContext, size: CGSize, time: Double) {
        let design = style == .onBottle ? CGSize(width: 200, height: 256) : CGSize(width: 200, height: 124)
        let scale = min(size.width / design.width, size.height / design.height)
        guard scale > 0 else { return }
        context.translateBy(
            x: (size.width - design.width * scale) / 2,
            y: (size.height - design.height * scale) / 2
        )
        context.scaleBy(x: scale, y: scale)
        // Keep strokes a constant 2pt on screen, whatever the art's size.
        let stroke = 2 / scale

        switch style {
        case .onBottle:
            drawBottle(in: &context, stroke: stroke)
            drawCap(in: &context, top: 40 - capLift, rx: 60, ry: 15, height: 44, stroke: stroke, time: time)
        case .capOnly:
            drawCap(in: &context, top: 30, rx: 88, ry: 22, height: 60, stroke: stroke, time: time)
        }
    }

    private let centreX: CGFloat = 100

    private func drawBottle(in context: inout GraphicsContext, stroke: CGFloat) {
        let rx: CGFloat = 52
        let ry: CGFloat = 13
        let top: CGFloat = 84
        let bottom: CGFloat = 232

        var body = Path()
        body.move(to: CGPoint(x: centreX - rx, y: top))
        body.addLine(to: CGPoint(x: centreX - rx, y: bottom))
        for point in arc(cy: bottom, rx: rx, ry: ry, from: .pi, to: 0) { body.addLine(to: point) }
        body.addLine(to: CGPoint(x: centreX + rx, y: top))
        body.closeSubpath()
        context.fill(body, with: .color(palette.paper))
        context.stroke(body, with: .color(palette.ink), style: StrokeStyle(lineWidth: stroke, lineJoin: .round))

        // The label wraps around the front of the bottle.
        let labelTop: CGFloat = 132
        let labelBottom: CGFloat = 196
        var label = Path()
        label.move(to: CGPoint(x: centreX - rx, y: labelTop))
        for point in arc(cy: labelTop, rx: rx, ry: ry, from: .pi, to: 0) { label.addLine(to: point) }
        label.move(to: CGPoint(x: centreX - rx, y: labelBottom))
        for point in arc(cy: labelBottom, rx: rx, ry: ry, from: .pi, to: 0) { label.addLine(to: point) }
        context.stroke(label, with: .color(palette.ink), style: StrokeStyle(lineWidth: stroke * 0.75, lineCap: .round))

        // Two lines of "text" on the label.
        var text = Path()
        for (cy, end) in [(CGFloat(150), 0.42), (CGFloat(164), 0.6)] {
            let points = arc(cy: cy, rx: rx, ry: ry, from: .pi * 0.8, to: .pi * end)
            text.move(to: points[0])
            for point in points.dropFirst() { text.addLine(to: point) }
        }
        context.stroke(text, with: .color(palette.secondary), style: StrokeStyle(lineWidth: stroke * 0.75, lineCap: .round))
    }

    private func drawCap(
        in context: inout GraphicsContext,
        top: CGFloat, rx: CGFloat, ry: CGFloat, height: CGFloat,
        stroke: CGFloat, time: Double
    ) {
        let bottom = top + height

        var shell = Path()
        shell.move(to: CGPoint(x: centreX - rx, y: top))
        shell.addLine(to: CGPoint(x: centreX - rx, y: bottom))
        for point in arc(cy: bottom, rx: rx, ry: ry, from: .pi, to: 0) { shell.addLine(to: point) }
        shell.addLine(to: CGPoint(x: centreX + rx, y: top))
        for point in arc(cy: top, rx: rx, ry: ry, from: 0, to: -.pi) { shell.addLine(to: point) }
        shell.closeSubpath()
        context.fill(shell, with: .color(palette.paper))
        context.stroke(shell, with: .color(palette.ink), style: StrokeStyle(lineWidth: stroke, lineJoin: .round))

        // The front edge of the top face.
        var rim = Path()
        let rimPoints = arc(cy: top, rx: rx, ry: ry, from: .pi, to: 0)
        rim.move(to: rimPoints[0])
        for point in rimPoints.dropFirst() { rim.addLine(to: point) }
        context.stroke(rim, with: .color(palette.ink), style: StrokeStyle(lineWidth: stroke))

        // Grip ridges down the side.
        var ridges = Path()
        for index in -4...4 {
            let dx = CGFloat(index) / 5 * rx
            let drop = ry * sqrt(1 - (dx / rx) * (dx / rx))
            ridges.move(to: CGPoint(x: centreX + dx, y: top + drop + height * 0.22))
            ridges.addLine(to: CGPoint(x: centreX + dx, y: bottom + drop - height * 0.18))
        }
        context.stroke(ridges, with: .color(palette.ink), style: StrokeStyle(lineWidth: stroke * 0.75, lineCap: .round))

        drawLight(in: &context, top: top, rx: rx * 0.17, ry: ry * 0.26, stroke: stroke, time: time)
    }

    private func drawLight(
        in context: inout GraphicsContext,
        top: CGFloat, rx: CGFloat, ry: CGFloat,
        stroke: CGFloat, time: Double
    ) {
        func ellipse(scale: CGFloat = 1) -> Path {
            Path(ellipseIn: CGRect(
                x: centreX - rx * scale, y: top - ry * scale,
                width: rx * 2 * scale, height: ry * 2 * scale
            ))
        }

        switch light {
        case .off:
            context.stroke(ellipse(), with: .color(palette.secondary), lineWidth: stroke * 0.75)
        case .steady:
            context.fill(ellipse(), with: .color(palette.ink))
        case .pulsing(let period):
            let phase = (time / period).truncatingRemainder(dividingBy: 1)
            let glow = 0.5 + 0.5 * cos(phase * 2 * .pi)
            context.fill(ellipse(), with: .color(palette.ink.opacity(0.25 + 0.75 * glow)))
            context.stroke(ellipse(), with: .color(palette.ink), lineWidth: stroke * 0.75)
            // A ring spreads out across the top of the cap with each pulse.
            context.stroke(
                ellipse(scale: 1 + 2.4 * phase),
                with: .color(palette.ink.opacity((1 - phase) * 0.7)),
                lineWidth: stroke * 0.75
            )
        }
    }

    /// Points along an ellipse centred on the art's centre line. Angles are in radians;
    /// positive angles are the front (lower) half.
    private func arc(cy: CGFloat, rx: CGFloat, ry: CGFloat, from: Double, to: Double) -> [CGPoint] {
        let steps = 36
        return (0...steps).map { step in
            let angle = from + (to - from) * Double(step) / Double(steps)
            return CGPoint(x: centreX + rx * cos(angle), y: cy + ry * sin(angle))
        }
    }
}

/// The dashed circle that orbits the product while connecting, then closes into a
/// solid ring.
struct OrbitRing: View {
    enum Mode {
        case hidden
        case orbiting
        case closed
    }

    let mode: Mode
    @Environment(\.palette) private var palette

    var body: some View {
        TimelineView(.animation(paused: mode != .orbiting)) { timeline in
            let seconds = timeline.date.timeIntervalSinceReferenceDate
            DashedRing(gap: mode == .closed ? 0 : 9)
                .fill(palette.ink)
                .rotationEffect(.degrees(seconds.truncatingRemainder(dividingBy: 8) / 8 * 360))
        }
        .scaleEffect(mode == .hidden ? 0.86 : (mode == .closed ? 0.94 : 1))
        .opacity(mode == .hidden ? 0 : 1)
        .animation(.spring(response: 0.45, dampingFraction: 0.6), value: mode)
        .accessibilityHidden(true)
    }
}

/// A circle whose dashes can close up smoothly: animating `gap` to zero makes it solid.
struct DashedRing: Shape {
    var gap: CGFloat
    var lineWidth: CGFloat = 2

    var animatableData: CGFloat {
        get { gap }
        set { gap = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let circle = Path(ellipseIn: rect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2))
        let gap = max(gap, 0)
        guard gap > 0.05 else {
            return circle.strokedPath(StrokeStyle(lineWidth: lineWidth))
        }
        return circle.strokedPath(StrokeStyle(lineWidth: lineWidth, lineCap: .butt, dash: [6, gap]))
    }
}
