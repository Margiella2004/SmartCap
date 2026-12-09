import Foundation
import Testing
@testable import SmartCap

/// The schedule rules in Part 5 of the brief. Tests 1–12 are the ones listed
/// in section 5.12, in order.
@Suite("ScheduleEngine")
struct ScheduleEngineTests {
    static func calendar(_ zone: String = "America/New_York") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    let calendar = ScheduleEngineTests.calendar()

    /// December 2026: the 8th is a Tuesday, the 12th a Saturday.
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0, in calendar: Calendar? = nil) -> Date {
        let calendar = calendar ?? self.calendar
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func anchor(
        _ hour: Int, _ minute: Int = 0,
        relation: ScheduleAnchor.Relation = .before,
        weekend: ClockTime? = nil,
        confidence: ScheduleAnchor.Confidence = .set,
        lastKeptAt: Date? = nil
    ) -> ScheduleAnchor {
        ScheduleAnchor(
            activityId: UUID(), relation: relation, usualTime: ClockTime(hour, minute),
            weekendTime: weekend, confidence: confidence, askedAt: at(1, 9), lastKeptAt: lastKeptAt
        )
    }

    func schedule(
        _ anchor: ScheduleAnchor, day: Int = 8,
        settings: ReminderSettings = ReminderSettings(),
        timeOfDay: DoseTimeOfDay = .morning
    ) -> DoseSchedule {
        ScheduleEngine.doseSchedule(
            anchor: anchor, settings: settings, timeOfDay: timeOfDay, date: at(day, 12), calendar: calendar
        )
    }

    /// Taken days ending on `lastDay`, one per time, oldest first.
    func history(endingOn lastDay: Int, times: [(Int, Int)]) -> [DoseState.DayRecord] {
        times.enumerated().map { index, time in
            let day = lastDay - (times.count - 1 - index)
            return DoseState.DayRecord(date: calendar.startOfDay(for: at(day, 12)), takenAt: at(day, time.0, time.1))
        }
    }

    // MARK: 1–7, the window

    @Test("1. Seed: coffee at 8:00 gives D 8:10, 7:30–10:00 and the ladder")
    func seedWindowAndLadder() {
        let s = schedule(anchor(8))
        #expect(s.expected == at(8, 8, 10))
        #expect(s.opens == at(8, 7, 30))
        #expect(s.closes == at(8, 10))
        #expect(s.ladder == [
            LadderStep(kind: .capLight, at: at(8, 8, 10)),
            LadderStep(kind: .notification, at: at(8, 8, 20)),
            LadderStep(kind: .capSound, at: at(8, 8, 45)),
            LadderStep(kind: .lastCall, at: at(8, 9, 45)),
            LadderStep(kind: .close, at: at(8, 10)),
        ])
        #expect(s.label == "Morning dose")
        #expect(s.doseDay == calendar.startOfDay(for: at(8, 12)))
        #expect(ScheduleEngine.reminderSentence(for: s, calendar: calendar)
            == "We'll remind you around 8:20 if you haven't taken it. Your window closes at 10:00.")
    }

    @Test("2. Dose first, then wake up at 7:00: D 6:45, 6:05–8:35")
    func relationAfter() {
        let s = schedule(anchor(7, relation: .after))
        #expect(s.expected == at(8, 6, 45))
        #expect(s.opens == at(8, 6, 5))
        #expect(s.closes == at(8, 8, 35))
        #expect(ScheduleEngine.displayText(s.step(.notification)!.at, calendar: calendar) == "6:55")
    }

    @Test("3. Night: brush teeth at 10:30 PM closes 12:30 AM, on the evening's dose day")
    func nightWindowCrossesMidnight() {
        let s = schedule(anchor(22, 30), timeOfDay: .night)
        #expect(s.opens == at(8, 22))
        #expect(s.expected == at(8, 22, 40))
        #expect(s.closes == at(9, 0, 30))
        #expect(s.doseDay == calendar.startOfDay(for: at(8, 12)))
        #expect(s.label == "Night dose")
    }

    @Test("4. Quiet hours from 11:30 PM: no cap sound after 11:30, no last call")
    func quietHoursTrimTheNightLadder() {
        // 10:30 PM: the cap sound at 11:15 is before quiet hours; the last call at 12:15 is not.
        let early = schedule(anchor(22, 30), timeOfDay: .night)
        #expect(early.ladder.map(\.kind) == [.capLight, .notification, .capSound, .close])
        #expect(early.step(.capSound)?.at == at(8, 23, 15))

        // 11:00 PM: the cap sound would be at 11:45, inside quiet hours.
        let late = schedule(anchor(23), timeOfDay: .night)
        #expect(late.ladder.map(\.kind) == [.capLight, .notification, .close])

        // The morning ladder is untouched: 9:45 is after quiet hours end at 7.
        #expect(schedule(anchor(8)).ladder.map(\.kind) == [.capLight, .notification, .capSound, .lastCall, .close])
    }

    @Test("5. Different on weekends: Saturday uses the weekend time")
    func weekendTime() {
        let a = anchor(8, weekend: ClockTime(9))
        #expect(schedule(a, day: 11).expected == at(11, 8, 10))   // Friday
        #expect(schedule(a, day: 12).expected == at(12, 9, 10))   // Saturday
        #expect(schedule(a, day: 13).expected == at(13, 9, 10))   // Sunday
        #expect(schedule(a, day: 14).expected == at(14, 8, 10))   // Monday
    }

    @Test("6. Taken at 7:15, before the window opens: counts as on time")
    func earlyCountsAsOnTime() {
        let s = schedule(anchor(8))
        let status = ScheduleEngine.status(takenAt: at(8, 7, 15), schedule: s)
        #expect(status == .early)
        #expect(status?.countsAsOnTime == true)
        // More than two hours early belongs to no window.
        #expect(ScheduleEngine.status(takenAt: at(8, 5, 29), schedule: s) == nil)
        #expect(ScheduleEngine.status(takenAt: at(8, 5, 30), schedule: s) == .early)
    }

    @Test("7. Taken at 11:30 the same day: late")
    func lateAfterTheWindow() {
        let a = anchor(8)
        let s = schedule(a)
        #expect(ScheduleEngine.status(takenAt: at(8, 9, 59), schedule: s) == .onTime)
        #expect(ScheduleEngine.status(takenAt: at(8, 10), schedule: s) == .onTime)
        #expect(ScheduleEngine.status(takenAt: at(8, 11, 30), schedule: s) == .late)
        #expect(ScheduleEngine.status(takenAt: at(8, 11, 30), schedule: s)?.countsAsOnTime == false)

        // Once tomorrow's early allowance starts, a dose belongs to tomorrow.
        let next = ScheduleEngine.window(after: s, anchor: a, calendar: calendar)
        #expect(next.opens == at(9, 7, 30))
        #expect(ScheduleEngine.status(takenAt: at(8, 23), schedule: s, nextOpens: next.opens) == .late)
        #expect(ScheduleEngine.status(takenAt: at(9, 6), schedule: s, nextOpens: next.opens) == nil)
    }

    // MARK: 8–10, learning

    @Test("8. Five days taken at 8:30–8:40 with D 8:10: suggests around 8:35")
    func learningSuggestsTheMedian() throws {
        let a = anchor(8)
        let taken = history(endingOn: 11, times: [(8, 32), (8, 41), (8, 35), (8, 29), (8, 38)])
        let suggestion = try #require(
            ScheduleEngine.learnedTime(history: taken, anchor: a, now: at(12, 12), calendar: calendar)
        )
        #expect(suggestion.usuallyTakenAt == ClockTime(8, 35))
        #expect(suggestion.currentExpected == ClockTime(8, 10))
        // "Move it" sets the anchor time to 8:25, so D becomes 8:35.
        #expect(suggestion.suggestedUsualTime == ClockTime(8, 25))
        #expect(ScheduleEngine.expectedTime(for: suggestion.suggestedUsualTime, relation: .before) == ClockTime(8, 35))
        #expect(suggestion.samples.count == 5)
        #expect(suggestion.days == .everyDay)
    }

    @Test("9. Four taken days: nothing when the time was set, a suggestion when unsure")
    func learningNeedsEnoughDays() {
        let taken = history(endingOn: 11, times: [(8, 32), (8, 41), (8, 35), (8, 38)])
        let now = at(12, 12)
        #expect(ScheduleEngine.learnedTime(history: taken, anchor: anchor(8), now: now, calendar: calendar) == nil)
        let unsure = anchor(8, confidence: .unsure)
        #expect(ScheduleEngine.learnedTime(history: taken, anchor: unsure, now: now, calendar: calendar) != nil)
        // Three is enough when unsure; two is not.
        #expect(ScheduleEngine.learnedTime(
            history: Array(taken.suffix(3)), anchor: unsure, now: now, calendar: calendar) != nil)
        #expect(ScheduleEngine.learnedTime(
            history: Array(taken.suffix(2)), anchor: unsure, now: now, calendar: calendar) == nil)
    }

    @Test("10. After Keep: no suggestion again for 14 days")
    func keepSilencesLearning() {
        let taken = history(endingOn: 25, times: [(8, 32), (8, 41), (8, 35), (8, 29), (8, 38), (8, 36), (8, 33)])
        let kept = anchor(8, lastKeptAt: at(12, 9))
        #expect(ScheduleEngine.learnedTime(history: taken, anchor: kept, now: at(13, 9), calendar: calendar) == nil)
        #expect(ScheduleEngine.learnedTime(history: taken, anchor: kept, now: at(25, 23), calendar: calendar) == nil)
        #expect(ScheduleEngine.learnedTime(history: taken, anchor: kept, now: at(26, 9), calendar: calendar) != nil)
    }

    @Test("Learning: small differences, the first days and the off switch give nothing")
    func learningStaysQuiet() {
        let a = anchor(8)
        let close = history(endingOn: 11, times: [(8, 20), (8, 25), (8, 15), (8, 28), (8, 22)])
        #expect(ScheduleEngine.learnedTime(history: close, anchor: a, now: at(12, 12), calendar: calendar) == nil)

        let far = history(endingOn: 11, times: [(8, 32), (8, 41), (8, 35), (8, 29), (8, 38)])
        var off = ReminderSettings()
        off.learn = false
        #expect(ScheduleEngine.learnedTime(history: far, anchor: a, settings: off, now: at(12, 12), calendar: calendar) == nil)

        // Asked on the 1st: nothing on the 3rd, even with enough days and an unsure anchor.
        let first = history(endingOn: 3, times: [(8, 40), (8, 41), (8, 42)])
        let unsure = anchor(8, confidence: .unsure)
        #expect(ScheduleEngine.learnedTime(history: first, anchor: unsure, now: at(3, 12), calendar: calendar) == nil)
        #expect(ScheduleEngine.learnedTime(history: first, anchor: unsure, now: at(4, 12), calendar: calendar) != nil)
    }

    @Test("Learning: taking it before the reminder suggests the earlier time")
    func learningSuggestsEarlier() throws {
        let taken = history(endingOn: 11, times: [(7, 45), (7, 40), (7, 50), (7, 44), (7, 46)])
        let suggestion = try #require(
            ScheduleEngine.learnedTime(history: taken, anchor: anchor(8), now: at(12, 12), calendar: calendar)
        )
        #expect(suggestion.usuallyTakenAt == ClockTime(7, 45))
        #expect(suggestion.suggestedUsualTime == ClockTime(7, 35))
    }

    @Test("Learning: weekdays and weekends are looked at separately")
    func learningSplitsWeekends() throws {
        // Dec 1–11 has nine weekdays; only they count toward the weekday time.
        var taken: [DoseState.DayRecord] = []
        for day in 1...11 {
            let weekend = calendar.isDateInWeekend(at(day, 12))
            taken.append(DoseState.DayRecord(
                date: calendar.startOfDay(for: at(day, 12)),
                takenAt: weekend ? at(day, 9, 12) : at(day, 8, 36)
            ))
        }
        let a = anchor(8, weekend: ClockTime(9))
        let suggestion = try #require(
            ScheduleEngine.learnedTime(history: taken, anchor: a, now: at(12, 12), calendar: calendar)
        )
        #expect(suggestion.days == .weekdays)
        #expect(suggestion.usuallyTakenAt == ClockTime(8, 35))
    }

    // MARK: 11–12

    @Test("11. Time zone change mid-window: this window stays, the next uses the new zone")
    func timeZoneChange() {
        let a = anchor(8)
        let current = schedule(a)
        #expect(current.contains(at(8, 9)))

        // The phone lands in Los Angeles at 9:00 New York time. The window in
        // hand is a set of exact moments, so nothing about it moves.
        let west = Self.calendar("America/Los_Angeles")
        let unchanged = current
        #expect(unchanged == current)
        #expect(current.closes == at(8, 10))

        let next = ScheduleEngine.window(after: current, anchor: a, calendar: west)
        #expect(next.opens == at(8, 7, 30, in: west))
        #expect(next.expected == at(8, 8, 10, in: west))
        #expect(ScheduleEngine.displayText(next.expected, calendar: west) == "8:10")
    }

    @Test("12. A reorder that changes the dose's neighbour needs the time question")
    func reorderNeedsTheTimeQuestion() throws {
        var plan = Plan.seed()
        let anchor = try #require(plan.scheduleAnchor)
        #expect(!ScheduleEngine.needsTimeQuestion(routine: plan.routine, anchor: anchor))

        // Moving "Wake up" to the end leaves coffee next to the dose.
        let wake = plan.routine.removeFirst()
        plan.routine.append(wake)
        #expect(!ScheduleEngine.needsTimeQuestion(routine: plan.routine, anchor: anchor))

        // Moving the dose after breakfast changes the anchor.
        let dose = plan.routine.remove(at: plan.dosePosition!)
        let breakfast = try #require(plan.routine.firstIndex { $0.name == "Breakfast" })
        plan.routine.insert(dose, at: breakfast + 1)
        #expect(ScheduleEngine.needsTimeQuestion(routine: plan.routine, anchor: anchor))
        #expect(ScheduleEngine.timeAnchor(plan.routine)?.activityId == plan.routine[breakfast].id)

        // Moving the dose to the front flips the relation.
        let again = plan.routine.remove(at: plan.dosePosition!)
        plan.routine.insert(again, at: 0)
        let first = try #require(ScheduleEngine.timeAnchor(plan.routine))
        #expect(first.relation == .after)
        #expect(first.activityId == plan.routine[1].id)
        #expect(ScheduleEngine.needsTimeQuestion(routine: plan.routine, anchor: anchor))
        #expect(ScheduleEngine.needsTimeQuestion(routine: plan.routine, anchor: nil))
    }

    // MARK: More rules

    @Test("Window length: short closes at D + 50, long at D + 2 h 50")
    func windowLengths() {
        var settings = ReminderSettings()
        settings.length = .short
        let short = schedule(anchor(8), settings: settings)
        #expect(short.closes == at(8, 9))
        #expect(short.opens == at(8, 7, 30))
        settings.length = .long
        #expect(schedule(anchor(8), settings: settings).closes == at(8, 11))
    }

    @Test("Each ladder step can be turned off, except the window closing")
    func ladderToggles() {
        var settings = ReminderSettings()
        settings.capLight = false
        settings.notification = false
        settings.capSound = false
        settings.lastCall = false
        let s = schedule(anchor(8), settings: settings)
        #expect(s.ladder.map(\.kind) == [.close])
        // With no notification step, the sentence falls back to the expected time.
        #expect(ScheduleEngine.reminderSentence(for: s, calendar: calendar).contains("around 8:10"))
    }

    @Test("Next window: before, during and after today's")
    func nextWindow() {
        let a = anchor(8)
        #expect(ScheduleEngine.nextWindow(now: at(8, 6), anchor: a, calendar: calendar).opens == at(8, 7, 30))
        #expect(ScheduleEngine.nextWindow(now: at(8, 9), anchor: a, calendar: calendar).opens == at(8, 7, 30))
        #expect(ScheduleEngine.nextWindow(now: at(8, 10), anchor: a, calendar: calendar).opens == at(9, 7, 30))

        // Just after midnight, last night's window is still the one that's open.
        let night = anchor(22, 30)
        #expect(ScheduleEngine.nextWindow(now: at(9, 0, 10), anchor: night, calendar: calendar).opens == at(8, 22))
        #expect(ScheduleEngine.nextWindow(now: at(9, 0, 30), anchor: night, calendar: calendar).opens == at(9, 22))
    }

    @Test("Displayed times round to the nearest 5 minutes")
    func displayRounding() {
        #expect(ScheduleEngine.displayText(at(8, 8, 12), calendar: calendar) == "8:10")
        #expect(ScheduleEngine.displayText(at(8, 8, 13), calendar: calendar) == "8:15")
        #expect(ScheduleEngine.displayText(at(8, 0, 30), calendar: calendar) == "12:30")
        #expect(ClockTime(23, 58).roundedToFive == ClockTime(0))
        #expect(ClockTime(8).adding(minutes: -15) == ClockTime(7, 45))
        #expect(ClockTime(20).textWithPeriod == "8:00 PM")
    }

    @Test("A routine with no dose, or nothing but the dose, has no time anchor")
    func noTimeAnchor() {
        #expect(ScheduleEngine.timeAnchor([]) == nil)
        #expect(ScheduleEngine.timeAnchor([.dose()]) == nil)
        #expect(ScheduleEngine.timeAnchor([.activity("Coffee", in: "kitchen")]) == nil)
    }
}
