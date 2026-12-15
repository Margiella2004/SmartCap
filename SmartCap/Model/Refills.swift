import CoreLocation
import Foundation

// Refills: how they happen, the pharmacy, and the order in flight. Only what
// the person chose or confirmed is kept. Nothing here leaves the phone.

enum RefillMethod: String, Codable, Sendable, CaseIterable, Identifiable {
    case auto, myself, notSure
    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: "Auto refill"
        case .myself: "I order myself"
        case .notSure: "Not sure"
        }
    }

    var detail: String {
        switch self {
        case .auto: "My pharmacy refills it for me"
        case .myself: "I ask for each refill"
        case .notSure: "I'll find out later"
        }
    }

    var symbol: String {
        switch self {
        case .auto: "arrow.triangle.2.circlepath"
        case .myself: "hand.tap"
        case .notSure: "questionmark"
        }
    }
}

struct Pharmacy: Codable, Equatable, Hashable, Sendable, Identifiable {
    var id: String
    /// "Walgreens"
    var name: String
    /// "1189 Market St"
    var street: String
    /// "San Francisco, CA 94103"
    var city: String
    var phone: String
    /// "Open until 10 PM"
    var openText: String
    /// One line a day group: "Mon–Fri  8 AM – 10 PM".
    var hours: [String]
    var latitude: Double
    var longitude: Double
    var miles: Double
    /// Walgreens: refills can be ordered from SmartCap.
    var connects: Bool

    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
    var distanceText: String { String(format: "%.1f mi", miles) }
    var address: String { "\(street), \(city)" }
}

struct RefillOrder: Codable, Equatable, Sendable {
    enum Status: String, Codable, Sendable { case ordered, delayed }
    var placedAt: Date
    var readyAround: Date
    var status: Status = .ordered
    /// Ordered through SmartCap (Walgreens), not by phone or another app.
    var throughApp: Bool = true
}

struct RefillPlan: Codable, Equatable, Sendable {
    var method: RefillMethod?
    var pharmacy: Pharmacy?
    /// The person connected their account with a pharmacy that works with SmartCap.
    var accountConnected: Bool?
    /// From the label, or asked the first time a refill comes in.
    var refillsLeft: Int?
    var order: RefillOrder?
    /// The count in the last new bottle: the stepper's hint.
    var lastBottleCount: Int?
    /// Walgreens texts when it's ready. On unless turned off on the order page.
    var textsOff: Bool?
    var remindersOff: Bool?
    /// Home's "Set up refills" banner was closed.
    var bannerDismissed: Bool?
    /// The last-refill sheet: "Remind me later" or "I've asked".
    var renewalSnoozedUntil: Date?
    var renewalAsked: Bool?
}

/// The Supply tile's and screen's state, most urgent first.
enum SupplyStatus: String, CaseIterable, Identifiable, Sendable {
    case out, pickUpBy, delayed, shouldBeReady, ordered, orderToday, orderNow, notSetUp, good
    var id: String { rawValue }

    var isOrderInFlight: Bool { [.ordered, .shouldBeReady, .pickUpBy, .delayed].contains(self) }
    /// The tile turns purple.
    var needsYou: Bool { [.out, .pickUpBy, .orderToday].contains(self) }

    var debugLabel: String {
        switch self {
        case .good: "Good"
        case .notSetUp: "Not set up"
        case .orderNow: "Order now (7 days)"
        case .orderToday: "Order today (3 days)"
        case .ordered: "Ordered"
        case .shouldBeReady: "Should be ready"
        case .pickUpBy: "Pick up by"
        case .delayed: "Delayed"
        case .out: "Out"
        }
    }
}

/// The sheets that can slide up over Home about refills.
enum RefillSheet: String, Identifiable, CaseIterable {
    case autoExplainer, orderConfirmed, orderError, pickedUp, gotRefill, delayed, lastRefill
    var id: String { rawValue }

    var debugLabel: String {
        switch self {
        case .autoExplainer: "Auto refill explainer"
        case .orderConfirmed: "Order confirmed"
        case .orderError: "Walgreens error"
        case .pickedUp: "Did you pick it up?"
        case .gotRefill: "Got my refill"
        case .delayed: "It's delayed"
        case .lastRefill: "Last refill"
        }
    }
}

/// The missed-dose and trusted-contact sheets.
enum ContactSheet: String, Identifiable, CaseIterable {
    case missedOnce, offer, notAccepted, warning, sent
    var id: String { rawValue }

    var debugLabel: String {
        switch self {
        case .missedOnce: "L1: missed once"
        case .offer: "L2: offer someone"
        case .notAccepted: "Hasn't said yes"
        case .warning: "L2: we'll check in"
        case .sent: "L3: we let them know"
        }
    }
}

// MARK: Fake services

/// The prototype's pharmacies: made-up stores around a made-up home, so the
/// map and list have something to show. A real build would use MapKit's
/// local search with the pharmacy category.
enum FakePharmacies {
    static let home = CLLocationCoordinate2D(latitude: 37.7793, longitude: -122.4193)

    static let all: [Pharmacy] = [
        Pharmacy(
            id: "wag-market", name: "Walgreens", street: "1189 Market St", city: "San Francisco, CA 94103",
            phone: "(415) 555-0134", openText: "Open until 10 PM",
            hours: ["Mon–Fri  8 AM – 10 PM", "Sat  9 AM – 6 PM", "Sun  10 AM – 6 PM"],
            latitude: 37.7779, longitude: -122.4148, miles: 0.3, connects: true
        ),
        Pharmacy(
            id: "cvs-mission", name: "CVS Pharmacy", street: "2280 Mission St", city: "San Francisco, CA 94110",
            phone: "(415) 555-0177", openText: "Open until 9 PM",
            hours: ["Mon–Fri  8 AM – 9 PM", "Sat–Sun  9 AM – 5 PM"],
            latitude: 37.7832, longitude: -122.4262, miles: 0.6, connects: false
        ),
        Pharmacy(
            id: "wag-van-ness", name: "Walgreens", street: "1301 Van Ness Ave", city: "San Francisco, CA 94109",
            phone: "(415) 555-0190", openText: "Open 24 hours",
            hours: ["Every day  Open 24 hours"],
            latitude: 37.7869, longitude: -122.4214, miles: 0.8, connects: true
        ),
        Pharmacy(
            id: "safeway-church", name: "Safeway Pharmacy", street: "2020 Market St", city: "San Francisco, CA 94114",
            phone: "(415) 555-0112", openText: "Open until 8 PM",
            hours: ["Mon–Fri  9 AM – 8 PM", "Sat  9 AM – 5 PM", "Sun  Closed"],
            latitude: 37.7693, longitude: -122.4271, miles: 1.1, connects: false
        ),
    ]
}

/// The fake Walgreens refill service. A real build would open Walgreens' own
/// order page with the Rx number filled in; it answers only done, cancelled
/// or error. Test mode never places anything.
enum FakeWalgreens {
    /// Ready in 1–2 days: the middle of that, at 2 pm.
    static func readyAround(from now: Date) -> Date {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: now)) ?? now
        return calendar.date(bySettingHour: 14, minute: 0, second: 0, of: day) ?? day
    }
}

/// The fake trusted-contact service: the invite, the acceptance and the
/// Level 3 text all need a server in a real build. The prototype only
/// pretends, and test mode never sends a text.
enum FakeInvites {
    /// The contact says yes this many seconds after the invite.
    static let acceptAfter: Double = 6
}
