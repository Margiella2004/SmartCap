import Foundation

/// Every pushed screen. Sub-states (pairing phases, a focused room)
/// live on `OnboardingModel`, because they share one screen and animate in place.
enum Route: String, Hashable, Codable, Sendable, CaseIterable {
    case welcome          // A
    case pairing          // B1 to B4
    case medication       // C
    case timing           // D
    case routine          // E
    case routineLocation  // E2
    case scanChoice       // F
    case roomSuggestion   // G
    case scanReady        // H1
    case scanHold         // H2
    case scanComplete     // H5
    case spot             // L1: the recommended spot
    case space            // L2: the 3D space, for choosing a different spot
    case placeBottle      // L3
    case home             // M

    /// Black background, white text (the Oura-style pairing screens).
    var isInverted: Bool { self == .pairing }

    /// The thin line at the top of the screen. `nil` hides it.
    var progress: Double? {
        switch self {
        case .medication: 0.2
        case .timing: 0.4
        case .routine: 0.6
        case .routineLocation: 0.8
        case .scanChoice: 1
        case .scanReady: 0.5
        case .scanHold: 1
        default: nil
        }
    }

    /// The back stack that leads to a route, so jumping from the debug menu still lets you go back.
    static func trail(to route: Route) -> [Route] {
        let setup: [Route] = [.pairing, .medication, .timing, .routine, .routineLocation, .scanChoice]
        switch route {
        case .welcome: return []
        case .home: return [.home]
        case .pairing, .medication, .timing, .routine, .routineLocation, .scanChoice:
            return Array(setup.prefix { $0 != route }) + [route]
        case .roomSuggestion: return setup + [.roomSuggestion]
        case .scanReady: return setup + [.scanReady]
        case .scanHold: return setup + [.scanReady, .scanHold]
        case .scanComplete: return setup + [.scanComplete]
        case .spot: return setup + [.scanComplete, .spot]
        case .space: return setup + [.scanComplete, .spot, .space]
        // Going back from the instruction lands on whichever screen picked the spot.
        // This is the recommendation's version; "Keep it here" adds `.space` itself.
        case .placeBottle: return setup + [.scanComplete, .spot, .placeBottle]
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
    case medication, timing, routine, routineLocation, scanChoice, roomSuggestion
    case scanReady, scanHold, scanning, scanPaused, scanComplete
    case space, pinning, spotReveal, spotChoose, placeBottle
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
        case .routineLocation: "E2 · Routine location"
        case .scanChoice: "F · Scan your space?"
        case .roomSuggestion: "G · Room suggestion"
        case .scanReady: "H1 · Get ready"
        case .scanHold: "H2 · Hold it like this"
        case .scanning: "H3 · Scanning"
        case .scanPaused: "H4 · Scan paused"
        case .scanComplete: "H5 · Scan complete"
        case .space: "J · Your 3D space"
        case .pinning: "K · Inside a room"
        case .spotReveal: "L1 · Recommended spot"
        case .spotChoose: "L2 · Choose a different spot"
        case .placeBottle: "L3 · Put it there now"
        case .home: "M · Home"
        case .homeSkipped: "M · Home, scan skipped"
        }
    }
}
