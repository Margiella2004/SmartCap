import AchooDesignSystem
import SwiftUI

/// The cap in its 120pt circle, moving with the dose's phase: pulsing while the
/// dose is due, ringing, opening, letting a pill out, and closing to a check.
struct CapPhaseView: View {
    let phase: DoseState.Phase

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pill: Double = 0
    @State private var showsCheck = false
    @State private var checkDrawn: CGFloat = 0
    @State private var checkTask: Task<Void, Never>?

    private var isOpen: Bool { phase == .capOpen || phase == .pillOut }

    var body: some View {
        ZStack {
            Circle().fill(BrandColor.quiet)
            Circle().strokeBorder(DS.Colour.line, lineWidth: 1.5)

            if !reduceMotion, [.aboutToTake, .ringing, .paused].contains(phase) {
                TimelineView(.animation) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate / DS.Motion.slowFactor
                    ZStack {
                        if phase == .ringing {
                            RingingArcs(time: time)
                        } else {
                            lightPulse(time: time).opacity(phase == .paused ? 0.5 : 1)
                        }
                    }
                }
                .transition(.opacity)
            }

            ZStack {
                CapArt(light: isOpen ? .off : .steady, capLift: isOpen ? 34 : 0)
                    .frame(width: 64, height: 82)
                    .modifier(Wiggle(isOn: phase == .ringing && !reduceMotion))

                // The pill, rising out of the bottle and settling beside it.
                Capsule().strokeBorder(DS.Colour.ink, lineWidth: 1.5)
                    .background(DS.Colour.card, in: Capsule())
                    .frame(width: 16, height: 8)
                    .rotationEffect(.degrees(-20))
                    .modifier(PillArc(progress: pill))
                    .opacity(phase == .pillOut ? 1 : 0)
            }
            .opacity(showsCheck ? 0 : 1)
            .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springSnappy, value: isOpen)

            CheckShape()
                .trim(from: 0, to: checkDrawn)
                .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                .frame(width: 46, height: 34)
                .opacity(showsCheck ? 1 : 0)
        }
        .frame(width: 120, height: 120)
        .animation(DS.Motion.fadeQuick, value: phase)
        .onAppear { settle(animated: false) }
        .onChange(of: phase) { settle(animated: true) }
        .accessibilityElement()
        .accessibilityLabel("Your cap")
        .accessibilityValue(accessibilityValue)
    }

    /// A ring that grows from the cap and fades, every 1.8 seconds.
    private func lightPulse(time: Double) -> some View {
        let t = time.truncatingRemainder(dividingBy: 1.8) / 1.8
        return Circle()
            .strokeBorder(DS.Colour.ink, lineWidth: 2)
            .frame(width: 84, height: 84)
            .scaleEffect(1 + 0.25 * t)
            .opacity(0.5 * (1 - t))
    }

    private func settle(animated: Bool) {
        checkTask?.cancel()
        let moves = animated && !reduceMotion

        if phase == .pillOut {
            if moves {
                pill = 0
                withAnimation(DS.Motion.easeInOut(0.5)) { pill = 1 }
            } else {
                pill = 1
            }
        } else {
            pill = 0
        }

        if phase == .taken {
            guard moves else {
                withAnimation(animated ? DS.Motion.crossfade : nil) {
                    showsCheck = true
                    checkDrawn = 1
                }
                return
            }
            // The lid drops first, then the cap gives way to the check.
            checkTask = Task {
                do { try await Task.sleep(for: .seconds(DS.Motion.seconds(0.3))) } catch { return }
                withAnimation(DS.Motion.fadeQuick) { showsCheck = true }
                withAnimation(DS.Motion.easeInOut(0.35)) { checkDrawn = 1 }
            }
        } else {
            withAnimation(animated ? DS.Motion.fadeQuick : nil) {
                showsCheck = false
                checkDrawn = 0
            }
        }
    }

    private var accessibilityValue: String {
        switch phase {
        case .upcoming: "Waiting"
        case .aboutToTake: "Light pulsing"
        case .ringing: "Ringing"
        case .paused: "Alert paused"
        case .capOpen: "Open"
        case .pillOut: "Open, one pill out"
        case .taken: "Closed, dose taken"
        case .missed: "Dose missed"
        case .away: "Out of range"
        }
    }
}

/// Three arcs on each side of the cap, each growing and fading over 0.9 seconds.
private struct RingingArcs: View {
    let time: Double

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                let t = (time - Double(index) * 0.15).truncatingRemainder(dividingBy: 0.9) / 0.9
                let progress = t < 0 ? t + 1 : t
                SideArcs()
                    .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 74 + CGFloat(index) * 12, height: 74 + CGFloat(index) * 12)
                    .scaleEffect(1 + 0.18 * progress)
                    .opacity(1 - progress)
            }
        }
    }
}

/// A short arc on the left and one on the right.
private struct SideArcs: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let radius = rect.width / 2
        path.addArc(center: centre, radius: radius, startAngle: .degrees(-28), endAngle: .degrees(28), clockwise: false)
        path.move(to: CGPoint(
            x: centre.x + radius * cos(152 * .pi / 180),
            y: centre.y + radius * sin(152 * .pi / 180)
        ))
        path.addArc(center: centre, radius: radius, startAngle: .degrees(152), endAngle: .degrees(208), clockwise: false)
        return path
    }
}

/// ±3° at 2 Hz while the cap rings.
private struct Wiggle: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            TimelineView(.animation) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate / DS.Motion.slowFactor
                content.rotationEffect(.degrees(3 * sin(time * 2 * 2 * .pi)))
            }
        } else {
            content
        }
    }
}

/// Carries the pill up out of the bottle and down beside it, along a short arc.
private struct PillArc: GeometryEffect {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let x = 34 * progress
        let y = -18 - 26 * sin(.pi * progress) + 50 * progress
        return ProjectionTransform(CGAffineTransform(translationX: x, y: y))
    }
}
