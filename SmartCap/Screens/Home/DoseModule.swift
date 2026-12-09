import AchooDesignSystem
import SwiftUI

/// Today's dose on Home. One card that never jumps: far from the bottle it
/// shows where the bottle is; next to it, it shows the cap and what to do.
struct DoseModule: View {
    struct Actions {
        var locate: () -> Void
        var openCap: () -> Void
        var ring: () -> Void
        var pause: () -> Void
        var tookIt: () -> Void
        var undo: () -> Void
        var checkIn: () -> Void
    }

    let state: DoseState
    let medicationName: String
    /// The scanned home and the bottle's surface, when there is one.
    let space: SpaceModel
    let spotID: String
    let hasCap: Bool
    let pauseLength: TimeInterval
    let actions: Actions

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var shared
    @State private var isClose: Bool
    @State private var isCollapsed: Bool
    @State private var showsCloseBadge = false
    @State private var badgeTask: Task<Void, Never>?
    @State private var collapseTask: Task<Void, Never>?

    private enum Mode: Equatable { case full, taken, missed }

    static let heroType = AchooTypeToken(.forum, 28, 31, tracking: -0.4, relativeTo: .title)

    init(
        state: DoseState, medicationName: String, space: SpaceModel, spotID: String,
        hasCap: Bool, pauseLength: TimeInterval, actions: Actions
    ) {
        self.state = state
        self.medicationName = medicationName
        self.space = space
        self.spotID = spotID
        self.hasCap = hasCap
        self.pauseLength = pauseLength
        self.actions = actions
        _isClose = State(initialValue: hasCap && state.proximity == .near)
        _isCollapsed = State(initialValue: state.phase == .taken)
    }

    private var mode: Mode {
        if state.phase == .missed { return .missed }
        if state.phase == .taken, isCollapsed { return .taken }
        return .full
    }

    private var layoutMotion: Animation {
        reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard
    }

