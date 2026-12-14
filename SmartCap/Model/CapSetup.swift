import Foundation

/// The steps that share the "Add your cap" screen (Part 4, sections 9 and 9c).
enum CapStep: String, CaseIterable, Sendable {
    case entry          // P1
    case searching      // P2
    case available      // P3
    case hold           // P4
    case press          // P5
    case pairing        // P6
    case paired         // P7
    case cantFind       // E1
    case bluetoothOff   // E2
    case bluetoothDenied // E3
    case failed         // E4

    var code: String {
        switch self {
        case .entry: "P1"
        case .searching: "P2"
        case .available: "P3"
        case .hold: "P4"
        case .press: "P5"
        case .pairing: "P6"
        case .paired: "P7"
        case .cantFind: "E1"
        case .bluetoothOff: "E2"
        case .bluetoothDenied: "E3"
        case .failed: "E4"
        }
    }

    /// The dark screens have no illustration area.
    var isDark: Bool {
        switch self {
        case .entry, .searching, .available, .cantFind, .bluetoothOff, .bluetoothDenied, .failed: true
        default: false
        }
    }

    /// The problem screens keep the dark frame; the rest are photo screens.
    var isError: Bool {
        switch self {
        case .cantFind, .bluetoothOff, .bluetoothDenied, .failed: true
        default: false
        }
    }

    /// Where the back chevron goes, from P3 onward.
    var previous: CapStep? {
        switch self {
        case .available, .cantFind: .entry
        case .hold: .available
        case .press, .failed: .hold
        case .pairing: .press
        default: nil
        }
    }
}

/// The steps that share the screw-on screen (Part 4, section 9b).
enum FitStep: String, CaseIterable, Sendable {
    case screw          // S1
    case checking       // S2
    case on             // S3
    case notTight       // F1
    case noFit          // F2
    case empty          // F3
    case lostConnection // F4

    var code: String {
        switch self {
        case .screw: "S1"
        case .checking: "S2"
        case .on: "S3"
        case .notTight: "F1"
        case .noFit: "F2"
        case .empty: "F3"
        case .lostConnection: "F4"
        }
    }

    var isError: Bool {
        switch self {
        case .notTight, .noFit, .empty, .lostConnection: true
        default: false
        }
    }
}

/// A cap the fake search found.
struct FoundCap: Equatable, Sendable, Identifiable {
    var serial: String
    /// 0...1, strongest first.
    var signal: Double
    var id: String { serial }
}

struct CapSetupState: Equatable, Sendable {
    var step: CapStep = .entry
    var fit: FitStep = .screw
    /// 0...3: how it opens, try it, your cap noticed, all set.
    var tutorial = 0
    var tutorialOpened = false
    var tutorialClosed = false
    var found: [FoundCap] = []
    /// A fast re-pair after the fit check lost the connection: no search.
    var isRepairing = false
    /// How many times each fit error has been shown.
    var fitFailures: [FitStep: Int] = [:]
    /// The cap's own count, once the fit check has run.
    var capCount: Int?
}

/// What the fake cap does, set from the debug menu.
struct CapFlowDebug: Equatable, Sendable {
    enum Search: String, CaseIterable, Identifiable, Sendable {
        case found, neverFound, several
        var id: String { rawValue }
        var label: String {
            switch self {
            case .found: "Cap found"
            case .neverFound: "Never found"
            case .several: "Several found"
            }
        }
    }

    enum Fit: String, CaseIterable, Identifiable, Sendable {
        case success, notTight, noFit, empty, lostConnection
        var id: String { rawValue }
        var label: String {
            switch self {
            case .success: "Success"
            case .notTight: "F1 · Not tight"
            case .noFit: "F2 · Doesn't fit"
            case .empty: "F3 · Empty"
            case .lostConnection: "F4 · Lost connection"
            }
        }

        var step: FitStep {
            switch self {
            case .success: .on
            case .notTight: .notTight
            case .noFit: .noFit
            case .empty: .empty
            case .lostConnection: .lostConnection
            }
        }
    }

    var search: Search = .found
    var bluetoothOff = false
    var bluetoothDenied = false
    var pairingFails = false
    var fit: Fit = .success
    var countMismatch = false
}
