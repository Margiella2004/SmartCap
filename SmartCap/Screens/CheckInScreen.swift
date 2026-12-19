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

