import SwiftUI

// Shake the phone, anywhere in the app after onboarding, and a card drops in
// from the top with what's left in the bottle: the count, one short line, the
// pills as a bar, and a button only when there's something to do (order,
// set up refills, or confirm a pick-up). It leaves on its own after a few
// seconds, or with a swipe up; a tap opens the Supply screen.
//
// Layout follows the Live Activity cards on Mobbin (Starbucks "Order in
// progress", Tinder, Blinkit): a dark rounded card at the top, a small label,
// a big status, a supporting line and a progress strip. Nothing else on
// screen moves, and there are no haptics yet: the rattle comes later.

/// What the card says, worked out from the supply status.
struct SupplyPeek: Equatable {
    enum Action: Equatable {
        case setUpRefills, orderRefill, callPharmacy, pickedUp

        var label: String {
            switch self {
            case .setUpRefills: "Set up auto-refill"
            case .orderRefill: "Order refill"
            case .callPharmacy: "Call pharmacy"
            case .pickedUp: "I picked it up"
            }
        }
    }

    /// The medication, in small type at the top.
    let label: String
    /// The figure in white ("6 pills left"), then the action in purple.
    let figure: String
    let action: String?
    let line: String?
    let button: Action?
    let pillsLeft: Int
    let capacity: Int
    /// While a refill is under way, how far along it is; the card shows the
    /// three steps in place of the pills bar. Nil the rest of the time.
    var refillStep: RefillStep? = nil

    var spoken: String {
        [figure, action, line, refillStep.map { "Step \($0.rawValue) of 3, \($0.name)" }]
            .compactMap { $0 }.joined(separator: ". ")
    }
}

/// The three steps of a refill, as the card tracks them.
enum RefillStep: Int, CaseIterable {
    case ordered = 1, pickUp, capOn

    var name: String {
        switch self {
        case .ordered: "ordered"
        case .pickUp: "pick up"
        case .capOn: "cap on the new bottle"
        }
    }

    var icon: HL {
        switch self {
        case .ordered: .box
        case .pickUp: .mapPin
        case .capOn: .bottle
        }
    }
}

extension SupplyPeek {
    /// The card's words for one supply state. The app and the state gallery
    /// both use this, so they always say the same thing.
    static func make(
        status: SupplyStatus,
        pillsLeft pills: Int,
        daysLeft days: Int,
        capacity: Int,
        label: String,
        takenAt: Date?,
        pharmacy: Pharmacy?,
        order: RefillOrder?
    ) -> SupplyPeek {
        let figure = pills <= 0 ? "No pills left" : (pills == 1 ? "1 pill left" : "\(pills) pills left")
        let howLong = days >= 14 ? "About \(days / 7) weeks" : (days == 1 ? "About 1 day" : "About \(days) days")
        let taken = takenAt.map { "Taken at \($0.formatted(date: .omitted, time: .shortened))" }
        // Order, call or set up, depending on the pharmacy.
        let orderAction: Action = pharmacy == nil ? .setUpRefills
            : (pharmacy?.connects == true ? .orderRefill : .callPharmacy)
        let ready = order.map { RefillCopy.weekday($0.readyAround) }

        let action: String?
        let line: String?
        let button: Action?
        switch status {
        case .good, .notSetUp:
            action = nil
            line = [howLong, taken].compactMap { $0 }.joined(separator: " · ")
            // No pharmacy yet: a way into the refill setup, under the bar.
            button = status == .notSetUp ? .setUpRefills : nil
        case .orderNow:
            action = "Order soon"; line = howLong; button = orderAction
        case .orderToday:
            action = "Time to refill"; line = howLong; button = orderAction
        case .out:
            action = "Time to refill"; line = taken; button = orderAction
        case .ordered:
            action = "Refill on the way"; line = ready.map { "Ready around \($0)" }; button = nil
        case .shouldBeReady:
            action = "Refill ready"; line = "Check your texts"; button = .pickedUp
        case .pickUpBy:
            action = "Pick up your refill"
            line = order.map { "By \(RefillCopy.weekday(RefillCopy.pickUpBy($0)))" }
            button = .pickedUp
        case .delayed:
            action = "Refill delayed"; line = "Check your texts"; button = nil
        }
        let step: RefillStep? = switch status {
        // Delayed sits on the first step for now; it gets its own look later.
        case .ordered, .delayed: .ordered
        case .shouldBeReady, .pickUpBy: .pickUp
        default: nil
        }
        return SupplyPeek(
            label: label, figure: figure, action: action, line: line, button: button,
            pillsLeft: pills, capacity: capacity, refillStep: step
        )
    }
}

