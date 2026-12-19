import Foundation
import Observation

/// Holds `DoseState`, saves it to the App Group, and owns every rule about how
/// it changes. Views read `state` and call the intents.
@MainActor
@Observable
final class DoseStore {
    static let appGroupID = "group.smartcap.prototype"

    private(set) var state: DoseState

    /// How long a new proximity reading must hold before the UI switches.
    @ObservationIgnored var proximityDebounce: TimeInterval = 1.5
    /// How long "Pause alert" lasts, from Settings.
    var pauseLength: TimeInterval { TimeInterval(state.settings.pauseMinutes * 60) }
    /// Called after every change, so the Live Activity can follow.
    @ObservationIgnored var onChange: ((DoseState) -> Void)?

    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private var proximityTask: Task<Void, Never>?
    @ObservationIgnored private var pauseTask: Task<Void, Never>?
    @ObservationIgnored private var walkTask: Task<Void, Never>?
    @ObservationIgnored private let calendar = Calendar.current

    /// `fileURL` nil keeps everything in memory, for tests and previews.
    init(fileURL: URL? = nil) {
        self.fileURL = fileURL
        if let fileURL, let data = try? Data(contentsOf: fileURL),
           let saved = try? Self.decoder.decode(DoseState.self, from: data) {
            state = saved
        } else {
            state = DoseState()
        }
        schedulePauseEnd()
    }

    /// The store the app, its intents and notifications share.
    static let shared: DoseStore = {
        let store = DoseStore(fileURL: sharedFileURL)
        store.onChange = { DoseActivityCenter.shared.sync($0) }
        return store
    }()

    /// `dose.json` in the App Group container. Falls back to Application Support
    /// when the build has no App Group entitlement, so the app still runs.
    static var sharedFileURL: URL {
        let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
        if let container { return container.appendingPathComponent("dose.json") }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        return support.appendingPathComponent("dose.json")
    }

    // MARK: Proximity

