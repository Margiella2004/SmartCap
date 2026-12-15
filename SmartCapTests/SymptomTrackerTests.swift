import Foundation
import Testing
@testable import SmartCap

/// Following a symptom from the day it's ticked until it's gone.
@Suite("Symptom tracker")
struct SymptomTrackerTests {
    let calendar = ScheduleEngineTests.calendar()

    func day(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day))!
    }

    func entry(
        _ day: Int, _ effects: [String: MoodEntry.Severity] = [:],
        closed: [String]? = nil, kept: [String]? = nil
    ) -> MoodEntry {
        MoodEntry(
            date: self.day(day), mood: 3, thirdKind: .anxiety, sideEffects: effects, phase: .starting,
            symptomsClosed: closed, symptomsKept: kept
        )
    }

    func tracked(_ entries: [MoodEntry], before day: Int) -> [SymptomTracker.Tracked] {
        SymptomTracker.tracked(in: entries, before: self.day(day), calendar: calendar)
    }

    @Test("A ticked symptom is tracked from then on, at its latest strength")
    func starts() throws {
        let entries = [entry(1, ["Nausea": .mild]), entry(2, ["Nausea": .strong])]
        let nausea = try #require(tracked(entries, before: 3).first)
        #expect(nausea.name == "Nausea")
        #expect(nausea.startedOn == day(1))
        #expect(nausea.last == .strong)
        #expect(nausea.day(on: day(3), calendar: calendar) == 3)
        // Not before it was first ticked, and not counting the day itself.
        #expect(tracked(entries, before: 1).isEmpty)
    }

    @Test("Three check-ins in a row without it ask whether it's gone; days skipped don't count")
    func noneStreak() {
        var entries = [entry(1, ["Nausea": .mild]), entry(2), entry(4)]
        #expect(SymptomTracker.due(in: entries, on: day(4), calendar: calendar).isEmpty)
        entries.append(entry(7))
        #expect(SymptomTracker.due(in: entries, on: day(7), calendar: calendar).map(\.name) == ["Nausea"])
    }

    @Test("Noticing it again restarts the count")
    func noticedAgain() {
        let entries = [
            entry(1, ["Nausea": .mild]), entry(2), entry(3),
            entry(4, ["Nausea": .mild]), entry(5),
        ]
        #expect(tracked(entries, before: 6).first?.noneStreak == 1)
        #expect(SymptomTracker.due(in: entries, on: day(5), calendar: calendar).isEmpty)
    }

    @Test("Yes, still noticing it: asked again only after another three at None")
    func kept() {
        var entries = [
            entry(1, ["Nausea": .mild]), entry(2), entry(3),
            entry(4, kept: ["Nausea"]),
        ]
        #expect(SymptomTracker.due(in: entries, on: day(4), calendar: calendar).isEmpty)
        entries += [entry(5), entry(6)]
        #expect(SymptomTracker.due(in: entries, on: day(6), calendar: calendar).isEmpty)
        entries.append(entry(7))
        #expect(SymptomTracker.due(in: entries, on: day(7), calendar: calendar).map(\.name) == ["Nausea"])
    }

    @Test("No, it's gone: tracking stops; ticked again later, it starts a new run")
    func closedAndBack() throws {
        var entries = [entry(1, ["Nausea": .mild]), entry(2, closed: ["Nausea"])]
        #expect(tracked(entries, before: 3).isEmpty)
        entries.append(entry(9, ["Nausea": .moderate]))
        let again = try #require(tracked(entries, before: 10).first)
        #expect(again.startedOn == day(9))
        #expect(again.noneStreak == 0)
    }

    @Test("Strongest first, then the newest")
    func order() {
        let entries = [
            entry(1, ["Headache": .mild, "Tired": .strong]),
            entry(2, ["Nausea": .mild]),
            entry(3, ["Tired": .strong, "Nausea": .mild]),
        ]
        #expect(tracked(entries, before: 4).map(\.name) == ["Tired", "Nausea", "Headache"])
    }
}