extension OnboardingModel {
    /// The card's words for the bottle as it is now.
    func supplyPeek(now: Date = Date()) -> SupplyPeek {
        let state = dose.state
        let takenToday: Date? = {
            guard state.phase == .taken, let at = state.takenAt,
                  Calendar.current.isDate(at, inSameDayAs: ladderNow(now)) else { return nil }
            return at
        }()
        return SupplyPeek.make(
            status: supplyStatus(now: now),
            pillsLeft: state.pillsLeft,
            daysLeft: supplyDaysLeft,
            capacity: bottleCapacity,
            label: medication?.nameWithStrength ?? "Your medication",
            takenAt: takenToday,
            pharmacy: refillPlan.pharmacy,
            order: refillPlan.order
        )
    }

    /// Shows the card, or keeps it up a little longer if it's already there.
    func showSupplyPeek() {
        guard isOnboardingComplete else { return }
        supplyPeekToken = (supplyPeekToken ?? 0) + 1
        log.record("supply_peek", ["status": supplyStatus().rawValue])
    }

    func hideSupplyPeek() {
        supplyPeekToken = nil
    }

    /// The card's button. Returns a line to show when it calls the pharmacy.
    func performSupplyPeek(_ action: SupplyPeek.Action) -> String? {
        hideSupplyPeek()
        switch action {
        case .setUpRefills:
            openRefillSetup()
        case .orderRefill:
            openOnHome(.refillReview)
        case .callPharmacy:
            return callPharmacy()
        case .pickedUp:
            refillSheet = .pickedUp
        }
        return nil
    }

    /// A tap on the card: the Supply screen.
    func openSupplyFromPeek() {
        hideSupplyPeek()
        openOnHome(.supply)
    }

    /// Back to Home's tab and on to one of its pages.
    private func openOnHome(_ target: AppMapTarget) {
        if path.last != .home, path.contains(.home) { path = [.home] }
        appMapTarget = target
    }
}

/// The card itself.
struct SupplyPeekCard: View {
    let peek: SupplyPeek
    let onButton: (SupplyPeek.Action) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let step = peek.refillStep {
                // A refill under way, laid out like Starbucks' order card: an
                // icon, the medication over the count, and the three steps top right.
                HStack(alignment: .center, spacing: 10) {
                    // Bevelled like the main button: purple on a deep-purple edge.
                    let square = RoundedRectangle(cornerRadius: 10, style: .continuous)
                    HL.pill.view(size: 18)
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(BrandColor.accent, in: square)
                        .background { square.fill(BrandColor.accentDeep).offset(y: 3) }
                        .padding(.bottom, 3)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(peek.label)
                            .achooTypography(BrandType.badge)
                            .foregroundStyle(.white.opacity(0.6))
                        Text(peek.figure)
                            .achooTypography(BrandType.section)
                            .foregroundStyle(.white)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    RefillTracker(step: step, size: 30, connector: 12)
                }
            } else {
                Text(peek.label)
                    .achooTypography(BrandType.badge)
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }

            if peek.refillStep != nil {
                // The action in purple, the detail under it.
                VStack(alignment: .leading, spacing: 0) {
                    if let action = peek.action {
                        Text(action).foregroundStyle(BrandColor.accent)
                            .achooTypography(BrandType.sheet)
                    }
                    lineText
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, BrandSpace.medium)
            } else {
                heading
                    .achooTypography(BrandType.sheet)
                    .padding(.top, 6)
                    .fixedSize(horizontal: false, vertical: true)

                lineText

                SupplyBar(pillsLeft: peek.pillsLeft, capacity: peek.capacity, track: .white.opacity(0.16))
                    .frame(height: 14)
                    .padding(.top, BrandSpace.medium)
            }

