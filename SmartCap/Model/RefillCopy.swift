import Foundation

// needs pharmacist review
// Every line about refills, renewals and pickup lives here so a pharmacist
// can read it in one place. The thresholds (7 and 3 days, 14 and 7 for a
// renewal), "about a week" to pick up and "usually ready in 1–2 days" are
// common in US retail pharmacies, but they vary by pharmacy, state and plan.

enum RefillCopy {
    // MARK: Thresholds

    /// Days of pills left when "Order now" starts.
    static let orderNowDays = 7
    /// Days left when it becomes "Order today".
    static let orderTodayDays = 3
    /// Days after "ready" that a pharmacy usually holds a refill.
    static let holdDays = 7
    /// "Pick up by" starts this many days after it should be ready.
    static let pickUpWarningDays = 4
    /// Renewal reminders, in days of pills left, on the last refill.
    static let renewalReminderDays = [14, 7]

    // MARK: ⓘ definitions

    static let autoRefillTerm = "Auto refill"
    static let autoRefillDefinition = "Your pharmacy refills it before you run out and texts you. You just pick it up."
    static let refillsLeftTerm = "Refills left"
    static let refillsLeftDefinition = "How many more fills your prescription allows. It's on your label."

    // MARK: Auto refill explainer (Saily layout)

    static let explainerTitle = "Never run out"
    static let explainerBody = "Your pharmacy refills it before you run out."
    static let howItWorks: [(symbol: String, title: String)] = [
        ("arrow.triangle.2.circlepath", "They refill it"),
        ("message", "They text you"),
        ("bag", "You pick it up"),
    ]
    static let goodToKnow: [(symbol: String, title: String, detail: String)] = [
        ("doc.text", "Refills run out", "Your doctor renews it. We'll remind you."),
        ("checkmark.shield", "Not every medication", "Your pharmacy will tell you."),
        ("clock", "Pick up within a week", "Or it goes back on the shelf."),
    ]

    // MARK: Supply status lines (text only, no progress bar)

    static func statusLine(_ status: SupplyStatus, pharmacy: String?, order: RefillOrder?, now: Date) -> String {
        let name = pharmacy ?? "Your pharmacy"
        switch status {
        case .good: return "You have plenty for now."
        case .notSetUp: return "We'll remind you when to order."
        case .orderNow: return "Refills usually take 1–2 days."
        case .orderToday: return "Order today so you don't run out."
        case .ordered:
            guard let order else { return "Ordered." }
            return "Ready around \(weekday(order.readyAround))."
        case .shouldBeReady:
            return "Should be ready. Check your texts."
        case .pickUpBy:
            guard let order else { return "Pick it up soon." }
            return "Pick up by \(weekday(pickUpBy(order))), or it goes back on the shelf."
        case .delayed:
            return "Delayed. It usually sorts itself out in a day or two."
        case .out: return "You're out. Call \(name) or your doctor today."
        }
    }

    /// The Supply screen's heading when it needs you; `nil` shows the count.
    static func supplyHeading(_ status: SupplyStatus) -> String? {
        switch status {
        case .orderToday: "Time to refill"
        case .pickUpBy: "Pick up your refill"
        case .out: "You're out of pills"
        default: nil
        }
    }

    static func pickUpBy(_ order: RefillOrder) -> Date {
        Calendar.current.date(byAdding: .day, value: holdDays, to: order.readyAround) ?? order.readyAround
    }


    // MARK: Review your refill (the fake Walgreens page)

    static let reviewTitle = "Review your refill"
    static let reviewTextsTitle = "Text me when it's ready"
    static let reviewTextsDetail = "From Walgreens. Reply STOP to opt out."
    static let reviewPickupDetail = "Usually ready in 1–2 days"
    static let reviewPayTitle = "Pay at the pharmacy"
    static let reviewPayDetail = "Your usual copay, when you pick it up."
    // needs legal review
    static let reviewFinePrint = "By confirming, you ask Walgreens to refill this prescription. SmartCap never sees your insurance or payment."
    static let reviewConfirm = "Confirm refill"

    // MARK: Sheets

    static let confirmedTitle = "Refill ordered"
    static func confirmedBody(_ name: String, readyAround: Date?) -> String {
        guard let readyAround else { return "\(name) will text you when it's ready." }
        return "Ready around \(weekday(readyAround)). \(name) will text you."
    }
    static let errorTitle = "Walgreens couldn't refill it"
    static let errorBody = "A quick call usually sorts it out."
    static let pickedUpTitle = "Did you pick it up?"
    static let gotRefillTitle = "Pills in the new bottle"
    static let gotRefillDetail = "It's on the label"
    static let refillsLeftQuestion = "Refills left"
    static let delayedTitle = "Your refill is delayed"
    static let delayedBody = "It's usually stock or insurance, and it sorts itself out in a day or two."
    static let delayedCheck = "OK, check tomorrow"
    static let lastRefillTitle = "This is your last refill"
    static let lastRefillBody = "Ask your doctor to renew it now. It can take a few days."

    // MARK: Banner

    static let bannerTitle = "Never run out"
    static let bannerBody = "Never run out. We'll remind you when to order."

    // MARK: Notifications (no medication or pharmacy name: they show on the lock screen)

    static let renewalNotificationTitle = "Time to renew your prescription"
    static let renewalNotificationBody = "Ask your doctor to renew it before you run out."

    // MARK: Dates

    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    static func weekday(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide))
    }
}
