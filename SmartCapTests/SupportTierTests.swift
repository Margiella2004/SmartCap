import Foundation
import Testing
@testable import SmartCap

/// The support tiers in Part 10, section 5: one test per tier, then the edges.
@Suite("Support tiers")
struct SupportTierTests {
    let calendar = ScheduleEngineTests.calendar()

    func day(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day))!
    }

    func entry(
        _ day: Int, mood: Int, anxiety: Int? = nil,
        third: MoodEntry.ThirdKind = .anxiety,
        effects: [String: MoodEntry.Severity] = [:]
    ) -> MoodEntry {
        MoodEntry(
            date: self.day(day), mood: mood, thirdKind: third, thirdValue: anxiety,
            sideEffects: effects, phase: .starting
        )
    }

    func tier(_ today: MoodEntry, _ recent: [MoodEntry] = [], asked: Bool = false) -> SupportTier {
        supportTier(today: today, recent: recent, phase: .starting, askedForHelp: asked, calendar: calendar)
    }

    @Test("Tier 0, okay: everything else")
    func okay() {
        #expect(tier(entry(8, mood: 3)) == .okay)
        #expect(tier(entry(8, mood: 5, anxiety: 1)) == .okay)
        #expect(tier(entry(8, mood: 4), [entry(7, mood: 5), entry(6, mood: 4)]) == .okay)
    }

    @Test("Tier 1, low day: mood is low today")
    func lowDay() {
        #expect(tier(entry(8, mood: 2), [entry(7, mood: 3), entry(6, mood: 3)]) == .lowDay)
        #expect(tier(entry(8, mood: 1, anxiety: 4), [entry(7, mood: 2)]) == .lowDay)
    }

    @Test("Tier 2, low for a while: low on 3 of the last 4 entries")
    func lowForAWhile() {
        let recent = [entry(7, mood: 2), entry(6, mood: 4), entry(5, mood: 1), entry(4, mood: 5)]
        #expect(tier(entry(8, mood: 2), recent) == .lowForAWhile)
        // Two of four is a low day, not a pattern.
        #expect(tier(entry(8, mood: 2), [entry(7, mood: 3), entry(6, mood: 4), entry(5, mood: 1)]) == .lowDay)
        // An okay day among lows still counts the pattern.
        #expect(tier(entry(8, mood: 3), [entry(7, mood: 2), entry(6, mood: 1), entry(5, mood: 2)]) == .lowForAWhile)
    }

    @Test("Tier 2: any side effect rated strong")
    func strongSideEffect() {
        #expect(tier(entry(8, mood: 4, effects: ["Nausea": .strong])) == .lowForAWhile)
        #expect(tier(entry(8, mood: 4, effects: ["Nausea": .moderate, "Headache": .mild])) == .okay)
    }

    @Test("Tier 2: mood two stops under the 7-day average")
    func sharpDrop() {
        let good = [entry(7, mood: 5), entry(6, mood: 5), entry(5, mood: 5)]
        #expect(tier(entry(8, mood: 3), good) == .lowForAWhile)
        #expect(tier(entry(8, mood: 4), good) == .okay)
        // Entries older than a week don't count toward the average.
        #expect(tier(entry(20, mood: 3), good) == .okay)
    }

    @Test("Tier 3, needs help now: very low with tension or restlessness, or asked")
    func needsHelpNow() {
        #expect(tier(entry(8, mood: 1, anxiety: 2)) == .needsHelpNow)
        #expect(tier(entry(8, mood: 1, anxiety: 1)) == .needsHelpNow)
        #expect(tier(entry(8, mood: 1, effects: [MoodEntry.restless: .mild])) == .needsHelpNow)
        #expect(tier(entry(8, mood: 5), asked: true) == .needsHelpNow)
        // Low, not very low, with tension is a low day.
        #expect(tier(entry(8, mood: 2, anxiety: 1)) == .lowDay)
        // In later phases the third slider isn't anxiety, so it can't raise the tier.
        #expect(tier(entry(8, mood: 1, anxiety: 1, third: .enjoyment)) == .lowDay)
    }

    @Test("Edge: the first entry ever")
    func firstEntry() {
        #expect(tier(entry(8, mood: 1)) == .lowDay)
        #expect(tier(entry(8, mood: 2)) == .lowDay)
        #expect(tier(entry(8, mood: 3)) == .okay)
    }

    @Test("Edge: a missing optional slider never raises the tier")
    func missingSlider() {
        #expect(tier(entry(8, mood: 1, anxiety: nil)) == .lowDay)
        #expect(tier(entry(8, mood: 4, anxiety: nil)) == .okay)
    }

    @Test("Edge: None today means no side effects")
    func noneToday() {
        #expect(tier(entry(8, mood: 4, effects: [:])) == .okay)
        #expect(tier(entry(8, mood: 1, effects: [:])) == .lowDay)
    }

    @Test("Edge: editing today's entry doesn't count it twice")
    func editingToday() {
        let recent = [entry(8, mood: 1), entry(7, mood: 2), entry(6, mood: 4), entry(5, mood: 4)]
        #expect(tier(entry(8, mood: 2), recent) == .lowDay)
    }

    @Test("Thresholds live in SupportRules and can be tuned")
    func rulesAreTunable() {
        var strict = SupportRules.placeholder
        strict.lowDaysNeeded = 2
        let today = entry(8, mood: 2)
        let recent = [entry(7, mood: 2), entry(6, mood: 4)]
        #expect(supportTier(today: today, recent: recent, phase: .starting, calendar: calendar) == .lowDay)
        #expect(supportTier(today: today, recent: recent, phase: .starting, rules: strict, calendar: calendar) == .lowForAWhile)
    }

    @Test("Treatment phase: weeks 0–2 starting, 3–5 adjusting, 6 on steady; a dose change restarts")
    func phases() {
        let start = day(1)
        func phase(_ day: Int, change: Date? = nil) -> TreatmentPhase {
            TreatmentPhase(start: start, lastDoseChange: change, now: self.day(day), calendar: calendar)
        }
        #expect(phase(1) == .starting)
        #expect(phase(21) == .starting)      // day 20, still week 2
        #expect(phase(22) == .adjusting)     // day 21, week 3
        #expect(TreatmentPhase(week: 5) == .adjusting)
        #expect(TreatmentPhase(week: 6) == .steady)
        #expect(TreatmentPhase.week(start: start, now: day(22), calendar: calendar) == 3)
        #expect(phase(30, change: day(28)) == .starting)
        #expect(TreatmentPhase.starting.thirdSlider == .anxiety)
        #expect(TreatmentPhase.adjusting.thirdSlider == .enjoyment)
        #expect(TreatmentPhase.steady.thirdSlider == .feelingFlat)
    }
}
