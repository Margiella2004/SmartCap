import AchooDesignSystem
import SwiftUI

/// A three-stop slider: a tall capsule track, a round knob that follows the
/// finger and snaps to the nearest stop, and a label under each stop.
struct StopSlider: View {
    let labels: [String]
    let systemImage: String
    @Binding var selection: Int
    /// The knob's position while it is dragged, 0...1.
    var onDrag: (Double) -> Void = { _ in }
    /// The stop the knob has just snapped to.
    var onSnap: (Int) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragFraction: Double?
    @State private var lastStop: Int?

    private let knob: CGFloat = 56
    private var stops: Int { max(labels.count, 2) }

    private var fraction: Double {
        dragFraction ?? Double(selection) / Double(stops - 1)
    }

    var body: some View {
        VStack(spacing: BrandSpace.tight) {
            GeometryReader { proxy in
                let travel = max(proxy.size.width - knob, 1)
                ZStack(alignment: .leading) {
                    Rectangle().fill(DS.Colour.line)
                    Rectangle().fill(DS.Colour.ink)
                        .frame(width: knob / 2 + travel * fraction + knob / 2)
                    Image(systemName: systemImage)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(DS.Colour.inverse)
                        .frame(width: knob, height: knob)
                        .background(DS.Colour.ink, in: Circle())
                        .overlay { Circle().strokeBorder(DS.Colour.inverse, lineWidth: 3) }
                        .offset(x: travel * fraction)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let next = min(max((value.location.x - knob / 2) / travel, 0), 1)
                            dragFraction = next
                            onDrag(next)
                            let stop = Int((next * Double(stops - 1)).rounded())
                            if stop != lastStop {
                                if lastStop != nil { Haptics.play(.sliderStop) }
                                lastStop = stop
                            }
                        }
                        .onEnded { _ in
                            let stop = Int(((dragFraction ?? fraction) * Double(stops - 1)).rounded())
                            lastStop = nil
                            withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springSnappy) {
                                dragFraction = nil
                                selection = stop
                            }
                            onDrag(Double(stop) / Double(stops - 1))
                            onSnap(stop)
                        }
                )
            }
            .frame(height: knob)

            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { index in
                    Text(labels[index])
                        .achooTypography(index == selection ? BrandType.strong : BrandType.metadata)
                        .foregroundStyle(index == selection ? DS.Colour.ink : DS.Colour.inkSecondary)
                        .frame(
                            maxWidth: .infinity,
                            alignment: index == 0 ? .leading : (index == labels.count - 1 ? .trailing : .center)
                        )
                }
            }
            .padding(.horizontal, BrandSpace.tight)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(labels.joined(separator: ", "))
        .accessibilityValue(labels.indices.contains(selection) ? labels[selection] : "")
        .accessibilityAdjustableAction { direction in
            let next = selection + (direction == .increment ? 1 : -1)
            guard labels.indices.contains(next) else { return }
            selection = next
            Haptics.play(.sliderStop)
            onDrag(Double(next) / Double(stops - 1))
            onSnap(next)
        }
    }
}
