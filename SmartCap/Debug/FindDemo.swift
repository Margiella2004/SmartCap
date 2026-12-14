import SwiftUI

// Prototype only: the light finder, played on a loop so we can judge the
// interaction before it goes into the real Locate screen. Open it with the
// launch argument `-findDemo YES`. Tap the dial to pause; drag the bar to scrub.
//
// Far away: a big, faint ring just inside the screen, a soft blue halo, a
// faint blue wash inside. Walking in, the ring closes toward the centre and
// thickens, and the colours build through blush and peach to the brand purple
// and orange. Right there: a solid purple centre with a small orange halo,
// the strongest moment. The frosted arc and the white dot ride on the ring,
// so the dial closes in with it; the glass arrow sits in the middle, and
// all three fade out at 2 ft. The pieces live in Screens/Bottle/FindGlow.swift
// and also drive the real Locate screen.

/// One moment of the walk.
struct FindDemoFrame {
    let feet: Double
    let bearing: Double
    /// 0 far (20 ft), 1 right there.
    let closeness: Double
    var isHere: Bool { feet < 0.5 }
    var frost: Double { GlowStage.frost(closeness) }
    /// The compass shows until you're really close (2 ft), then fades out.
    var showsCompass: Bool { feet >= 2 }

    /// `u` runs 0...1 through the loop: hold far, walk in, hold there.
    init(_ u: Double) {
        let walk = min(max((u - 0.08) / 0.67, 0), 1)
        feet = 20 * (1 - walk)
        let swing = (1 - walk)
        bearing = 70 * swing * swing + 12 * sin(walk * 10) * swing
        closeness = 1 - feet / 20
    }
}

struct FindDemoScreen: View {
    @State private var paused = false
    @State private var scrub: Double = 0
    @State private var start = Date()
    @State private var dialMidY: CGFloat = 0

    static let loop: Double = 12

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: paused)) { context in
            let u = paused ? scrub : position(at: context.date)
            screen(FindDemoFrame(u), u: u, time: context.date.timeIntervalSinceReferenceDate)
        }
    }

    private func position(at date: Date) -> Double {
        (date.timeIntervalSince(start) / Self.loop).truncatingRemainder(dividingBy: 1)
    }

    private func screen(_ frame: FindDemoFrame, u: Double, time: Double) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let glow = GlowStage.at(frame.closeness, width: width)
            ZStack(alignment: .topLeading) {
                FindGlowView(stage: glow, centerY: dialMidY)

                VStack(alignment: .leading, spacing: 0) {
                    header(u, searching: !frame.isHere, time: time)
                    Spacer(minLength: BrandSpace.medium)
                    dial(frame, radius: glow.dialRadius)
                        .frame(maxWidth: .infinity)
                        .frame(height: 300)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { dialMidY = $0 }
                        .padding(.top, BrandSpace.page)
                        .contentShape(Rectangle())
                        .onTapGesture { togglePause() }
                    Spacer(minLength: BrandSpace.medium)
                    reading(frame)
                        .padding(.horizontal, BrandSpace.page)
                    buttons
                }
            }
        }
        .foregroundStyle(DS.Colour.ink)
    }

    // MARK: Parts

    private func header(_ u: Double, searching: Bool, time: Double) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("FINDING")
                        .tracking(0.8)
                    FindingDots(time: time)
                        .opacity(searching ? 1 : 0)
                        .animation(.easeOut(duration: 0.3), value: searching)
                }
                .achooTypography(BrandType.badge)
                .foregroundStyle(DS.Colour.inkSecondary)
                Text("Your bottle")
                    .achooTypography(BrandType.hero)
            }
            Spacer()
            // Demo controls: pause and scrub.
            VStack(alignment: .trailing, spacing: 6) {
                Button(paused ? "Play" : "Pause") { togglePause() }
                    .achooTypography(BrandType.badge)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(.white, in: Capsule())
                Slider(value: Binding(get: { u }, set: { scrub = $0; paused = true }), in: 0...1)
                    .frame(width: 120)
                    .tint(BrandColor.accent)
            }
        }
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, BrandSpace.small)
    }

    private func dial(_ frame: FindDemoFrame, radius: CGFloat) -> some View {
        FindCompass(radius: radius, bearing: frame.bearing, frost: frame.frost, isShown: frame.showsCompass)
    }

    private func reading(_ frame: FindDemoFrame) -> some View {
        let dim = DS.Colour.ink.opacity(0.45)
        return VStack(alignment: .leading, spacing: 0) {
            if frame.isHere {
                Text("Right here")
                Text("within reach").foregroundStyle(dim)
            } else {
                let direction = FindCopy.direction(frame.bearing)
                Text("\(Int(frame.feet.rounded(.up)))") + Text(" ft").foregroundStyle(dim)
                Text(direction.lead).foregroundStyle(dim) + Text(direction.word) + Text(direction.tail).foregroundStyle(dim)
            }
        }
        .achooTypography(BrandType.money)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private var buttons: some View {
        HStack {
            demoButton("xmark")
            Spacer()
            demoButton("speaker.wave.2.fill")
        }
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, BrandSpace.section)
        .padding(.bottom, BrandSpace.small)
    }

    private func demoButton(_ systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 22, weight: .semibold))
            .frame(width: 64, height: 64)
            .background(.white, in: Circle())
            .overlay(Circle().stroke(BrandColor.cardBorder, lineWidth: 1))
    }

    private func togglePause() {
        if paused {
            start = Date().addingTimeInterval(-scrub * Self.loop)
            paused = false
        } else {
            scrub = position(at: Date())
            paused = true
        }
    }
}

#Preview("Find demo") {
    FindDemoScreen()
}
