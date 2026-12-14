import ActivityKit
import AchooDesignSystem
import AppIntents
import SwiftUI
import WidgetKit

@main
struct SmartCapWidgetsBundle: WidgetBundle {
    var body: some Widget {
        DoseLiveActivity()
    }
}

private typealias WidgetBrand = AchooTokens.Palette

struct DoseLiveActivity: Widget {
    static let doseURL = URL(string: "smartcap://dose")!
    static let checkInURL = URL(string: "smartcap://checkin")!

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DoseActivityAttributes.self) { context in
            DoseLockScreenView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(WidgetBrand.navy)
                .activitySystemActionForegroundColor(.white)
                .widgetURL(Self.doseURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    DoseGlyph(phase: context.state.phase, size: 28)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.pillsLeft) left")
                        .font(.system(size: 15))
                        .foregroundStyle(WidgetBrand.onBrandSecondary)
                        .contentTransition(.numericText())
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    DoseStatusText(state: context.state)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        DoseProgressDots(step: context.state.step, showsLabels: false)
                        DoseActivityButtons(state: context.state)
                    }
                }
            } compactLeading: {
                DoseGlyph(phase: context.state.phase, size: 20)
            } compactTrailing: {
                if context.state.phase == .paused, let until = context.state.pausedUntil {
                    Text(timerInterval: Date()...max(until, Date()), countsDown: true)
                        .monospacedDigit()
                        .frame(maxWidth: 44)
                } else {
                    Text(context.state.compactText)
                }
            } minimal: {
                DoseGlyph(phase: context.state.phase, size: 18)
            }
            .widgetURL(Self.doseURL)
            .keylineTint(WidgetBrand.accent)
        }
    }
}

/// Lock screen: status, the medication (if allowed), progress, and up to two buttons.
struct DoseLockScreenView: View {
    let attributes: DoseActivityAttributes
    let state: DoseActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                DoseGlyph(phase: state.phase, size: 22)
                    .frame(width: 36, height: 36)
                    .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.white, lineWidth: 1.5) }
                DoseStatusText(state: state)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 6)
                Text("\(state.pillsLeft) left")
                    .font(.system(size: 15))
                    .foregroundStyle(WidgetBrand.onBrandSecondary)
                    .contentTransition(.numericText())
            }

            // In the last 15 minutes the line says when the window closes.
            Text(state.closingSoon == true && state.phase != .taken
                ? "Window closes at \(DoseActivityAttributes.ContentState.clock(state.closesAt))"
                : (state.showName ? attributes.medicationName : "\(attributes.windowLabel) dose"))
                .font(.system(size: 15))
                .foregroundStyle(WidgetBrand.onBrandSecondary)

            DoseProgressDots(step: state.step, showsLabels: false)
                .padding(.vertical, 2)

            DoseActivityButtons(state: state)
        }
        .padding(16)
    }
}

/// The status line. While paused it counts down to the next ring.
struct DoseStatusText: View {
    let state: DoseActivityAttributes.ContentState

    var body: some View {
        if state.phase == .paused, let until = state.pausedUntil {
            HStack(spacing: 4) {
                Text(state.statusText)
                Text(timerInterval: Date()...max(until, Date()), countsDown: true)
                    .monospacedDigit()
            }
        } else {
            Text(state.statusText)
        }
    }
}

/// The cap, or a check once the dose is taken.
struct DoseGlyph: View {
    let phase: DoseState.Phase
    let size: CGFloat

