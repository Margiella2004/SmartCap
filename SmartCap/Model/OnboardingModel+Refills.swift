import Foundation

/// Refills: the plan, the Supply tile's state and what each sheet's buttons do.
extension OnboardingModel {
    var refillPlan: RefillPlan {
        get { setup.refill ?? RefillPlan() }
        set { setup.refill = newValue }
    }

    var dosesPerDay: Int { max(setup.medication.pillsPerDose, 1) }

    var supplyDaysLeft: Int { dose.state.pillsLeft / dosesPerDay }

    /// Most urgent first: an order in flight, running out, then setup.
    func supplyStatus(now: Date = Date()) -> SupplyStatus {
        let plan = refillPlan
        let today = ladderNow(now)
        if let order = plan.order {
            if order.status == .delayed { return .delayed }
            if today < order.readyAround { return .ordered }
            let warnAt = Calendar.current.date(byAdding: .day, value: RefillCopy.pickUpWarningDays, to: order.readyAround) ?? order.readyAround
            return today < warnAt ? .shouldBeReady : .pickUpBy
        }
        if dose.state.pillsLeft <= 0 { return .out }
        if supplyDaysLeft <= RefillCopy.orderTodayDays { return .orderToday }
        if supplyDaysLeft <= RefillCopy.orderNowDays { return .orderNow }
        if plan.method == nil { return .notSetUp }
        return .good
    }

    /// The last refill on this prescription has been used.
    var needsRenewal: Bool { refillPlan.refillsLeft == 0 }

    /// "Around Thu, Jan 2": when the bottle runs out at the current pace.
    func runsOutAround(now: Date = Date()) -> Date {
        Calendar.current.date(byAdding: .day, value: supplyDaysLeft, to: ladderNow(now)) ?? now
    }

    /// Home's "Never run out" banner: once, from 2 days after onboarding,
    /// until it is closed or refills are set up.
    func showsRefillBanner(now: Date = Date()) -> Bool {
        let plan = refillPlan
        guard isOnboardingComplete, plan.method == nil, plan.pharmacy == nil, plan.bannerDismissed != true else { return false }
        return daysSinceSetup(now: now) >= 2
    }

    func dismissRefillBanner() {
        refillPlan.bannerDismissed = true
        log.record("refill_banner", ["choice": "dismiss"])
        saveProgress()
    }

    // MARK: Setup

    func chooseRefillMethod(_ method: RefillMethod) {
        refillPlan.method = method
        log.record("refill_method", ["method": method.rawValue])
        saveProgress()
    }

    func choosePharmacy(_ pharmacy: Pharmacy) {
        if refillPlan.pharmacy?.id != pharmacy.id { refillPlan.accountConnected = nil }
        refillPlan.pharmacy = pharmacy
        // Only the chain is logged, never the address.
        log.record("pharmacy_chosen", ["connects": String(pharmacy.connects)])
        Haptics.play(.success)
        saveProgress()
    }

    /// "Connect" on the pharmacy's authorize screen went through.
    func connectPharmacy() {
        refillPlan.accountConnected = true
        log.record("pharmacy_connect", ["result": "connected"])
        saveProgress()
    }

    /// Onboarding: the pharmacy was picked or skipped, on to the routine.
    func finishRefillSetupInOnboarding() {
        path.removeAll { $0 == .pharmacyResults }
        if let next = nextSetupRoute(after: .pharmacyResults) { push(next) }
    }

    /// "No thanks" on the refill opt-in in onboarding.
    func skipRefillSetup() {
        log.record("refill_setup", ["choice": "skip"])
        if let next = nextSetupRoute(after: .pharmacyResults) { push(next) }
    }

    /// A full bottle: the last refill's count, else the count from setup.
    var bottleCapacity: Int { refillPlan.lastBottleCount ?? setup.bottleCount }

    func openRefillSetup() {
        refillPlan.bannerDismissed = true
        isRefillSetupPresented = true
    }

    // MARK: Ordering

    /// The fake Walgreens page's "Confirm refill". Test mode only pretends;
    /// so does every build, since the prototype has no Walgreens key.
    func confirmRefillOrder(textsOn: Bool, now: Date = Date()) {
        let today = ladderNow(now)
        refillPlan.textsOff = textsOn ? nil : true
        if debug.refillOrderFails {
            debug.refillOrderFails = false
            log.record("refill_order", ["result": "error"])
            refillSheet = .orderError
            return
        }
        refillPlan.order = RefillOrder(placedAt: today, readyAround: FakeWalgreens.readyAround(from: today))
        log.record("refill_order", ["result": "done"])
        Haptics.play(.success)
        saveProgress()
        refillSheet = .orderConfirmed
    }

    /// For pharmacies that don't connect: the person ordered by phone or app.
    func markRefillOrdered(now: Date = Date()) {
        let today = ladderNow(now)
        refillPlan.order = RefillOrder(placedAt: today, readyAround: FakeWalgreens.readyAround(from: today), throughApp: false)
        log.record("refill_order", ["result": "marked"])
        saveProgress()
    }

    // MARK: Pickup

    func refillNotPickedUpYet() {
        log.record("refill_pickup", ["answer": "not_yet"])
        refillSheet = nil
    }

    func refillIsDelayed() {
        refillPlan.order?.status = .delayed
        log.record("refill_pickup", ["answer": "delayed"])
        saveProgress()
        refillSheet = .delayed
    }

