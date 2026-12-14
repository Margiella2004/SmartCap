import SwiftUI

// The Find my bottle compass: a glow that closes in as you get nearer, and
// the compass on top of it (a frosted arc and a white dot riding on the
// ring, a frosted-glass arrow in the middle).
//
// Far away: a big soft purple ring at half strength between a blue centre
// and a blue halo. Walking in, the ring closes toward the centre and comes
// to full strength, the colours warm through peach to orange, and the purple
// closes over an orange heart. Right there: the purple centre in a big
// orange halo, the strongest moment. The arrow is heavily frosted far away
// (so it reads on the pale blue) and clears to glass by about 6 ft; the
// whole compass fades out at 2 ft. The same pieces drive the looping demo
// (`-findDemo YES`, Debug/FindDemo.swift).

// MARK: - Glow

/// One layer of the glow: a colour, where it sits (pt), how soft its edge
/// is (pt) and how strong it is.
struct GlowLayer {
    var colour: UInt32
    var radius: CGFloat
    var soft: CGFloat
    var alpha: Double = 1
}

/// The glow at one moment, as four layers of light, bottom to top: a halo
/// (a big soft disc), a wash (the colour inside the ring), a core (the
/// heart), and the ring (a blurred line). FindGlowView draws it.
///
/// Six stages, blended in OKLab. The purple stays the same throughout; the
/// colours around it build toward right here:
/// - far (20 ft): blue halo, a blue centre, a soft purple ring just inside
///   the screen;
/// - turning (16 ft): still blue, the first warmth at the heart;
/// - warming (14 ft): peach comes in;
/// - middle (11 ft): the breathing gradient: an orange heart, a wide purple
///   ring, orange outside;
/// - near (6 ft): the purple ring closes over the heart;
/// - right here: the brand purple with an orange halo, the strongest.
struct GlowStage {
    var halo: GlowLayer
    var wash: GlowLayer
    var core: GlowLayer
    var ring: GlowLayer

    /// One purple throughout: the app's own (#9C63FF).
    static let purple: UInt32 = 0x9C63FF

    /// How frosted the arrow is for a closeness: 1 at 20 ft, clearing to
    /// glass by about 6 ft.
    static func frost(_ closeness: Double) -> Double {
        let x = min(max((closeness - 0.1) / 0.6, 0), 1)
        return 1 - x * x * (3 - 2 * x)
    }

    /// Where the arc and dot ride: on the ring, never inside the arrow.
    var dialRadius: CGFloat { max(ring.radius, 96) }

    static func far(_ width: CGFloat) -> GlowStage {
        let ring = width / 2 - 8
        return GlowStage(
            halo: GlowLayer(colour: 0x7FA7F6, radius: ring + 46, soft: 22),
            // A blue centre to balance the purple ring, a step softer than the halo.
            wash: GlowLayer(colour: 0xA3C0F8, radius: ring - 16, soft: 14),
            core: GlowLayer(colour: 0xDDEBFC, radius: 30, soft: 12, alpha: 0),
            // Faded far away; it comes to full strength as you close in.
            ring: GlowLayer(colour: purple, radius: ring, soft: 26, alpha: 0.5)
        )
    }

    static let turning = GlowStage(
        halo: GlowLayer(colour: 0x93AEF5, radius: 196, soft: 22),
        wash: GlowLayer(colour: 0xC4D3F8, radius: 126, soft: 13),
        core: GlowLayer(colour: 0xF6D9CC, radius: 34, soft: 14, alpha: 0.5),
        ring: GlowLayer(colour: purple, radius: 150, soft: 26, alpha: 0.75)
    )

    static let warming = GlowStage(
        halo: GlowLayer(colour: 0xF5A266, radius: 190, soft: 26),
        wash: GlowLayer(colour: 0xFBE3D2, radius: 108, soft: 15),
        core: GlowLayer(colour: 0xF6995A, radius: 44, soft: 16, alpha: 0.8),
        ring: GlowLayer(colour: purple, radius: 128, soft: 28)
    )

    static let middle = GlowStage(
        halo: GlowLayer(colour: 0xF3761F, radius: 186, soft: 30),
        wash: GlowLayer(colour: 0xF48A45, radius: 92, soft: 18),
        core: GlowLayer(colour: 0xF5792A, radius: 52, soft: 18),
        ring: GlowLayer(colour: purple, radius: 112, soft: 30)
    )

    static let near = GlowStage(
        halo: GlowLayer(colour: 0xF2701C, radius: 166, soft: 26),
        wash: GlowLayer(colour: purple, radius: 66, soft: 12),
        core: GlowLayer(colour: 0xF8873E, radius: 12, soft: 8, alpha: 0.7),
        ring: GlowLayer(colour: purple, radius: 74, soft: 24)
    )

