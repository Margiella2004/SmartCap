import Foundation

/// Made-up history for the Afterlight presentation, so Home and the Journal
/// look lived in. Only used while the game drives the app (`-gameLink`).
///
/// It runs up to the day before the game's day, and tells the game's story:
/// a rough first month, the new job, a good holiday, then burning out. No dose
/// is missed from day 1 until day 3, so the pill counts add up.
enum PresentationHistory {
    /// One day. No mood: only the dose was recorded. No time: the dose was missed.
    private struct Day {
        var mood: Int?
        var sleep = 3
        var energy = 3
        var third = 3
        var taken: String?
        var about: [String] = []
        var felt: [String: MoodEntry.Severity] = [:]
        var note: String?
    }

    /// The Monday it starts, and 8 weeks from there.
    private static let start = (month: 11, day: 23)
    private static let days: [Day] = [
        // Nov 23
        Day(mood: 2, sleep: 2, energy: 2, third: 2, taken: "8:14", about: ["Health"], felt: ["Nausea": .moderate], note: "First pill. Felt queasy by lunch."),
        Day(mood: 3, sleep: 2, energy: 2, third: 2, taken: "8:09", about: ["Sleep"], felt: ["Nausea": .moderate, "Headache": .mild]),
        Day(mood: 2, sleep: 1, energy: 2, third: 2, taken: "8:31", about: ["Sleep"], felt: ["Nausea": .moderate, "Trouble sleeping": .moderate], note: "Up until three. Dragging today."),
        Day(mood: 2, sleep: 3, energy: 2, third: 3, about: ["Family"], felt: ["Nausea": .mild], note: "Away for Thanksgiving. Left the bottle at home."),
        Day(mood: 3, sleep: 3, energy: 3, third: 3, taken: "9:02", about: ["Family"], felt: ["Nausea": .mild, "Tired": .mild]),
        Day(mood: 3, sleep: 2, energy: 3, third: 3, taken: "10:41", about: ["Weather"], felt: ["Trouble sleeping": .mild]),
        Day(mood: 2, sleep: 2, energy: 2, third: 2, taken: "8:22", about: ["Money"], felt: ["Nausea": .mild, "Trouble sleeping": .mild]),
        // Nov 30
        Day(mood: 3, sleep: 3, energy: 2, third: 3, taken: "8:11", about: ["Work"], felt: ["Nausea": .mild], note: "Sent out four applications."),
        Day(mood: 2, sleep: 2, energy: 2, third: 2, taken: "8:17", about: ["Money", "Sleep"], felt: ["Trouble sleeping": .mild]),
        Day(mood: 3, sleep: 3, energy: 3, third: 3, taken: "8:06", about: ["Exercise"], felt: ["Nausea": .mild], note: "Walked by the water. It helped a bit."),
        Day(mood: 3, sleep: 3, energy: 3, third: 3, taken: "8:25", about: ["Friends"], felt: ["Tired": .mild]),
        Day(taken: "8:12"),
        Day(mood: 3, sleep: 4, energy: 3, third: 3, taken: "9:20", about: ["Friends"], felt: ["Nausea": .mild]),
        Day(mood: 2, sleep: 2, energy: 2, third: 3, taken: "10:38", about: ["Sleep"], felt: ["Headache": .mild, "Tired": .mild]),
        // Dec 7
        Day(mood: 3, sleep: 3, energy: 3, third: 3, taken: "8:08", about: ["Work"], felt: ["Nausea": .mild], note: "Interview on Wednesday. Trying not to overthink it."),
        Day(mood: 2, sleep: 2, energy: 3, third: 2, taken: "8:13", about: ["Work"], felt: ["Nausea": .mild]),
        Day(mood: 4, sleep: 3, energy: 4, third: 4, taken: "7:52", about: ["Work"], note: "Interview went better than I thought."),
        Day(mood: 3, sleep: 3, energy: 3, third: 3, about: ["Health"], felt: ["Nausea": .mild], note: "Out the door without it."),
        Day(mood: 2, sleep: 2, energy: 3, third: 2, taken: "8:19", about: ["Work", "Sleep"], felt: ["Trouble sleeping": .mild]),
        Day(mood: 4, sleep: 4, energy: 4, third: 4, taken: "9:11", about: ["Friends", "Work"], felt: ["Nausea": .mild], note: "Got the job. Told everyone."),
        Day(mood: 3, sleep: 4, energy: 3, third: 4, taken: "9:24", about: ["Exercise"]),
        // Dec 14
        Day(mood: 4, sleep: 4, energy: 3, third: 4, taken: "8:10", about: ["Exercise"], felt: ["Nausea": .mild], note: "Long walk before dinner. Slept properly for once."),
        Day(mood: 2, sleep: 1, energy: 2, third: 2, taken: "8:16", about: ["Sleep"], felt: ["Nausea": .mild, "Trouble sleeping": .moderate]),
        Day(mood: 5, sleep: 4, energy: 4, third: 5, taken: "8:07", about: ["Friends"], note: "Laughed a lot at dinner. Haven't done that in a while."),
        Day(mood: 3, sleep: 3, energy: 3, third: 4, taken: "8:12", about: ["Work"], felt: ["Nausea": .mild], note: "New job tomorrow. Nervous, but the good kind."),
        Day(mood: 4, sleep: 3, energy: 4, third: 4, taken: "8:58", about: ["Work"], note: "First day. Out the door in a minute."),
        Day(mood: 4, sleep: 4, energy: 3, third: 4, taken: "9:30", about: ["Friends"]),
        Day(mood: 4, sleep: 4, energy: 4, third: 4, taken: "9:15", about: ["Exercise"]),
        // Dec 21
        Day(mood: 4, sleep: 3, energy: 4, third: 4, taken: "8:05", about: ["Work"]),
        Day(mood: 3, sleep: 3, energy: 3, third: 3, taken: "8:09", about: ["Work"], felt: ["Tired": .mild]),
        Day(mood: 4, sleep: 4, energy: 4, third: 4, taken: "8:11", about: ["Work"], note: "Finding my feet at work."),
        Day(mood: 5, sleep: 4, energy: 4, third: 5, taken: "9:05", about: ["Family"]),
        Day(mood: 5, sleep: 4, energy: 5, third: 5, taken: "9:40", about: ["Family"], note: "Good day. Phone off most of it."),
        Day(mood: 4, sleep: 4, energy: 4, third: 4, taken: "9:33", about: ["Family"]),
        Day(mood: 4, sleep: 3, energy: 4, third: 4, taken: "10:35", about: ["Friends"], felt: ["Tired": .mild]),
        // Dec 28
        Day(mood: 4, sleep: 4, energy: 4, third: 4, taken: "8:10", about: ["Friends"], note: "Seeing everyone tonight."),
        Day(mood: 3, sleep: 2, energy: 2, third: 3, taken: "9:14", about: ["Sleep"], felt: ["Tired": .mild]),
        Day(mood: 4, sleep: 3, energy: 3, third: 4, taken: "8:18", about: ["Work"]),
        Day(taken: "9:21"),
        Day(mood: 4, sleep: 3, energy: 3, third: 4, taken: "9:48", about: ["Friends"]),
        Day(mood: 3, sleep: 3, energy: 3, third: 3, taken: "9:12", about: ["Weather"]),
        Day(mood: 4, sleep: 4, energy: 3, third: 4, taken: "9:08", about: ["Exercise"]),
        // Jan 4
        Day(mood: 3, sleep: 3, energy: 3, third: 3, taken: "8:07", about: ["Work"]),
        Day(mood: 3, sleep: 2, energy: 2, third: 3, taken: "8:13", about: ["Work"], felt: ["Trouble sleeping": .mild], note: "Stayed late again."),
        Day(mood: 2, sleep: 2, energy: 2, third: 2, taken: "8:29", about: ["Work", "Sleep"], felt: ["Trouble sleeping": .mild, "Tired": .mild]),
        Day(mood: 3, sleep: 3, energy: 2, third: 3, taken: "8:15", about: ["Work"], felt: ["Tired": .mild]),
        Day(mood: 2, sleep: 2, energy: 2, third: 2, taken: "8:34", about: ["Work"], felt: ["Trouble sleeping": .moderate], note: "Behind on everything."),
        Day(mood: 3, sleep: 3, energy: 2, third: 3, taken: "10:20", about: ["Weather"], felt: ["Tired": .moderate]),
        Day(mood: 2, sleep: 2, energy: 2, third: 2, taken: "9:44", about: ["Work"], felt: ["Trouble sleeping": .mild], note: "Dreading Monday."),
        // Jan 11
        Day(mood: 2, sleep: 2, energy: 1, third: 2, taken: "8:27", about: ["Work"], felt: ["Tired": .moderate]),
        Day(mood: 3, sleep: 2, energy: 2, third: 3, taken: "8:31", about: ["Work"], felt: ["Tired": .mild]),
        Day(mood: 2, sleep: 1, energy: 1, third: 2, taken: "8:58", about: ["Work", "Sleep"], felt: ["Trouble sleeping": .moderate, "Tired": .moderate], note: "I need a day off."),
        Day(),
        Day(),
    ]

