import SwiftUI

/// The cap seen from the side: a lid with grip ridges.
struct CapGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var path = Path()
        let lid = CGRect(x: rect.minX + w * 0.12, y: rect.minY + h * 0.28, width: w * 0.76, height: h * 0.44)
        path.addRoundedRect(in: lid, cornerSize: CGSize(width: w * 0.1, height: w * 0.1))
        for step in 1...4 {
            let x = lid.minX + lid.width * CGFloat(step) / 5
            path.move(to: CGPoint(x: x, y: lid.minY + lid.height * 0.3))
            path.addLine(to: CGPoint(x: x, y: lid.maxY - lid.height * 0.2))
        }
        return path
    }
}

/// A pill bottle with its cap, drawn in outline.
struct BottleGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var path = Path()
        // Cap.
        path.addRoundedRect(
            in: CGRect(x: rect.minX + w * 0.2, y: rect.minY + h * 0.06, width: w * 0.6, height: h * 0.2),
            cornerSize: CGSize(width: w * 0.06, height: w * 0.06)
        )
        // Body.
        path.addRoundedRect(
            in: CGRect(x: rect.minX + w * 0.26, y: rect.minY + h * 0.3, width: w * 0.48, height: h * 0.64),
            cornerSize: CGSize(width: w * 0.1, height: w * 0.1)
        )
        // Label lines.
        for line in [0.52, 0.66] {
            path.move(to: CGPoint(x: rect.minX + w * 0.36, y: rect.minY + h * line))
            path.addLine(to: CGPoint(x: rect.minX + w * 0.64, y: rect.minY + h * line))
        }
        return path
    }
}

struct CheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.36, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}

/// The four-node progress line, still: for the lock screen and Dynamic Island.
struct DoseProgressDots: View {
    /// 1...3 under way, 4 complete.
    let step: Int
    var done: Color = .white
    var rest: Color = .white.opacity(0.3)
    var showsLabels = true

    static let labels = ["Reminder", "Open", "Pill out", "Closed"]

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { proxy in
                let column = proxy.size.width / 4
                let span = column * 3
                let fraction = CGFloat(min(max(step - 1, 0), 3)) / 3
                ZStack(alignment: .leading) {
                    Capsule().fill(rest).frame(width: span, height: 2).offset(x: column / 2)
                    Capsule().fill(done).frame(width: span * fraction, height: 2).offset(x: column / 2)
                    HStack(spacing: 0) {
                        ForEach(1...4, id: \.self) { index in
                            let isDone = step >= 4 || index < step
                            let isCurrent = index == step && step < 4
                            Circle()
                                .fill(isDone || isCurrent ? done : rest)
                                .frame(width: isCurrent ? 14 : 10, height: isCurrent ? 14 : 10)
                                .frame(width: column)
                        }
                    }
                }
                .frame(height: 14)
            }
            .frame(height: 14)

            if showsLabels {
                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { index in
                        Text(Self.labels[index])
                            .font(.system(size: 11))
                            .foregroundStyle(index < step ? done : rest)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue(step >= 4 ? "Complete" : "Step \(max(step, 1)) of 4, \(Self.labels[max(step, 1) - 1])")
    }
}
