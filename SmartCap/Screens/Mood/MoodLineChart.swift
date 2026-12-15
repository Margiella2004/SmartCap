import AchooDesignSystem
import SwiftUI

/// The mood line for a run of days. Days with no check-in leave a gap.
struct MoodLineChart: View {
    /// One value per day, `nil` where there was no check-in.
    let values: [Int?]
    var todayIndex: Int?
    var selected: Int?
    var onSelect: ((Int) -> Void)?
    var drawDuration = 0.6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let step = values.count > 1 ? size.width / CGFloat(values.count - 1) : 0
            let point: (Int, Int) -> CGPoint = { index, value in
                CGPoint(x: CGFloat(index) * step, y: size.height * (1 - CGFloat(value - 1) / 4))
            }

            ZStack {
                // Five faint levels.
                ForEach(0..<5, id: \.self) { level in
                    Rectangle().fill(DS.Colour.line.opacity(0.6)).frame(height: 1)
                        .position(x: size.width / 2, y: size.height * CGFloat(level) / 4)
                }
                if let todayIndex, values.indices.contains(todayIndex) {
                    Path { path in
                        path.move(to: CGPoint(x: CGFloat(todayIndex) * step, y: 0))
                        path.addLine(to: CGPoint(x: CGFloat(todayIndex) * step, y: size.height))
                    }
                    .stroke(DS.Colour.inkTertiary, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                }
                if values.allSatisfy({ $0 == nil }) {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: size.height / 2))
                        path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                    }
                    .stroke(DS.Colour.inkTertiary, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                } else {
                    Path { path in
                        var isDrawing = false
                        for (index, value) in values.enumerated() {
                            guard let value else {
                                isDrawing = false
                                continue
                            }
                            if isDrawing { path.addLine(to: point(index, value)) } else { path.move(to: point(index, value)) }
                            isDrawing = true
                        }
                    }
                    .trim(from: 0, to: progress)
                    .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                    ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                        if let value {
                            let isSelected = selected == index
                            Circle()
                                .fill(DS.Colour.ink)
                                .frame(width: isSelected ? 14 : 10, height: isSelected ? 14 : 10)
                                .frame(width: BrandSize.touch, height: BrandSize.touch)
                                .contentShape(Rectangle())
                                .onTapGesture { onSelect?(index) }
                                .position(point(index, value))
                                .opacity(progress > 0.05 ? 1 : 0)
                                .accessibilityHidden(onSelect == nil)
                                .accessibilityLabel("Day \(index + 1), \(MoodWords.mood[value - 1])")
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                }
            }
        }
        .animation(DS.Motion.springSnappy, value: selected)
        .onAppear {
            if reduceMotion {
                progress = 1
            } else {
                withAnimation(.easeOut(duration: DS.Motion.seconds(drawDuration))) { progress = 1 }
            }
        }
    }
}