    struct Made {
        var start: Date
        var moods: [MoodEntry]
        var doses: [DoseState.DayRecord]
    }

    /// Everything before `day`. A day the story doesn't reach gets its first
    /// weeks instead, ending the day before.
    static func before(_ day: Date, calendar: Calendar = .moodWeeks) -> Made {
        let today = calendar.startOfDay(for: day)
        func days(from: Date) -> Int { calendar.dateComponents([.day], from: from, to: today).day ?? 0 }

        let parts = DateComponents(month: start.month, day: start.day)
        var first = calendar.nextDate(after: today, matching: parts, matchingPolicy: .nextTime, direction: .backward) ?? today
        if !(14...Self.days.count).contains(days(from: first)) {
            let monday = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
            first = calendar.date(byAdding: .day, value: -21, to: monday) ?? monday
        }

        var moods: [MoodEntry] = []
        var doses: [DoseState.DayRecord] = []
        for (index, made) in Self.days.prefix(max(days(from: first), 0)).enumerated() {
            guard let date = calendar.date(byAdding: .day, value: index, to: first) else { continue }
            var dose = DoseState.DayRecord(date: date)
            let clock = made.taken?.split(separator: ":").compactMap { Int($0) } ?? []
            if clock.count == 2 {
                dose.takenAt = calendar.date(bySettingHour: clock[0], minute: clock[1], second: 0, of: date)
                dose.late = clock[0] >= 10
                dose.status = dose.late ? .late : .onTime
                dose.source = .cap
            } else {
                dose.missed = true
                dose.status = .missed
            }
            dose.mood = made.mood
            doses.append(dose)

            guard let mood = made.mood else { continue }
            let phase = TreatmentPhase(week: index / 7)
            var entry = MoodEntry(
                date: date, mood: mood, sleep: made.sleep, energy: made.energy,
                thirdKind: phase.thirdSlider, thirdValue: made.third, contributors: made.about,
                sideEffects: made.felt, note: made.note, phase: phase
            )
            // Put away once it has been quiet for two check-ins, so "Still
            // noticing it?" never comes up over the live mood log.
            let next = calendar.date(byAdding: .day, value: 1, to: date) ?? date
            let quiet = SymptomTracker.tracked(in: moods + [entry], before: next, calendar: calendar)
                .filter { $0.noneStreak >= SymptomTracker.noneStreakToAsk - 1 }.map(\.name)
            if !quiet.isEmpty { entry.symptomsClosed = quiet.sorted() }
            moods.append(entry)
        }
        return Made(start: first, moods: moods, doses: doses)
    }
}

extension OnboardingModel {
    /// Puts the app on the game's day, with everything before it filled in and
    /// today still to come.
    func openGameDay(_ scene: GameLink.Scene) {
        guard let day = scene.day(after: Date()) else { return }
        ladderEpoch = (Date(), day)
        let made = PresentationHistory.before(day)
        setup.treatmentStartDate = made.start
        setup.lastDoseChangeDate = nil
        setup.setupCompletedAt = made.start
        // The "three weeks in" notes stay out of the way.
        setup.shownMilestones = Milestone.allCases.map(\.rawValue)
        if refillPlan.method == nil, refillPlan.order == nil {
            refillPlan = RefillPlan(method: .myself, pharmacy: FakePharmacies.all[0], refillsLeft: 3, lastBottleCount: 30)
            refillPlan.bannerDismissed = true
        }
        moodEntries = made.moods
        dose.resetToday(at: day)
        dose.replaceHistory(made.doses)
        dose.setPillsLeft(scene.pills)
        saveMoodFile()
        saveProgress()
    }
}