            if let button = peek.button {
                Button { onButton(button) } label: {
                    Text(button.label)
                        .achooTypography(BrandType.action)
                        .foregroundStyle(DS.Colour.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(PressScaleButtonStyle())
                .padding(.top, BrandSpace.medium)
                .accessibilityIdentifier("supplyPeek.button")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(.black, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
    }

    @ViewBuilder private var lineText: some View {
        if let line = peek.line, !line.isEmpty {
            Text(line)
                .achooTypography(BrandType.metadata)
                .foregroundStyle(.white.opacity(0.6))
                .padding(.top, 2)
        }
    }

    /// "6 pills left" in white, then "Order soon" in purple.
    private var heading: Text {
        let figure = Text(peek.figure).foregroundStyle(.white)
        guard let action = peek.action else { return figure }
        return figure + Text(" " + action).foregroundStyle(BrandColor.accent)
    }
}

/// Ordered, pick up, cap on: three circles joined by a line, like a delivery
/// tracker. Steps done or under way are white; the rest are faint.
struct RefillTracker: View {
    let step: RefillStep
    var size: CGFloat = 36
    /// A set length for the joining lines; nil stretches them to fill.
    var connector: CGFloat? = nil

    var body: some View {
        HStack(spacing: 0) {
            ForEach(RefillStep.allCases, id: \.self) { item in
                if item != .ordered {
                    Capsule()
                        .fill(.white.opacity(item.rawValue <= step.rawValue ? 1 : 0.16))
                        .frame(width: connector, height: 3)
                }
                let reached = item.rawValue <= step.rawValue
                Circle()
                    .fill(.white.opacity(reached ? 1 : 0.16))
                    .frame(width: size, height: size)
                    .overlay {
                        item.icon.view(size: size * 0.5)
                            .foregroundStyle(reached ? Color.black : .white.opacity(0.5))
                    }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Holds the card over every screen. Sits in RootView's overlay.
struct SupplyPeekOverlay: View {
    @Environment(OnboardingModel.self) private var model
    @State private var toast: String?
    @State private var drag: CGFloat = 0

    /// How long the card stays up after the last shake.
    private let showsFor: Duration = .seconds(5)

    var body: some View {
        VStack(spacing: 0) {
            if model.supplyPeekToken != nil {
                let peek = model.supplyPeek()
                SupplyPeekCard(peek: peek) { action in
                    toast = model.performSupplyPeek(action)
                }
                .offset(y: min(drag, 0))
                .contentShape(Rectangle())
                .onTapGesture { model.openSupplyFromPeek() }
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { drag = $0.translation.height }
                        .onEnded { value in
                            if value.translation.height < -30 { model.hideSupplyPeek() }
                            withAnimation(DS.Motion.springSnappy) { drag = 0 }
                        }
                )
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityElement(children: .contain)
                .accessibilityLabel(peek.spoken)
                .accessibilityIdentifier("supplyPeek")
                .onAppear {
                    AccessibilityNotification.Announcement(peek.spoken).post()
                }
            }
            Spacer(minLength: 0)
        }
        .animation(DS.Motion.springStandard, value: model.supplyPeekToken == nil)
        .task(id: model.supplyPeekToken) {
            guard let token = model.supplyPeekToken else { return }
            try? await Task.sleep(for: showsFor)
            if model.supplyPeekToken == token { model.hideSupplyPeek() }
        }
        .toast($toast)
    }
}

#Preview("Supply peek") {
    VStack(spacing: 16) {
        SupplyPeekCard(peek: SupplyPeek(label: "Sertraline 50 mg", figure: "24 pills left", action: nil,
                                        line: "About 3 weeks · Taken at 8:12 AM", button: nil,
                                        pillsLeft: 24, capacity: 30)) { _ in }
        SupplyPeekCard(peek: SupplyPeek(label: "Sertraline 50 mg", figure: "3 pills left", action: "Time to refill",
                                        line: "About 3 days", button: .orderRefill,
                                        pillsLeft: 3, capacity: 30)) { _ in }
    }
    .padding(8)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(BrandColor.paper)
}
