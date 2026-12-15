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
    case scanIntro, scanCheck, refillIntro, refillMethod, pharmacyResults, contactIntro
    case addMedication, labelScan, medicationType, medicationStrength
    case medicationReview, routineIntro, routineList, roomSpot
    case addCap, screwOn, capTutorial
    case reminder, support
    case moodCheckIn, moodFactors, moodConfirm
    case phaseSheet, thisWeek, feelingNothing

    /// Black background, white text (the Oura-style pairing screens).
    var isInverted: Bool { self == .pairing }

    /// The cap screens draw their own dark bar.
    var usesCapFrame: Bool { self == .addCap || self == .screwOn || self == .capTutorial }

    /// The thin line at the top of the screen. `nil` hides it.
    /// The cap steps draw it inside their own bar (`CapFrame`).
    var progress: Double? {
        if usesCapFrame || isSetupStep { return nil }
        return switch self {
        case .medication: 0.25
        case .timing: 0.5
        case .routine: 0.75
        default: nil
        }
    }

    /// A setup step: the progress line shows its pieces (`OnboardingModel.setupBars`).
    var isSetupStep: Bool { SetupStage.stage(of: self) != nil || SetupStage.optIns.contains(self) }

    /// The new onboarding, in order, from Add a medication to Trusted contact.
    /// Steps with "Skip" in the top-right corner, so the progress line stops short of it.
    var hasTopSkip: Bool { false }

    /// The short onboarding: the label fills in the medication, the routine
    /// places the dose, the cap pairs itself. The old screens for the start
    /// date, pill count, things to watch, reason, kind of place, dose
    /// placement, anchor time and trusted contact were deleted on
    /// Dec 14, 2026 (REMOVED_FEATURES.md).
    static let setupFlow: [Route] = [
        .scanIntro, .medicationType, .medicationStrength,
        .medicationReview, .refillIntro, .refillMethod, .pharmacyResults, .contactIntro,
        .routineIntro, .routineList, .roomSpot,
        .addCap, .screwOn, .capTutorial,
    ]

    /// The back stack that leads to a route, so jumping from the debug menu still lets you go back.
    static func trail(to route: Route) -> [Route] {
        let setup: [Route] = [.pairing, .medication, .timing, .routine]
        if route == .labelScan || route == .addMedication || route == .scanCheck { return [.scanIntro, route] }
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

/// The pieces of the setup progress line. It starts with two, your
/// medication and your cap; a piece slides in for each extra you say yes to:
/// refills, a trusted contact, your routine. The opt-in screens sit between
/// pieces and fill none of them.
enum SetupStage: Int, CaseIterable {
    case medication, refills, contact, routine, finish

    /// The steps that fill the piece. The contact sign-up runs full screen
    /// over "Someone to check in", so its piece is full once it's there.
    var routes: [Route] {
        switch self {
        case .medication: [.scanIntro, .medicationType, .medicationStrength, .medicationReview]
        case .refills: [.refillMethod, .pharmacyResults]
        case .contact: []
        case .routine: [.routineList, .roomSpot]
        case .finish: [.addCap, .screwOn, .capTutorial]
        }
    }

    /// The opt-in screens between the pieces.
    static let optIns: [Route] = [.refillIntro, .contactIntro, .routineIntro]

    static func normalized(_ route: Route) -> Route {
        (route == .labelScan || route == .addMedication || route == .scanCheck) ? .scanIntro : route
    }

    static func stage(of route: Route) -> SetupStage? {
        let route = normalized(route)
        return allCases.first { $0.routes.contains(route) }
    }
}

/// One piece of the setup progress line.
struct SetupBar: Identifiable, Equatable {
    let stage: SetupStage
    /// 0 to 1.
    let fill: Double
    var id: Int { stage.rawValue }
}