    var body: some View {
        Group {
            if phase == .taken {
                CheckShape()
                    .stroke(.white, style: StrokeStyle(lineWidth: size * 0.12, lineCap: .round, lineJoin: .round))
                    .padding(size * 0.22)
            } else {
                CapGlyph()
                    .stroke(.white, style: StrokeStyle(lineWidth: max(size * 0.07, 1.2), lineCap: .round, lineJoin: .round))
                    .rotationEffect(.degrees(phase == .capOpen || phase == .pillOut ? -14 : 0))
                    .overlay(alignment: .topTrailing) {
                        if phase == .ringing {
                            Circle().fill(WidgetBrand.accent).frame(width: size * 0.28, height: size * 0.28)
                        }
                    }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Up to two capsule buttons, by phase.
struct DoseActivityButtons: View {
    let state: DoseActivityAttributes.ContentState

    var body: some View {
        switch state.phase {
        case .upcoming, .aboutToTake:
            HStack(spacing: 8) {
                Button(intent: PauseAlertIntent()) { label("Pause alert") }
                Button(intent: TookItIntent()) { label("I took it") }
            }
            .buttonStyle(.plain)
        case .ringing:
            Button(intent: PauseAlertIntent()) { label("Pause alert") }
                .buttonStyle(.plain)
        case .paused:
            Button(intent: RingNowIntent()) { label("Ring now") }
                .buttonStyle(.plain)
        case .taken:
            Link(destination: DoseLiveActivity.checkInURL) { label("How are you feeling?") }
        case .away:
            Button(intent: RemindLaterIntent()) { label("Remind me later") }
                .buttonStyle(.plain)
        case .capOpen, .pillOut, .missed:
            EmptyView()
        }
    }

    private func label(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .overlay { Capsule().strokeBorder(.white, lineWidth: 1) }
            .contentShape(Rectangle())
    }
}

// MARK: Previews of every phase, in all four presentations

extension DoseActivityAttributes {
    static let preview = DoseActivityAttributes(medicationName: "Sertraline 50 mg", windowLabel: "Morning")
}

extension DoseActivityAttributes.ContentState {
    static func preview(_ phase: DoseState.Phase, showName: Bool = false) -> Self {
        let now = Date()
        return Self(
            phase: phase,
            pillsLeft: phase.hasPillOut ? 24 : 25,
            takenAt: phase == .taken ? now : nil,
            pausedUntil: phase == .paused ? now.addingTimeInterval(582) : nil,
            step: max(phase.step, 1),
            showName: showName,
            closesAt: now.addingTimeInterval(2 * 3600)
        )
    }
}

#Preview("Lock screen", as: .content, using: DoseActivityAttributes.preview) {
    DoseLiveActivity()
} contentStates: {
    DoseActivityAttributes.ContentState.preview(.aboutToTake)
    DoseActivityAttributes.ContentState.preview(.ringing)
    DoseActivityAttributes.ContentState.preview(.paused)
    DoseActivityAttributes.ContentState.preview(.capOpen)
    DoseActivityAttributes.ContentState.preview(.pillOut)
    DoseActivityAttributes.ContentState.preview(.taken, showName: true)
    DoseActivityAttributes.ContentState.preview(.away)
}

#Preview("Island compact", as: .dynamicIsland(.compact), using: DoseActivityAttributes.preview) {
    DoseLiveActivity()
} contentStates: {
    DoseActivityAttributes.ContentState.preview(.aboutToTake)
    DoseActivityAttributes.ContentState.preview(.ringing)
    DoseActivityAttributes.ContentState.preview(.paused)
    DoseActivityAttributes.ContentState.preview(.capOpen)
    DoseActivityAttributes.ContentState.preview(.pillOut)
    DoseActivityAttributes.ContentState.preview(.taken)
    DoseActivityAttributes.ContentState.preview(.away)
}

#Preview("Island minimal", as: .dynamicIsland(.minimal), using: DoseActivityAttributes.preview) {
    DoseLiveActivity()
} contentStates: {
    DoseActivityAttributes.ContentState.preview(.aboutToTake)
    DoseActivityAttributes.ContentState.preview(.ringing)
    DoseActivityAttributes.ContentState.preview(.paused)
    DoseActivityAttributes.ContentState.preview(.capOpen)
    DoseActivityAttributes.ContentState.preview(.pillOut)
    DoseActivityAttributes.ContentState.preview(.taken)
    DoseActivityAttributes.ContentState.preview(.away)
}

#Preview("Island expanded", as: .dynamicIsland(.expanded), using: DoseActivityAttributes.preview) {
    DoseLiveActivity()
} contentStates: {
    DoseActivityAttributes.ContentState.preview(.aboutToTake)
    DoseActivityAttributes.ContentState.preview(.ringing)
    DoseActivityAttributes.ContentState.preview(.paused)
    DoseActivityAttributes.ContentState.preview(.capOpen)
    DoseActivityAttributes.ContentState.preview(.pillOut)
    DoseActivityAttributes.ContentState.preview(.taken)
    DoseActivityAttributes.ContentState.preview(.away)
}
