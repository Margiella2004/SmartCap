import Foundation
import Testing
@testable import SmartCap

@MainActor
@Suite("Dose state")
struct DoseTests {
    private func morning(hour: Int = 8, minute: Int = 12) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date())!
    }

    @Test func phasesMapToTheFourSteps() {
        #expect(DoseState.Phase.aboutToTake.step == 1)
        #expect(DoseState.Phase.ringing.step == 1)
        #expect(DoseState.Phase.paused.step == 1)
        #expect(DoseState.Phase.capOpen.step == 2)
        #expect(DoseState.Phase.pillOut.step == 3)
        #expect(DoseState.Phase.taken.step == 4)
    }

    @Test func nextPhaseWalksToTakenAndCountsOnePill() {
        let store = DoseStore()
        let now = morning()
        store.setPhase(.aboutToTake, at: now)
        #expect(store.state.pillsLeft == 25)
        store.nextPhase(at: now)
        #expect(store.state.phase == .ringing)
        store.nextPhase(at: now)
        #expect(store.state.phase == .capOpen)
        #expect(store.state.pillsLeft == 25)
        store.nextPhase(at: now)
        #expect(store.state.phase == .pillOut)
        #expect(store.state.pillsLeft == 24)
        store.nextPhase(at: now)
        #expect(store.state.phase == .taken)
        #expect(store.state.pillsLeft == 24)
        #expect(store.state.takenAt == now)
        #expect(store.state.record(on: now)?.takenAt == now)
        #expect(store.state.record(on: now)?.late == false)
    }

    @Test func undoGoesBackToPillOutAndSteppingBackRestoresThePill() {
        let store = DoseStore()
        let now = morning()
        store.markTaken(at: now)
        #expect(store.state.pillsLeft == 24)
        store.undoTaken(at: now)
        #expect(store.state.phase == .pillOut)
        #expect(store.state.takenAt == nil)
        #expect(store.state.pillsLeft == 24)
        #expect(store.state.record(on: now) == nil)
        store.setPhase(.aboutToTake, at: now)
        #expect(store.state.pillsLeft == 25)
    }

    @Test func aDoseInTheLastHourIsLate() {
        let store = DoseStore()
        let late = morning(hour: 10, minute: 41)
        store.markTaken(at: late)
        #expect(store.state.record(on: late)?.late == true)
    }

    @Test func theAlertPausesTwiceThenRingsAgain() {
        let store = DoseStore()
        let now = morning()
        store.setPhase(.ringing, at: now)
        #expect(store.pauseAlert(at: now))
        #expect(store.state.phase == .paused)
        #expect(store.state.pausedUntil == now.addingTimeInterval(600))

        store.tick(at: now.addingTimeInterval(599))
        #expect(store.state.phase == .paused)
        store.tick(at: now.addingTimeInterval(600))
        #expect(store.state.phase == .ringing)
        #expect(store.state.pausedUntil == nil)

        #expect(store.pauseAlert(at: now))
        store.setPhase(.ringing, at: now)
        #expect(!store.state.canPause)
        #expect(!store.pauseAlert(at: now))
        #expect(store.state.phase == .ringing)
    }

    @Test func onlyTheMostUrgentWarningShows() {
        let store = DoseStore()
        #expect(store.state.warning == nil)
        store.setCapIssue(.batteryLow)
        #expect(store.state.warning == .batteryLow)
        store.setCapConnected(false)
        #expect(store.state.warning == .capNotResponding)
        store.setFlag(\.noPillTaken, true)
        #expect(store.state.warning == .noPillTaken)
        store.setFlag(\.capLeftOpen, true)
        #expect(store.state.warning == .capLeftOpen)
        store.setFlag(\.twoPillsOut, true)
        #expect(store.state.warning == .twoPillsOut)
    }

    @Test func proximityWaitsForTheDebounceButDebugIsInstant() async throws {
        let store = DoseStore()
        store.proximityDebounce = 0.15
        store.reportProximity(.near)
        #expect(store.state.proximity == .sameHome)
        // A reading that doesn't hold is dropped.
        store.reportProximity(.sameHome)
        try await Task.sleep(for: .seconds(0.3))
        #expect(store.state.proximity == .sameHome)

        store.reportProximity(.near)
        try await Task.sleep(for: .seconds(0.4))
        #expect(store.state.proximity == .near)

        store.setProximity(.outOfRange)
        #expect(store.state.proximity == .outOfRange)
    }

    @Test func missedIsRecordedAndResetTodayClearsIt() {
        let store = DoseStore()
        let now = morning()
        store.setPhase(.missed, at: now)
        #expect(store.state.record(on: now)?.missed == true)
        store.setFlag(\.capLeftOpen, true)
        store.resetToday(at: now)
        #expect(store.state.phase == .aboutToTake)
        #expect(store.state.record(on: now) == nil)
        #expect(store.state.warning == nil)
    }

    @Test func seededHistoryHasTakenLateMissedAndMoods() {
        let store = DoseStore()
        store.seedHistory()
        let history = store.state.history
        #expect(history.count == 21)
        #expect(history.contains { $0.missed })
        #expect(history.contains { $0.late })
        #expect(history.contains { $0.takenAt != nil && !$0.late })
        #expect(history.contains { $0.mood != nil })
        #expect(history.allSatisfy { !$0.missed || $0.mood == nil })
        #expect(history.allSatisfy { ($0.mood ?? 3) >= 1 && ($0.mood ?? 3) <= 5 })
    }

    @Test func stateSurvivesARelaunch() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dose-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let now = morning()
        let store = DoseStore(fileURL: url)
        store.setProximity(.near)
        store.markTaken(at: now)
        store.setMood(4, on: now)

        let restored = DoseStore(fileURL: url)
        #expect(restored.state == store.state)
        #expect(restored.state.record(on: now)?.mood == 4)
    }

    @Test func pauseLengthFollowsSettings() {
        let store = DoseStore()
        let now = morning()
        store.updateSettings { $0.pauseMinutes = 5 }
        store.setPhase(.ringing, at: now)
        #expect(store.pauseAlert(at: now))
        #expect(store.state.pausedUntil == now.addingTimeInterval(300))
    }

    @Test func olderSavedStateStillDecodes() throws {
        let json = #"{"phase":"ringing","pillsLeft":12,"history":[]}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let state = try decoder.decode(DoseState.self, from: Data(json.utf8))
        #expect(state.phase == .ringing)
        #expect(state.pillsLeft == 12)
        #expect(state.settings == CapSettings())
        #expect(state.window.label == "Morning")
    }

    @Test func settingsReadTheWayTheListShowsThem() {
        var settings = CapSettings()
        #expect(settings.quietHoursText == "11:30 pm–7 am")
        settings.quietEnd = 7 * 60 + 30
        #expect(settings.quietHoursText == "11:30 pm–7:30 am")
        #expect(!settings.showNameOnLockScreen)
    }

    @Test func theLiveActivityAgreesWithTheStore() {
        let store = DoseStore()
        let now = morning()
        store.setPhase(.ringing, at: now)
        var content = DoseActivityAttributes.ContentState(store.state, at: now)
        #expect(content.statusText == "Your cap is ringing")
        #expect(content.step == 1)
        #expect(content.pillsLeft == 25)
        #expect(!content.showName)

        store.updateSettings { $0.showNameOnLockScreen = true }
        store.setPhase(.pillOut, at: now)
        content = DoseActivityAttributes.ContentState(store.state, at: now)
        #expect(content.statusText == "Close your cap")
        #expect(content.step == 3)
        #expect(content.pillsLeft == 24)
        #expect(content.showName)

        store.markTaken(at: now)
        content = DoseActivityAttributes.ContentState(store.state, at: now)
        #expect(content.statusText == "Taken at 8:12")
        #expect(content.step == 4)
    }

    @Test func everyChangeIsReported() {
        let store = DoseStore()
        var phases: [DoseState.Phase] = []
        store.onChange = { phases.append($0.phase) }
        store.setPhase(.aboutToTake)
        store.setPhase(.aboutToTake)
        store.nextPhase()
        #expect(phases == [.aboutToTake, .ringing])
    }

    @Test func dayStatusCoversEveryCircle() {
        let calendar = Calendar.current
        let today = morning()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        var record = DoseState.DayRecord(date: calendar.startOfDay(for: yesterday))
        #expect(DayStatus(day: yesterday, today: today, record: nil) == .empty)
        record.missed = true
        #expect(DayStatus(day: yesterday, today: today, record: record) == .missed)
        record.missed = false
        record.takenAt = yesterday
        #expect(DayStatus(day: yesterday, today: today, record: record) == .taken)
        record.late = true
        #expect(DayStatus(day: yesterday, today: today, record: record) == .takenLate)
        #expect(DayStatus(day: today, today: today, record: nil) == .todayPending)
        #expect(DayStatus(day: tomorrow, today: today, record: nil) == .future)
    }

    @Test func onboardingCountIsAdoptedOnce() {
        let store = DoseStore()
        store.adoptOnboarding(pillCount: 30, lastDoseTakenAt: nil)
        #expect(store.state.pillsLeft == 30)
        store.adoptOnboarding(pillCount: 12, lastDoseTakenAt: nil)
        #expect(store.state.pillsLeft == 30)
    }
}