    static let here = GlowStage(
        halo: GlowLayer(colour: 0xF26C18, radius: 150, soft: 24),
        wash: GlowLayer(colour: purple, radius: 72, soft: 7),
        core: GlowLayer(colour: purple, radius: 38, soft: 18, alpha: 0),
        ring: GlowLayer(colour: purple, radius: 76, soft: 12, alpha: 0.6)
    )

    static func stages(_ width: CGFloat) -> [(Double, GlowStage)] {
        // Orange arrives early: full by 11 ft, peach already by 14 ft.
        [(0, far(width)), (0.18, turning), (0.3, warming), (0.45, middle), (0.72, near), (1, here)]
    }

    /// The glow for a closeness (0 far, 1 right there).
    static func at(_ closeness: Double, width: CGFloat) -> GlowStage {
        let p = min(max(closeness, 0), 1)
        let stages = stages(width)
        var from = stages[0], to = stages[1]
        for (a, b) in zip(stages, stages.dropFirst()) where p >= a.0 {
            from = a; to = b
        }
        let x = min(max((p - from.0) / max(to.0 - from.0, 0.001), 0), 1)
        let t = x * x * (3 - 2 * x)
        func blend(_ a: GlowLayer, _ b: GlowLayer) -> GlowLayer {
            GlowLayer(colour: OKLab.mix(a.colour, b.colour, t),
                      radius: a.radius + (b.radius - a.radius) * t,
                      soft: a.soft + (b.soft - a.soft) * t,
                      alpha: a.alpha + (b.alpha - a.alpha) * t)
        }
        return GlowStage(halo: blend(from.1.halo, to.1.halo), wash: blend(from.1.wash, to.1.wash),
                         core: blend(from.1.core, to.1.core), ring: blend(from.1.ring, to.1.ring))
    }

    /// How far the glow reaches before it's just the page.
    var reach: CGFloat { halo.radius + halo.soft * 9 }

    /// The colour at a distance from the centre: the page, then each layer
    /// laid over it with its smooth falloff, mixed in OKLab.
    func colour(at d: CGFloat) -> UInt32 {
        func discShape(_ layer: GlowLayer) -> Double {
            1 / (1 + exp(Double((d - layer.radius) / max(layer.soft, 0.001))))
        }
        func ringShape(_ layer: GlowLayer) -> Double {
            let x = Double((d - layer.radius) / max(layer.soft, 0.001))
            return exp(-x * x)
        }
        var colour: UInt32 = 0xF7F7F7
        for (layer, shape) in [(halo, discShape(halo)), (wash, discShape(wash)), (core, discShape(core)), (ring, ringShape(ring))] {
            colour = OKLab.mix(colour, layer.colour, min(max(layer.alpha * shape, 0), 1))
        }
        return colour
    }

    /// The glow as fine gradient stops: sampled every couple of points, so
    /// the falloffs stay smooth curves with no visible kinks.
    var stops: [Gradient.Stop] {
        let count = 160
        return (0...count).map { i in
            let t = Double(i) / Double(count)
            let c = colour(at: reach * t)
            return Gradient.Stop(color: Color(red: Double((c >> 16) & 0xFF) / 255,
                                              green: Double((c >> 8) & 0xFF) / 255,
                                              blue: Double(c & 0xFF) / 255), location: t)
        }
    }
}

/// The glow, centred at a height on screen, with a faint grain over it so
/// the pale fades don't show steps.
struct FindGlowView: View {
    let stage: GlowStage
    /// The centre's height on screen, in global points.
    let centerY: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .global)
            ZStack {
                RadialGradient(
                    stops: stage.stops,
                    center: UnitPoint(x: 0.5, y: (centerY - frame.minY) / max(frame.height, 1)),
                    startRadius: 0,
                    endRadius: stage.reach
                )
                Grain.image
                    .resizable(resizingMode: .tile)
                    .blendMode(.softLight)
                    .opacity(0.08)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A tile of fine random grain, made once.
enum Grain {
    static let image: Image = {
        let size = 128
        var bytes = [UInt8](repeating: 0, count: size * size)
        var seed: UInt64 = 0x9E3779B97F4A7C15
        for i in bytes.indices {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            bytes[i] = UInt8(truncatingIfNeeded: seed >> 56)
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        let image = CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 8,
                            bytesPerRow: size, space: CGColorSpaceCreateDeviceGray(),
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                            provider: provider, decode: nil, shouldInterpolate: false,
                            intent: .defaultIntent)!
        return Image(decorative: image, scale: 2)
    }()
}

/// Colour blending in OKLab, so colours mix the way the eye sees them.
enum OKLab {
    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        let x = lab(a), y = lab(b)
        return hex((x.0 + (y.0 - x.0) * t, x.1 + (y.1 - x.1) * t, x.2 + (y.2 - x.2) * t))
    }

    private static func lab(_ hex: UInt32) -> (Double, Double, Double) {
        func lin(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let r = lin(Double((hex >> 16) & 0xFF) / 255), g = lin(Double((hex >> 8) & 0xFF) / 255), b = lin(Double(hex & 0xFF) / 255)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }

    private static func hex(_ lab: (Double, Double, Double)) -> UInt32 {
        let l = pow(lab.0 + 0.3963377774 * lab.1 + 0.2158037573 * lab.2, 3)
        let m = pow(lab.0 - 0.1055613458 * lab.1 - 0.0638541728 * lab.2, 3)
        let s = pow(lab.0 - 0.0894841775 * lab.1 - 1.2914855480 * lab.2, 3)
        func srgb(_ c: Double) -> UInt32 {
            let c = min(max(c, 0), 1)
            let v = c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1 / 2.4) - 0.055
            return UInt32((v * 255).rounded())
        }
        return srgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s) << 16
            | srgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s) << 8
            | srgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    }
}