    var body: some View {
        VStack(spacing: 0) {
            switch mode {
            case .full: full
            case .taken: takenCard.transition(.opacity)
            case .missed: missedCard.transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .background(DS.Colour.card)
        .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card))
        .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(BrandColor.cardBorder) }
        .shadow(color: AchooTokens.Depth.card.color, radius: AchooTokens.Depth.card.radius, y: AchooTokens.Depth.card.y)
        .animation(layoutMotion, value: mode)
        .onChange(of: state.proximity) { _, proximity in proximityChanged(proximity) }
        .onChange(of: hasCap) { _, _ in proximityChanged(state.proximity) }
        .onChange(of: state.phase) { old, new in phaseChanged(from: old, to: new) }
    }

    // MARK: Far and close

    private var isAway: Bool { state.phase == .away }

    private var full: some View {
        VStack(spacing: 0) {
            if !isClose {
                SpotHeader(space: space, objectID: spotID, label: spotLabel, isDimmed: isAway)
                    .frame(height: 220)
                    .transition(headerTransition)
            }

            VStack(spacing: 0) {
                if let warning = state.warning {
                    WarningLine(text: warning.text)
                        .padding(.bottom, BrandSpace.small)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -8)))
                        .id(warning)
                }

                if isClose {
                    capHeader
                        .transition(capHeaderTransition)
                }

                hero
                    .padding(.top, isClose ? BrandSpace.medium : 0)

                if isClose {
                    countRow
                        .padding(.top, BrandSpace.tight)
                        .transition(.opacity)
                } else {
                    medicationRow
                        .padding(.top, BrandSpace.small)
                        .transition(.opacity)
                }

                if hasCap {
                    DoseProgressLine(step: state.step)
                        .padding(.top, BrandSpace.medium)
                }

                if !isClose {
                    Text(timeLine)
                        .secondaryStyle()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, BrandSpace.small)
                        .transition(.opacity)
                }

                if hasCap {
                    DoseActionRow(
                        state: state,
                        pauseLength: pauseLength,
                        onLocate: actions.locate,
                        onCap: actions.openCap,
                        onRing: actions.ring,
                        onPause: actions.pause
                    )
                    .padding(.top, BrandSpace.panel)
                }

                if state.phase != .taken {
                    Button(action: actions.tookIt) {
                        Text("I took it").secondaryStyle().underline()
                            .frame(minWidth: 120, minHeight: BrandSize.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, BrandSpace.micro)
                }
            }
            .padding(.horizontal, DS.Space.cardPadding)
            .padding(.top, DS.Space.cardPadding)
            .padding(.bottom, BrandSpace.small)
            .animation(DS.Motion.fadeIn, value: state.warning)
        }
    }

    /// Slides up and away while it fades and its space closes.
    private var headerTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .modifier(
                active: HeaderSlide(offset: -40, opacity: 0, scale: 0.96),
                identity: HeaderSlide(offset: 0, opacity: 1, scale: 1)
            ),
            removal: .modifier(
                active: HeaderSlide(offset: -40, opacity: 0, scale: 0.96),
                identity: HeaderSlide(offset: 0, opacity: 1, scale: 1)
            )
            .animation(DS.Motion.easeInOut(0.35))
        )
    }

    private var capHeaderTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .opacity.animation(DS.Motion.fadeIn.delay(DS.Motion.seconds(0.12))),
            removal: .opacity.animation(DS.Motion.fadeQuick)
        )
    }

    private var capHeader: some View {
        VStack(spacing: BrandSpace.small) {
            Text("You're close")
                .achooTypography(BrandType.metadata)
                .foregroundStyle(DS.Colour.ink)
                .padding(.horizontal, BrandSpace.small)
                .frame(height: 28)
                .background(BrandColor.successSurface, in: Capsule())
                .opacity(showsCloseBadge ? 1 : 0)
                .accessibilityHidden(!showsCloseBadge)
            CapPhaseView(phase: state.phase)
                .matchedGeometryEffect(id: "cap", in: shared)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 180)
    }

    private var hero: some View {
        ZStack {
            Text(heroText)
                .achooTypography(Self.heroType)
                .foregroundStyle(DS.Colour.ink)
                .multilineTextAlignment(isClose ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: isClose ? .center : .leading)
                .id(heroText)
                .transition(heroTransition)
        }
        .animation(DS.Motion.fadeQuick, value: heroText)
        .accessibilityAddTraits(.isHeader)
    }

    /// A line leaves upward as the next arrives from just below.
    private var heroTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 8))
                .animation(DS.Motion.fadeIn.delay(DS.Motion.seconds(0.1))),
            removal: .opacity.combined(with: .offset(y: -8))
                .animation(DS.Motion.fadeQuick)
        )
    }

    private var heroText: String {
        if isClose {
            switch state.phase {
            case .upcoming: return "Your dose is coming up"
            case .aboutToTake: return "Take your medication"
            case .ringing: return "Your cap is ringing"
            case .paused: return "Alert paused"
            case .capOpen: return "Take one pill"
            case .pillOut: return "Close your cap"
            case .taken: return "Taken at \(DoseFormat.time(state.takenAt ?? Date()))"
            case .away: return "Take it when you're home"
            case .missed: return "You missed this morning's dose"
            }
        }
        if isAway { return "Take it when you're home" }
        if state.phase == .taken { return "Taken at \(DoseFormat.time(state.takenAt ?? Date()))" }
        if state.proximity == .outOfRange { return "Your medication is at home" }
        return "Your medication is on the \(state.spotName.lowercased())"
    }

    private var spotLabel: String {
        if isAway { return "You're away" }
        return state.proximity == .outOfRange ? "Last seen · \(state.spotName)" : state.spotName
    }

    private var timeLine: String {
        if isAway { return "We'll remind you when you get back" }
        return "\(state.window.label) · closes \(state.window.closesText)"
    }

    private var medicationRow: some View {
        HStack(spacing: BrandSpace.small) {
            BottleIcon(size: 32)
                .matchedGeometryEffect(id: "cap", in: shared)
            Text(medicationName)
                .achooTypography(BrandType.fieldValue)
                .foregroundStyle(DS.Colour.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: BrandSpace.tight)
            Text("\(state.pillsLeft) left")
                .achooTypography(BrandType.fieldValue)
                .foregroundStyle(DS.Colour.ink)
                .contentTransition(.numericText(countsDown: true))
                .matchedGeometryEffect(id: "count", in: shared)
                .fixedSize()
        }
        .animation(DS.Motion.springSnappy, value: state.pillsLeft)
        .accessibilityElement(children: .combine)
    }

    private var countRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: BrandSpace.tight) {
            Text("\(state.pillsLeft)")
                .font(DS.Typo.count)
                .foregroundStyle(DS.Colour.ink)
                .contentTransition(.numericText(countsDown: true))
                .fixedSize()
                .matchedGeometryEffect(id: "count", in: shared)
            Text("left").secondaryStyle()
        }
        .frame(maxWidth: .infinity)
        .animation(DS.Motion.springSnappy, value: state.pillsLeft)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(state.pillsLeft) pills left")
    }

    // MARK: Taken and missed

    private var takenCard: some View {
        VStack(spacing: BrandSpace.micro) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: BrandSpace.small) {
                    takenSummary
                    Spacer(minLength: BrandSpace.tight)
                    feelingButton
                }
                VStack(alignment: .leading, spacing: BrandSpace.small) {
                    takenSummary
                    feelingButton
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(action: actions.undo) {
                Text("Undo").secondaryStyle().underline()
                    .frame(minWidth: BrandSize.touch, minHeight: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, DS.Space.cardPadding)
        .padding(.top, DS.Space.cardPadding)
        .padding(.bottom, BrandSpace.micro)
    }

    private var takenSummary: some View {
        HStack(spacing: BrandSpace.small) {
            CheckShape()
                .stroke(DS.Colour.inverse, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .frame(width: 16, height: 12)
                .frame(width: 44, height: 44)
                .background(DS.Colour.ink, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Taken at \(DoseFormat.time(state.takenAt ?? Date()))")
                    .achooTypography(BrandType.fieldValue)
                    .foregroundStyle(DS.Colour.ink)
                Text("\(state.pillsLeft) left · \(state.window.label)").secondaryStyle()
            }
            .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private var feelingButton: some View {
        AchooAction("How are you feeling?", compact: true, fullWidth: false, action: actions.checkIn)
            .fixedSize()
    }

    private var missedCard: some View {
        VStack(alignment: .leading, spacing: BrandSpace.tight) {
            Text("You missed this morning's dose")
                .achooTypography(BrandType.fieldValue)
                .foregroundStyle(DS.Colour.ink)
                .accessibilityAddTraits(.isHeader)
            Text("That's okay. Check with your prescriber about missed doses.")
                .secondaryStyle()
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Space.cardPadding)
    }

    // MARK: Changes

    private func proximityChanged(_ proximity: DoseState.Proximity) {
        let close = hasCap && proximity == .near
        guard close != isClose else { return }
        Haptics.play(.proximitySwitch)
        badgeTask?.cancel()
        showsCloseBadge = false
        withAnimation(layoutMotion) { isClose = close }
        guard close else { return }
        badgeTask = Task {
            do { try await Task.sleep(for: .seconds(DS.Motion.seconds(0.3))) } catch { return }
            withAnimation(DS.Motion.fadeIn) { showsCloseBadge = true }
            do { try await Task.sleep(for: .seconds(DS.Motion.seconds(1.6))) } catch { return }
            withAnimation(DS.Motion.fadeQuick) { showsCloseBadge = false }
        }
    }

    /// One haptic per moment: the count tick, the dose taken, or a plain phase change.
    private func phaseChanged(from old: DoseState.Phase, to new: DoseState.Phase) {
        if new == .pillOut, old.step < 3 {
            Haptics.play(.pillTick)
        } else if new == .taken {
            Haptics.play(.taken)
        } else {
            Haptics.play(.phaseChange)
        }

        collapseTask?.cancel()
        if new == .taken {
            // In the close layout, wait for the check to draw before folding away.
            let wait = isClose && !reduceMotion ? 0.65 + 0.8 : 0.4
            collapseTask = Task {
                do { try await Task.sleep(for: .seconds(DS.Motion.seconds(wait))) } catch { return }
                withAnimation(layoutMotion) { isCollapsed = true }
            }
        } else if isCollapsed {
            withAnimation(layoutMotion) { isCollapsed = false }
        }
    }
}

private struct HeaderSlide: ViewModifier {
    let offset: CGFloat
    let opacity: Double
    let scale: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale, anchor: .top)
            .offset(y: offset)
            .opacity(opacity)
    }
}

/// One warning, in a full-width outlined capsule at the top of the module.
private struct WarningLine: View {
    let text: String

    var body: some View {
        Text(text)
            .achooTypography(BrandType.medium)
            .foregroundStyle(DS.Colour.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, BrandSpace.medium)
            .frame(maxWidth: .infinity, minHeight: 40)
            .overlay { Capsule().strokeBorder(DS.Colour.ink, lineWidth: 1) }
            .accessibilityLabel("Warning: \(text)")
    }
}
