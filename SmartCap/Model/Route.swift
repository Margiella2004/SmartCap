import Foundation

/// Every pushed screen. Sub-states (pairing phases, a focused room)
/// live on `OnboardingModel`, because they share one screen and animate in place.
enum Route: String, Hashable, Codable, Sendable, CaseIterable {
    case welcome          // A
    case pairing          // B1 to B4
    case medication       // C
    case timing           // D
    case routine          // E
    case home             // M

    // Screens from the master brief that aren't built yet. Each shows a
    // placeholder until its milestone replaces it: see `PlannedScreen`.
    case scanIntro, refillMethod, pharmacyResults
    case addMedication, labelScan, medicationType, medicationStrength, medicationSchedule
    case medicationStart, medicationPills, medicationReview, medicationWatch
    case reason, spaceType, routineList, placeDose, anchorTime
    case addCap, screwOn, capTutorial, trustedContact
    case reminder, support
    case moodCheckIn, moodFactors, moodConfirm, weekSoFar, dayDetail
    case phaseSheet, thisWeek, feelingNothing, prescriberSummary

    /// Black background, white text (the Oura-style pairing screens).
    var isInverted: Bool { self == .pairing }

    /// The cap screens draw their own dark bar.
    var usesCapFrame: Bool { self == .addCap || self == .screwOn || self == .capTutorial }

    /// The thin line at the top of the screen. `nil` hides it.
    var progress: Double? {
        if usesCapFrame { return nil }
        if let index = Self.setupFlow.firstIndex(of: self) {
            return Double(index + 1) / Double(Self.setupFlow.count + 1)
        }
        if self == .labelScan || self == .addMedication { return Route.scanIntro.progress }
        return switch self {
        case .medication: 0.25
        case .timing: 0.5
        case .routine: 0.75
        default: nil
        }
    }

    /// The new onboarding, in order, from Add a medication to Trusted contact.
    /// The progress line fills by position in this list.
    /// Steps with "Skip" in the top-right corner, so the progress line stops short of it.
    var hasTopSkip: Bool { self == .trustedContact || self == .refillMethod }

    /// The short onboarding: the label fills in the medication, the routine
    /// places the dose, the cap pairs itself. Start date, pill count, things
    /// to watch, the anchor time, a trusted contact and the scan all wait
    /// until later (Settings or a Home card).
    static let setupFlow: [Route] = [
        .scanIntro, .medicationType, .medicationStrength,
        .medicationReview, .refillMethod, .pharmacyResults, .routineList,
        .addCap, .screwOn, .capTutorial,
    ]

    /// The back stack that leads to a route, so jumping from the debug menu still lets you go back.
    static func trail(to route: Route) -> [Route] {
        let setup: [Route] = [.pairing, .medication, .timing, .routine]
        if route == .labelScan || route == .addMedication { return [.scanIntro, route] }
        if let index = setupFlow.firstIndex(of: route) { return Array(setupFlow[...index]) }
        if route.planned != nil { return PlannedScreen.trail(to: route) }
        switch route {
        case .welcome: return []
        case .home: return [.home]
        case .pairing, .medication, .timing, .routine:
            return Array(setup.prefix { $0 != route }) + [route]
        default: return [route]
        }
    }
}

enum PairingPhase: String, Sendable {
    case ready        // B1
    case connecting   // B2
    case connected    // B3
    case notFound     // B4
}

/// The one status line shown while connecting (B2).
enum PairingStatus: String, Sendable {
    case searching
    case connecting
    case finishing
    case bluetoothOff

    var text: String {
        switch self {
        case .searching: "Looking for your cap"
        case .connecting: "Connecting"
        case .finishing: "Almost there"
        case .bluetoothOff: "Bluetooth is off"
        }
    }
}

/// Everything the debug menu can jump to, including states that share a route.
enum DebugDestination: String, CaseIterable, Identifiable, Sendable {
    case welcome, pairConnect, pairConnecting, pairConnected, pairNotFound
    case medication, timing, routine
    case home, homeSkipped

    var id: String { rawValue }

    var label: String {
        switch self {
        case .welcome: "A · Welcome"
        case .pairConnect: "B1 · Connect your cap"
        case .pairConnecting: "B2 · Connecting"
        case .pairConnected: "B3 · Connected"
        case .pairNotFound: "B4 · Can't find cap"
        case .medication: "C · Medication"
        case .timing: "D · When you take it"
        case .routine: "E · Your routine"
        case .home: "M · Home"
        case .homeSkipped: "M · Home, no exact spot"
        }
    }
}
