import AchooDesignSystem
import SwiftUI

enum Mood: Int, CaseIterable {
    case veryLow = 1, low, okay, good, great

    var title: String { MoodWords.mood[rawValue - 1] }
}

/// The small, still mood face for lists and the week strip.
struct MoodFace: Shape {
    let mood: Mood

    func path(in rect: CGRect) -> Path {
        MoodFaceShape(value: Double(mood.rawValue), drawsOutline: false).path(in: rect)
    }
}

/// The face: two dot eyes and a mouth that bends from a deep frown to a wide
/// smile as `value` runs from 1 to 5. Drawn, not emoji, so it can morph.
struct MoodFaceShape: Shape {
    /// 1 very low … 5 great. Any value in between.
    var value: Double
    var drawsOutline = true

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let bend = CGFloat(min(max(value, 1), 5) - 3) / 2 // -1 … 1
        var path = Path()
        if drawsOutline {
            path.addEllipse(in: CGRect(x: centre.x - side / 2, y: centre.y - side / 2, width: side, height: side)
                .insetBy(dx: 1, dy: 1))
        }
        // The eyes narrow a little at "very low".
        let eye = max(side * 0.045, 1.1)
        let squint = 1 - 0.45 * max(-bend - 0.5, 0) * 2
        for x in [centre.x - side * 0.17, centre.x + side * 0.17] {
            path.addEllipse(in: CGRect(
                x: x - eye / 2, y: centre.y - side * 0.13 - eye * squint / 2, width: eye, height: eye * squint
            ))
        }
        let half = side * (0.17 + 0.05 * abs(bend))
        let mouthY = centre.y + side * 0.14 - bend * side * 0.03
        path.move(to: CGPoint(x: centre.x - half, y: mouthY))
        path.addQuadCurve(
            to: CGPoint(x: centre.x + half, y: mouthY),
            control: CGPoint(x: centre.x, y: mouthY + bend * side * 0.26)
        )
        return path
    }
}

/// A drawn face at any size, with its stroke scaled to match.
struct MoodFaceView: View {
    var value: Double
    var size: CGFloat = 28
    var isDashed = false

    var body: some View {
        Group {
            if isDashed {
                Circle()
                    .strokeBorder(DS.Colour.inkTertiary, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            } else {
                MoodFaceShape(value: value)
                    .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: max(size / 48, 1.3), lineCap: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A five-stop slider: continuous while dragging, snapping to a stop on release.
struct FiveStopSlider: View {
    /// 1…5 once set; `nil` until the person touches it.
    @Binding var value: Int?
    /// The knob's position while it is dragged, 1…5.
    var onDrag: (Double) -> Void = { _ in }
    let words: [String]
    let lowLabel: String
    let highLabel: String
    let label: String

    @State private var drag: Double?
    @State private var lastStop: Int?

    private let knob: CGFloat = 28

    var body: some View {
        let position = drag ?? Double(value ?? 3)
        let isSet = value != nil || drag != nil

        VStack(spacing: 6) {
            GeometryReader { proxy in
                let travel = max(proxy.size.width - knob, 1)
                let x = travel * CGFloat((position - 1) / 4)
                ZStack(alignment: .leading) {
                    Rectangle().fill(DS.Colour.line).frame(height: 4).padding(.horizontal, knob / 2)
                    Rectangle().fill(DS.Colour.ink)
                        .frame(width: isSet ? x : 0, height: 4)
                        .padding(.leading, knob / 2)
                    ForEach(0..<5, id: \.self) { stop in
                        Circle()
                            .fill(isSet && Double(stop + 1) <= position ? DS.Colour.ink : DS.Colour.line)
                            .frame(width: 10, height: 10)
                            .offset(x: travel * CGFloat(stop) / 4 + knob / 2 - 5)
                    }
                    Circle()
                        .fill(DS.Colour.ink)
                        .overlay { Circle().strokeBorder(DS.Colour.inverse, lineWidth: 3) }
                        .frame(width: knob, height: knob)
                        .opacity(isSet ? 1 : 0.3)
                        .offset(x: x)
                }
                .frame(height: BrandSize.touch)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            let fraction = min(max((gesture.location.x - knob / 2) / travel, 0), 1)
                            let next = 1 + Double(fraction) * 4
                            drag = next
                            onDrag(next)
                            let stop = Int(next.rounded())
                            if stop != lastStop {
                                if lastStop != nil { Haptics.play(.sliderStop) }
                                lastStop = stop
                            }
                        }
                        .onEnded { _ in
                            let stop = Int((drag ?? 3).rounded())
                            withAnimation(DS.Motion.springSnappy) {
                                value = stop
                                drag = nil
                            }
                            onDrag(Double(stop))
                            lastStop = nil
                        }
                )
            }
            .frame(height: BrandSize.touch)

            HStack {
                Text(lowLabel).captionStyle()
                Spacer()
                Text(highLabel).captionStyle()
            }
        }
        .animation(DS.Motion.springSnappy, value: isSet)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(MoodWords.word(words, value) ?? "Not set")
        .accessibilityAdjustableAction { direction in
            let current = value ?? 3
            value = direction == .increment ? min(current + 1, 5) : max(current - 1, 1)
            onDrag(Double(value ?? 3))
        }
    }
}