/// Three dots after "FINDING" that light up one after another, with a faint
/// flicker, while it's searching. Still with Reduce Motion on.
struct FindingDots: View {
    let time: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 1) {
            ForEach(0..<3, id: \.self) { i in
                Text(".").opacity(reduceMotion ? 1 : brightness(i))
            }
        }
        .accessibilityHidden(true)
    }

    /// A wave across the dots every 1.2 s, with a slight shimmer on top.
    private func brightness(_ i: Int) -> Double {
        let phase = (time / 1.2 - Double(i) * 0.18).truncatingRemainder(dividingBy: 1)
        let wave = phase < 0.5 ? sin(phase * 2 * .pi) : 0
        let flicker = 0.08 * sin(time * 37 + Double(i) * 2.1)
        return min(max(0.2 + 0.8 * max(wave, 0) + flicker, 0.15), 1)
    }
}

/// The arrow in glass, frosted by `frost` (0 clear glass, 1 heavily frosted).
struct FrostedArrow: View {
    let frost: Double

    var body: some View {
        let shape = FindArrow()
        shape.fill(.ultraThinMaterial)
            .overlay(shape.fill(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.2)],
                                               startPoint: .top, endPoint: .bottom)))
            .overlay(shape.fill(.white.opacity(0.6 * frost)))
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.2)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1.2))
            .shadow(color: .black.opacity(0.08 + 0.06 * frost), radius: 14, y: 5)
    }
}

/// A frosted band along a circle, from straight ahead round to the bearing.
struct FrostedArc: View {
    let radius: CGFloat
    let bearing: Double

    var body: some View {
        let band = ArcBand(radius: radius, bearing: bearing, width: 16)
        Color.clear
            .frame(width: radius * 2 + 20, height: radius * 2 + 20)
            .background(.ultraThinMaterial, in: band)
            .overlay(band.fill(.white.opacity(0.35)))
            .overlay(band.stroke(.white.opacity(0.8), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.06), radius: 4, y: 1)
    }
}

struct ArcBand: Shape {
    let radius: CGFloat
    let bearing: Double
    let width: CGFloat

    func path(in rect: CGRect) -> Path {
        var arc = Path()
        arc.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: radius,
                   startAngle: .degrees(-90), endAngle: .degrees(-90 + bearing),
                   clockwise: bearing < 0)
        return arc.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round))
    }
}

// MARK: - Compass

/// The compass for one moment: the frosted arc and the dots on the ring,
/// the arrow in the middle. Fades out together when `isShown` turns off.
struct FindCompass: View {
    let radius: CGFloat
    let bearing: Double
    let frost: Double
    let isShown: Bool

    var body: some View {
        ZStack {
            FrostedArc(radius: radius, bearing: bearing)
            Circle()
                .fill(.white.opacity(0.7))
                .overlay(Circle().stroke(.white, lineWidth: 1))
                .frame(width: 14, height: 14)
                .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
                .offset(y: -radius)
            Circle()
                .fill(.white)
                .frame(width: 22, height: 22)
                .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                .offset(y: -radius)
                .rotationEffect(.degrees(bearing))
            FrostedArrow(frost: frost)
                .frame(width: FindArrow.size.width, height: FindArrow.size.height)
                .rotationEffect(.degrees(bearing))
        }
        .opacity(isShown ? 1 : 0)
        .animation(.easeOut(duration: 0.45), value: isShown)
        .accessibilityHidden(true)
    }
}

/// The glow for a closeness that eases between values, so a step in the
/// distance glides instead of jumping.
struct AnimatedFindGlow: View, Animatable {
    var closeness: Double
    let width: CGFloat
    let centerY: CGFloat

    nonisolated var animatableData: Double {
        get { closeness }
        set { closeness = newValue }
    }

    var body: some View {
        FindGlowView(stage: GlowStage.at(closeness, width: width), centerY: centerY)
    }
}
