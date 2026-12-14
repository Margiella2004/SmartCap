import Foundation

/// Whether the person is home, for away reminders (Part 5.6).
///
/// The real build would use `CLMonitor` with one circular region around the
/// home, asking for "Always" only when away reminders are turned on. This
/// prototype never reads the phone's location: the fake reports whatever the
/// test controls set.
@MainActor
protocol LocationService: AnyObject {
    /// True when the phone is inside the home region.
    var isHome: Bool { get }
    /// Starts watching the home region. The fake does nothing.
    func startMonitoring()
}

/// Reads "home" or "away" from the dose's proximity, which the test controls set.
@MainActor
final class FakeLocationService: LocationService {
    private let dose: DoseStore

    init(dose: DoseStore) {
        self.dose = dose
    }

    var isHome: Bool { dose.state.proximity != .outOfRange }

    func startMonitoring() {}
}
