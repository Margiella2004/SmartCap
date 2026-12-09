import AchooDesignSystem
import SwiftUI

/// Locate, Cap, and Ring or Pause: three round buttons with a caption under each.
struct DoseActionRow: View {
    let state: DoseState
    let pauseLength: TimeInterval
    let onLocate: () -> Void
    let onCap: () -> Void
    let onRing: () -> Void
    let onPause: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            RoundAction(caption: "Locate", action: onLocate) {
                Image(systemName: "mappin")
            }
            RoundAction(caption: "Cap", action: onCap) {
                CapGlyph()
                    .stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    .frame(width: 26, height: 26)
            }
            ringButton
        }
    }

    @ViewBuilder
    private var ringButton: some View {
        switch state.phase {
        case .ringing:
            if state.canPause {
                RoundAction(caption: "Pause", isInverted: true, action: onPause) {
                    Image(systemName: "pause.fill")
                }
            } else {
                RoundAction(caption: "Paused twice", isEnabled: false, action: {}) {
                    Image(systemName: "bell.slash")
                }
            }
        case .paused:
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                let remaining = max((state.pausedUntil ?? timeline.date).timeIntervalSince(timeline.date), 0)
                RoundAction(
                    caption: Self.countdown(remaining),
                    ring: pauseLength > 0 ? remaining / pauseLength : 0,
                    accessibilityLabel: "Alert paused. Ring now",
                    action: onRing
                ) {
                    Image(systemName: "bell.slash")
                }
            }
        case .upcoming, .aboutToTake:
            RoundAction(caption: "Ring cap", isEnabled: state.isCapConnected, action: onRing) {
                Image(systemName: "bell")
            }
        case .capOpen, .pillOut, .taken, .missed, .away:
            RoundAction(caption: "Ring cap", isEnabled: false, action: {}) {
                Image(systemName: "bell")
            }
        }
    }

    /// "9:42"
    static func countdown(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return "\(total / 60):" + String(format: "%02d", total % 60)
    }
}

private struct RoundAction<Icon: View>: View {
    let caption: String
    var isInverted = false
    var isEnabled = true
    /// 0...1: how much of the circular countdown ring is left. `nil` for none.
    var ring: Double?
    var accessibilityLabel: String?
    let action: () -> Void
    @ViewBuilder let icon: Icon

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            VStack(spacing: BrandSpace.segment) {
                icon
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(foreground)
                    .frame(width: 56, height: 56)
                    .background(isInverted ? DS.Colour.ink : BrandColor.quiet, in: Circle())
                    .overlay { Circle().strokeBorder(isInverted ? DS.Colour.ink : DS.Colour.line) }
                    .overlay {
                        if let ring {
                            Circle()
                                .trim(from: 0, to: min(max(ring, 0), 1))
                                .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .padding(-4)
                                .animation(.linear(duration: 1), value: ring)
                        }
                    }
                Text(caption)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(isEnabled ? DS.Colour.inkSecondary : DS.Colour.inkTertiary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(RoundActionStyle())
        .disabled(!isEnabled)
        .accessibilityLabel(accessibilityLabel ?? caption)
    }

    private var foreground: Color {
        if !isEnabled { return DS.Colour.inkTertiary }
        return isInverted ? DS.Colour.inverse : DS.Colour.ink
    }
}

/// Presses in to 0.94 and springs back.
private struct RoundActionStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.7 : 1)
            .animation(DS.Motion.springSnappy, value: configuration.isPressed)
    }
}
