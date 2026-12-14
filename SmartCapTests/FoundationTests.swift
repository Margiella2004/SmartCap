import Foundation
import Testing
@testable import SmartCap

@Suite("Foundation")
@MainActor
struct FoundationTests {
    private func makeLog() -> (EventLog, URL, UserDefaults) {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).jsonl")
        let defaults = UserDefaults(suiteName: "foundation-\(UUID().uuidString)")!
        return (EventLog(fileURL: url, defaults: defaults), url, defaults)
    }

    @Test func eventLogWritesOneJSONObjectPerLineWithTheParticipant() throws {
        let (log, url, _) = makeLog()
        log.participantID = "P07"
        log.record("screen_view", ["screen": "home"])
        log.record("dose_phase", ["to": "taken"])

        let lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n")
        #expect(lines.count == 2)
        for line in lines {
            let object = try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
            #expect(object?["participant"] as? String == "P07")
            #expect(object?["time"] is String)
        }
    }

    @Test func eventLogReloadsWhatItWrote() {
        let (log, url, defaults) = makeLog()
        log.record("first")
        log.record("second", ["a": "b"])
        let reloaded = EventLog(fileURL: url, defaults: defaults)
        #expect(reloaded.events.map(\.name) == ["first", "second"])
        #expect(reloaded.events.last?.details == ["a": "b"])
    }

    @Test func nextParticipantCountsUpAndIsRemembered() {
        let (log, url, defaults) = makeLog()
        #expect(log.participantID == "P01")
        log.nextParticipant()
        #expect(log.participantID == "P02")
        #expect(log.events.last?.name == "participant_started")
        #expect(EventLog(fileURL: url, defaults: defaults).participantID == "P02")
    }

    @Test func clearingTheLogEmptiesTheFile() throws {
        let (log, url, _) = makeLog()
        log.record("something")
        log.clear()
        #expect(log.events.isEmpty)
        #expect(try String(contentsOf: url, encoding: .utf8).isEmpty)
    }

    @Test func everyPlannedScreenHasItsOwnRoute() {
        let routes = PlannedScreen.all.map(\.route)
        #expect(Set(routes).count == routes.count)
        for screen in PlannedScreen.all {
            #expect(screen.route.catalogued == screen)
            #expect((screen.route.planned == nil) == screen.isBuilt)
            #expect((1...16).contains(screen.milestone))
        }
    }

    @Test func plannedScreensChainInTheBriefsOrder() {
        // A placeholder leads to the next one in its area, and stops at the end of it.
        if let first = PlannedScreen.all.first(where: { !$0.isBuilt }) {
            let group = PlannedScreen.all.filter { $0.area == first.area }
            let index = group.firstIndex(of: first)!
            #expect(first.next == (index + 1 < group.count ? group[index + 1].route : nil))
        }
        #expect(Route.placeDose.planned == nil)
        // Built screens are no longer placeholders, and their trail is the real flow.
        #expect(Route.addMedication.planned == nil)
        #expect(Route.trail(to: .medicationType) == [.scanIntro, .medicationType])
        #expect(Route.trail(to: .labelScan) == [.scanIntro, .labelScan])
        #expect(Route.trail(to: .addMedication) == [.scanIntro, .addMedication])
    }

    @Test func builtScreensAreNotPlanned() {
        for route in [Route.welcome, .home, .space, .scanChoice] {
            #expect(route.planned == nil)
        }
    }

    @Test func testModeIsOnUnlessTurnedOff() {
        let saved = UserDefaults.standard.bool(forKey: TestMode.key)
        defer { UserDefaults.standard.set(saved, forKey: TestMode.key) }
        UserDefaults.standard.removeObject(forKey: TestMode.key)
        #expect(TestMode.isOn)
        TestMode.isOn = false
        #expect(!TestMode.isOn)
        TestMode.isOn = true
        #expect(TestMode.isOn)
        #expect(TestMode.description(of: "call 988") == "Test mode: this would call 988")
    }
}
