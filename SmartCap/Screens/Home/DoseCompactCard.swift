import AchooDesignSystem
import SwiftUI

/// Today's dose on Home, laid out like the lock-screen Live Activity: status,
/// medication, progress and up to two buttons. Tapping it opens the full dose
/// sheet.
struct DoseCompactCard: View {
    let state: DoseState
    let medicationName: String
    let hasCap: Bool
    let onOpen: () -> Void
    let onPause: () -> Void
    let onRing: () -> Void
    let onTookIt: () -> Void
    let onCheckIn: () -> Void

    private static let quiet = BrandColor.onBrandSecondary

    private var content: DoseActivityAttributes.ContentState {
        DoseActivityAttributes.ContentState(state)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: BrandSpace.small) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: BrandSpace.tight) {
                    HStack(spacing: 10) {
                        glyph
                            .frame(width: 36, height: 36)
                            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.white, lineWidth: 1.5) }
                        status
                            .achooTypography(BrandType.fieldValue)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 6)
                        Text("\(state.pillsLeft) left")
                            .achooTypography(BrandType.lead)
                            .foregroundStyle(Self.quiet)
                            .contentTransition(.numericText(countsDown: true))
                            .fixedSize()
                    }

                    Text(medicationName)
                        .achooTypography(BrandType.lead)
                        .foregroundStyle(Self.quiet)
                        .lineLimit(1)

                    if hasCap {
                        DoseProgressDots(step: max(state.step, 1), showsLabels: false)
                            .padding(.vertical, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens today's dose")
            .accessibilityIdentifier("dose.card")

            buttons
        }
        .padding(BrandSpace.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColor.navy, in: RoundedRectangle(cornerRadius: BrandRadius.card))
        .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card))
        .onTapGesture(perform: onOpen)
        .animation(DS.Motion.springSnappy, value: state.pillsLeft)
        .animation(DS.Motion.fadeQuick, value: state.phase)
    }

    /// The status line. While paused it counts down to the next ring.
    @ViewBuilder
    private var status: some View {
        if state.phase == .paused, let until = state.pausedUntil {
            HStack(spacing: 4) {
                Text(content.statusText)
                Text(timerInterval: Date()...max(until, Date()), countsDown: true)
                    .monospacedDigit()
            }
        } else {
            Text(content.statusText)
        }
    }

    /// The cap, or a check once the dose is taken.
    @ViewBuilder
    private var glyph: some View {
        if state.phase == .taken {
            CheckShape()
                .stroke(.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .frame(width: 14, height: 11)
                .accessibilityHidden(true)
        } else {
            CapGlyph()
                .stroke(.white, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                .rotationEffect(.degrees(state.phase == .capOpen || state.phase == .pillOut ? -14 : 0))
                .frame(width: 22, height: 22)
                .overlay(alignment: .topTrailing) {
                    if state.phase == .ringing {
                        Circle().fill(BrandColor.accent).frame(width: 6, height: 6)
                    }
                }
                .accessibilityHidden(true)
        }
    }

    /// Up to two capsule buttons, by phase: the same set as the lock screen.
    @ViewBuilder
    private var buttons: some View {
        switch state.phase {
        case .upcoming, .aboutToTake:
            HStack(spacing: BrandSpace.tight) {
                if hasCap { capsule("Pause alert", action: onPause) }
                capsule("I took it", isPrimary: true, action: onTookIt)
            }
        case .ringing:
            if hasCap { capsule("Pause alert", action: onPause) } else { capsule("I took it", isPrimary: true, action: onTookIt) }
        case .paused:
            capsule("Ring now", isPrimary: true, action: onRing)
        case .taken:
            capsule("How are you feeling?", isPrimary: true, action: onCheckIn)
        case .capOpen, .pillOut, .away, .missed:
            EmptyView()
        }
    }

    private func capsule(_ title: String, isPrimary: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .achooTypography(BrandType.medium)
                .foregroundStyle(isPrimary ? BrandColor.ink : BrandColor.onBrand)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .frame(height: BrandSize.touch)
                .background(isPrimary ? BrandColor.accent : .clear, in: Capsule())
                .overlay { Capsule().strokeBorder(isPrimary ? .clear : BrandColor.onBrand, lineWidth: 1) }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// The full dose module, as a sheet that slides up over Home.
struct DoseSheet: View {
    @Environment(OnboardingModel.self) private var model

    let space: SpaceModel
    let spotID: String
    let actions: DoseModule.Actions

    var body: some View {
        ScrollView {
            DoseModule(
                state: model.dose.state,
                medicationName: model.medication?.nameWithStrength ?? "Your medication",
                space: space,
                spotID: spotID,
                hasCap: model.cap != nil,
                pauseLength: model.dose.pauseLength,
                actions: actions
            )
            .padding(.horizontal, BrandSpace.small)
            .padding(.top, BrandSpace.panel)
            .padding(.bottom, BrandSpace.page)
        }
        .background { AchooBackdrop(.brand) }
        .foregroundStyle(DS.Colour.ink)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.light)
    }
}