    /// "Got my refill": the new bottle's count joins what is left. The first
    /// time, the label's refills-left number is asked too.
    func receiveRefill(count: Int, refillsLeft: Int?) {
        var plan = refillPlan
        plan.order = nil
        plan.lastBottleCount = count
        if let refillsLeft {
            plan.refillsLeft = refillsLeft
        } else if let left = plan.refillsLeft {
            plan.refillsLeft = max(left - 1, 0)
        }
        refillPlan = plan
        dose.setPillsLeft(dose.state.pillsLeft + count)
        cap?.pillCount = dose.state.pillsLeft
        log.record("refill_received", ["count": String(count)])
        Haptics.play(.success)
        saveProgress()
        refillSheet = plan.refillsLeft == 0 && plan.renewalAsked != true ? .lastRefill : nil
    }

    func renewalRemindLater(now: Date = Date()) {
        refillPlan.renewalSnoozedUntil = Calendar.current.date(byAdding: .day, value: 7, to: ladderNow(now))
        log.record("renewal", ["choice": "later"])
        saveProgress()
        refillSheet = nil
    }

    func renewalAsked() {
        refillPlan.renewalAsked = true
        log.record("renewal", ["choice": "asked"])
        saveProgress()
        refillSheet = nil
    }

    /// "Call": a real call outside test mode; in test mode, a line saying so.
    /// Returns the toast to show, if any.
    func callPharmacy() -> String? {
        let name = refillPlan.pharmacy?.name ?? "your pharmacy"
        log.record("pharmacy_call", ["test_mode": String(TestMode.isOn)])
        if TestMode.isOn { return TestMode.description(of: "call \(name)") }
        guard let phone = refillPlan.pharmacy?.phone,
              let url = URL(string: "tel:\(phone.filter { $0.isNumber })") else { return nil }
        UIApplicationOpener.open(url)
        return nil
    }

    // MARK: Debug

    func debugSupply(_ status: SupplyStatus, now: Date = Date()) {
        isDebugMenuPresented = false
        ensureSampleSetup(now: now)
        let today = ladderNow(now)
        let calendar = Calendar.current
        var plan = RefillPlan(method: .myself, pharmacy: FakePharmacies.all[0], refillsLeft: 3, lastBottleCount: 30)
        plan.bannerDismissed = true
        var pills = 18 * dosesPerDay
        func order(placedDaysAgo: Int, readyOffsetDays: Int, delayed: Bool = false) -> RefillOrder {
            let placed = calendar.date(byAdding: .day, value: -placedDaysAgo, to: today) ?? today
            let ready = calendar.date(byAdding: .day, value: readyOffsetDays, to: today) ?? today
            return RefillOrder(placedAt: placed, readyAround: ready, status: delayed ? .delayed : .ordered)
        }
        switch status {
        case .good: break
        case .notSetUp: plan = RefillPlan()
        case .orderNow: pills = 6 * dosesPerDay
        case .orderToday: pills = 3 * dosesPerDay
        case .out: pills = 0
        case .ordered: pills = 5; plan.order = order(placedDaysAgo: 0, readyOffsetDays: 2)
        case .shouldBeReady: pills = 3; plan.order = order(placedDaysAgo: 2, readyOffsetDays: -1)
        case .pickUpBy: pills = 1; plan.order = order(placedDaysAgo: 7, readyOffsetDays: -5)
        case .delayed: pills = 2; plan.order = order(placedDaysAgo: 3, readyOffsetDays: -1, delayed: true)
        }
        refillPlan = plan
        dose.setPillsLeft(pills)
        refillSheet = nil
        contactSheet = nil
        path = [.home]
        saveProgress()
    }

    /// Opens one refill sheet over Home, with an order to talk about.
    func debugRefillSheet(_ sheet: RefillSheet) {
        let status: SupplyStatus = switch sheet {
        case .pickedUp, .gotRefill: .shouldBeReady
        case .delayed: .delayed
        default: .orderToday
        }
        debugSupply(status)
        if sheet == .lastRefill { refillPlan.refillsLeft = 0 }
        if sheet == .orderConfirmed {
            refillPlan.pharmacy = FakePharmacies.all[0]
            refillPlan.order = RefillOrder(placedAt: ladderNow(), readyAround: FakeWalgreens.readyAround(from: ladderNow()))
        }
        refillSheet = sheet
    }

    /// Home two days after onboarding, refills not set up.
    func debugRefillBanner(now: Date = Date()) {
        debugSupply(.notSetUp, now: now)
        setup.setupCompletedAt = Calendar.current.date(byAdding: .day, value: -2, to: ladderNow(now))
        refillPlan.bannerDismissed = nil
        saveProgress()
    }

    /// The scan and refill screens inside onboarding.
    func debugOnboarding(_ route: Route) {
        isDebugMenuPresented = false
        if setup.medication.catalogId == nil {
            setup.medication.catalogId = MedicationCatalog.all.first?.id
            setup.medication.form = .tablet
            setup.medication.strengthMg = 50
        }
        path = Route.trail(to: route)
    }
}

import UIKit

/// Opens a URL outside the app. One place, so tests can see nothing calls out.
@MainActor
enum UIApplicationOpener {
    static func open(_ url: URL) {
        UIApplication.shared.open(url)
    }
}
