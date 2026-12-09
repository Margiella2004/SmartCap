import AchooDesignSystem
import SwiftUI

/// "Reminder → Open → Pill out → Closed": four nodes on a track. When the step
/// advances, the track fills first and then the next node pops in.
struct DoseProgressLine: View {
    /// 0 before the reminder, 1...3 while under way, 4 when complete.
    let step: Int

    static let labels = ["Reminder", "Open", "Pill out", "Closed"]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var trackStep: Int
    @State private var nodeStep: Int
    @State private var poppingNode = 0
    @State private var advance: Task<Void, Never>?

    init(step: Int) {
        self.step = step
        _trackStep = State(initialValue: step)
        _nodeStep = State(initialValue: step)
    }

    var body: some View {
        VStack(spacing: BrandSpace.segment) {
            GeometryReader { proxy in
                let column = proxy.size.width / 4
                let span = column * 3
                ZStack(alignment: .leading) {
                    Capsule().fill(DS.Colour.line)
                        .frame(width: span, height: 2)
                        .offset(x: column / 2)
                    Capsule().fill(DS.Colour.ink)
                        .frame(width: span * trackFraction, height: 2)
                        .offset(x: column / 2)
                    HStack(spacing: 0) {
                        ForEach(1...4, id: \.self) { index in
                            node(index).frame(width: column)
                        }
                    }
                }
                .frame(height: 14)
            }
            .frame(height: 14)

            HStack(spacing: 0) {
                ForEach(1...4, id: \.self) { index in
                    Text(Self.labels[index - 1])
                        .achooTypography(BrandType.progress)
                        .foregroundStyle(index <= nodeStep ? DS.Colour.ink : DS.Colour.inkSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .onChange(of: step) { _, new in move(to: new) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue(accessibilityValue)
    }

    private var trackFraction: CGFloat {
        CGFloat(min(max(trackStep - 1, 0), 3)) / 3
    }

    @ViewBuilder
    private func node(_ index: Int) -> some View {
        let isDone = nodeStep == 4 || index < nodeStep
        let isCurrent = index == nodeStep && nodeStep < 4
        ZStack {
            if isCurrent {
                Circle().fill(DS.Colour.ink).frame(width: 14, height: 14)
                Circle().strokeBorder(DS.Colour.inverse, lineWidth: 3).frame(width: 10, height: 10)
            } else {
                Circle().fill(isDone ? DS.Colour.ink : DS.Colour.line).frame(width: 10, height: 10)
            }
        }
        .scaleEffect(poppingNode == index ? 0.6 : 1)
    }

    private func move(to new: Int) {
        advance?.cancel()
        guard !reduceMotion, new > nodeStep else {
            withAnimation(DS.Motion.crossfade) {
                trackStep = new
                nodeStep = new
            }
            return
        }
        withAnimation(DS.Motion.easeInOut(0.35)) { trackStep = new }
        advance = Task {
            do { try await Task.sleep(for: .seconds(DS.Motion.seconds(0.35))) } catch { return }
            nodeStep = new
            poppingNode = min(new, 4)
            do { try await Task.sleep(for: .milliseconds(20)) } catch { return }
            withAnimation(DS.Motion.springSnappy) { poppingNode = 0 }
        }
    }

    private var accessibilityValue: String {
        switch step {
        case ...0: "Not started"
        case 4...: "Complete"
        default: "Step \(step) of 4, \(Self.labels[step - 1])"
        }
    }
}