    /// A reading from the cap. It only reaches the UI once it has held steady
    /// for `proximityDebounce`, so the module never flickers.
    func reportProximity(_ proximity: DoseState.Proximity) {
        proximityTask?.cancel()
        proximityTask = nil
        guard proximity != state.proximity else { return }
        let delay = proximityDebounce
        proximityTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            self?.setProximity(proximity)
        }
    }

    /// Applies at once, skipping the debounce. The debug menu uses this.
    func setProximity(_ proximity: DoseState.Proximity) {
        proximityTask?.cancel()
        proximityTask = nil
        guard proximity != state.proximity else { return }
        change { $0.proximity = proximity }
    }

    /// Debug: across the home, then next to the bottle after `delay`.
    func walkToBottle(delay: TimeInterval = 2) {
        walkTask?.cancel()
        setProximity(.sameHome)
        walkTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            self?.setProximity(.near)
        }
    }

    // MARK: Phases

    /// Moves to any phase, keeping the pill count, the taken time and today's
    /// history in step with it.
    func setPhase(_ phase: DoseState.Phase, at now: Date = Date()) {
        change { state in
            state.phase = phase

            if phase.hasPillOut, !state.pillCountedToday {
                state.pillsLeft = max(0, state.pillsLeft - 1)
                state.pillCountedToday = true
            } else if !phase.hasPillOut, state.pillCountedToday {
                state.pillsLeft += 1
                state.pillCountedToday = false
            }

            if phase == .paused {
                if state.pausedUntil == nil {
                    state.pausedUntil = now.addingTimeInterval(pauseLength)
                }
            } else {
                state.pausedUntil = nil
            }
            if phase == .upcoming {
                state.pauseCount = 0
            }

            if phase == .taken {
                let takenAt = state.takenAt ?? now
                let late = state.window.isLate(takenAt, calendar: calendar)
                state.takenAt = takenAt
                Self.updateRecord(in: &state, on: now, calendar: calendar) { record in
                    record.takenAt = takenAt
                    record.missed = false
                    record.late = late
                }
            } else {
                state.takenAt = nil
                Self.updateRecord(in: &state, on: now, calendar: calendar) { record in
                    record.takenAt = nil
                    record.late = false
                    record.missed = phase == .missed
                }
            }
        }
        schedulePauseEnd()
    }

    /// aboutToTake → ringing → capOpen → pillOut → taken.
    func nextPhase(at now: Date = Date()) {
        let next: DoseState.Phase? = switch state.phase {
        case .upcoming, .missed, .away: .aboutToTake
        case .aboutToTake: .ringing
        case .ringing, .paused: .capOpen
        case .capOpen: .pillOut
        case .pillOut: .taken
        case .taken: nil
        }
        if let next { setPhase(next, at: now) }
    }

    func ringCap(at now: Date = Date()) {
        guard state.phase.step <= 1, state.phase != .away, state.phase != .missed else { return }
        setPhase(.ringing, at: now)
    }

    /// Pauses the alert. At most twice per window.
    @discardableResult
    func pauseAlert(at now: Date = Date()) -> Bool {
        guard state.phase == .ringing || state.phase == .aboutToTake, state.canPause else { return false }
        change {
            $0.pauseCount += 1
            $0.pausedUntil = now.addingTimeInterval(pauseLength)
        }
        setPhase(.paused, at: now)
        return true
    }

    /// The manual fallback: "I took it".
    func markTaken(at now: Date = Date()) {
        guard state.phase != .taken else { return }
        setPhase(.taken, at: now)
    }

    /// Undo goes back to the pill being out of the bottle.
    func undoTaken(at now: Date = Date()) {
        guard state.phase == .taken else { return }
        setPhase(.pillOut, at: now)
    }

    /// Ends a pause that has run out. Called by the store's own timer, and by
    /// anything that wakes up later, such as the Live Activity.
    func tick(at now: Date = Date()) {
        guard state.phase == .paused, let until = state.pausedUntil, now >= until else { return }
        setPhase(.ringing, at: now)
    }

    private func schedulePauseEnd() {
        pauseTask?.cancel()
        pauseTask = nil
        guard state.phase == .paused, let until = state.pausedUntil else { return }
        let wait = max(until.timeIntervalSinceNow, 0)
        pauseTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(wait)) } catch { return }
            self?.tick()
        }
    }

    // MARK: Cap and warnings

    func setFlag(_ keyPath: WritableKeyPath<DoseState.Flags, Bool>, _ isOn: Bool) {
        change { $0.flags[keyPath: keyPath] = isOn }
    }

    func setCapIssue(_ issue: DoseState.CapIssue) {
        change { $0.capIssue = issue }
    }

    func setCapConnected(_ isConnected: Bool) {
        change { $0.isCapConnected = isConnected }
    }

    func setPillsLeft(_ count: Int) {
        change { $0.pillsLeft = max(0, count) }
    }

    func setMedicationName(_ name: String) {
        change { $0.medicationName = name }
    }

    func updateSettings(_ body: (inout CapSettings) -> Void) {
        change { body(&$0.settings) }
    }

    /// Written by `RoutineCoordinator` whenever the routine, the anchor time,
    /// the pins or the spot change, so Home, the Live Activity and
    /// notifications all read the same plan.
    func applyPlan(schedule: DoseSchedule?, anchorName: String?, spotName: String?, roomName: String?) {
        change {
            $0.schedule = schedule
            $0.anchorName = anchorName
            if let spotName { $0.spotName = spotName }
            if let roomName { $0.roomName = roomName }
        }
    }

    func setSpot(name: String, room: String) {
        guard name != state.spotName || room != state.roomName else { return }
        change {
            $0.spotName = name
            $0.roomName = room
        }
    }

    /// Copies the pill count and last dose from onboarding in, once.
    func adoptOnboarding(pillCount: Int, lastDoseTakenAt: Date?, at now: Date = Date()) {
        guard !state.adoptedOnboarding else { return }
        change {
            $0.pillsLeft = pillCount
            $0.adoptedOnboarding = true
        }
        if let lastDoseTakenAt, calendar.isDate(lastDoseTakenAt, inSameDayAs: now) {
            // That dose is already off the count.
            change {
                $0.pillCountedToday = true
                $0.takenAt = lastDoseTakenAt
            }
            setPhase(.taken, at: now)
        }
    }

    // MARK: The schedule

    /// A new window opens: yesterday's dose is done with, whatever it was.
    /// The pill it took stays off the count.
    func startNewDoseDay(at now: Date = Date()) {
        pauseTask?.cancel()
        change { state in
            state.phase = .upcoming
            state.pillCountedToday = false
            state.takenAt = nil
            state.pausedUntil = nil
            state.pauseCount = 0
            state.flags = DoseState.Flags()
            state.windowClosingSoon = false
        }
    }

    /// The ladder's last call: the Live Activity says when the window closes.
    func setWindowClosingSoon(_ isClosing: Bool) {
        change { $0.windowClosingSoon = isClosing }
    }

    /// Records how a day went against its window, once it is known.
    func annotate(
        day: Date, status: DoseStatus?, source: DoseSource?, schedule: DoseSchedule?
    ) {
        change { state in
            Self.updateRecord(in: &state, on: day, calendar: calendar) { record in
                record.status = status
                record.source = source
                record.expected = schedule?.expected
                record.opens = schedule?.opens
                record.closes = schedule?.closes
                if let status {
                    record.late = status == .late
                    record.missed = status == .missed
                }
            }
        }
    }

    /// Debug: swaps the whole history for a seeded one.
    func replaceHistory(_ records: [DoseState.DayRecord]) {
        change { $0.history = records.sorted { $0.date < $1.date } }
    }

    /// Puts back a copy of `state` taken earlier (used by the presentation).
    func restore(_ earlier: DoseState) {
        change { $0 = earlier }
    }

    // MARK: History

    func setMood(_ mood: Int?, on day: Date = Date()) {
        change { state in
            Self.updateRecord(in: &state, on: day, calendar: calendar) { $0.mood = mood }
        }
    }

    /// Today back to the start: the reminder showing, nothing taken, no warnings.
    func resetToday(at now: Date = Date()) {
        proximityTask?.cancel()
        walkTask?.cancel()
        setPhase(.aboutToTake, at: now)
        change { state in
            state.pauseCount = 0
            state.flags = DoseState.Flags()
            state.capIssue = .none
            state.isCapConnected = true
            state.history.removeAll { calendar.isDate($0.date, inSameDayAs: now) }
        }
    }

    /// Back to a first launch: the debug menu's "Reset onboarding".
    func eraseAll() {
        proximityTask?.cancel()
        walkTask?.cancel()
        pauseTask?.cancel()
        change { $0 = DoseState() }
    }

    /// Three weeks before today: mostly taken, some late, some missed, some moods.
    func seedHistory(weeks: Int = 3, at now: Date = Date()) {
        let today = calendar.startOfDay(for: now)
        var records = state.history.filter { calendar.isDate($0.date, inSameDayAs: now) }
        for offset in 1...(weeks * 7) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            var record = DoseState.DayRecord(date: day)
            if offset % 7 == 4 {
                record.missed = true
            } else if offset % 5 == 0 {
                record.takenAt = calendar.date(bySettingHour: 10, minute: 41, second: 0, of: day)
                record.late = true
            } else {
                let minute = 4 + (offset * 7) % 40
                record.takenAt = calendar.date(bySettingHour: 8, minute: minute, second: 0, of: day)
            }
            if !record.missed, offset % 3 != 0 {
                record.mood = 2 + (offset * 5) % 4
            }
            records.append(record)
        }
        change { $0.history = records.sorted { $0.date < $1.date } }
    }

    // MARK: Saving

    private func change(_ body: (inout DoseState) -> Void) {
        var next = state
        body(&next)
        guard next != state else { return }
        state = next
        save()
        onChange?(next)
    }

    /// Updates the record for `day`, creating it if needed, and drops it again
    /// if it ends up saying nothing.
    private static func updateRecord(
        in state: inout DoseState,
        on day: Date,
        calendar: Calendar,
        _ body: (inout DoseState.DayRecord) -> Void
    ) {
        let index = state.history.firstIndex { calendar.isDate($0.date, inSameDayAs: day) }
        var record = index.map { state.history[$0] } ?? DoseState.DayRecord(date: calendar.startOfDay(for: day))
        body(&record)
        let isEmpty = record.takenAt == nil && !record.missed && record.mood == nil
        if let index {
            if isEmpty {
                state.history.remove(at: index)
            } else {
                state.history[index] = record
            }
        } else if !isEmpty {
            state.history.append(record)
            state.history.sort { $0.date < $1.date }
        }
    }

    private func save() {
        guard let fileURL, let data = try? Self.encoder.encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
