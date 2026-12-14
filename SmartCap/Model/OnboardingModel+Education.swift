import Foundation

/// Teaching and motivation through the treatment phases (Part 11).
extension OnboardingModel {
    /// "Week 3 · Adjusting", or "Day 1" on the day they start.
    func phaseChipText(now: Date = Date()) -> String? {
        guard setup.treatmentStartDate != nil else { return nil }
        if treatmentDay(now: now) == 1, !doseRecentlyChanged { return "Day 1" }
        return "Week \(treatmentWeek(now: now)) · \(treatmentPhase(now: now).rawValue.capitalized)"
    }

    /// True the first time Home opens in a new phase.
    func phaseJustChanged(now: Date = Date()) -> Bool {
        let phase = treatmentPhase(now: now).rawValue
        guard setup.lastSeenPhase != phase else { return false }
        let changed = setup.lastSeenPhase != nil
        setup.lastSeenPhase = phase
        saveProgress()
        return changed
    }

    /// Home's "This week" card, unless this week's was dismissed. Monthly in Steady.
    func weekCard(now: Date = Date()) -> WeekCard? {
        guard setup.treatmentStartDate != nil else { return nil }
        if doseRecentlyChanged, treatmentPhase(now: now) == .starting, setup.dismissedWeekCard != -1 {
            return EducationCopy.doseChangedCard
        }
        let week = treatmentWeek(now: now)
        guard forcedWeek != nil || setup.dismissedWeekCard != week else { return nil }
        if forcedWeek == nil, week > 7, week % 4 != 0 { return nil }
        return EducationCopy.card(week: week, watchesAlcohol: setup.medication.watchFor.contains(.alcohol))
    }

    func dismissWeekCard(now: Date = Date()) {
        let card = weekCard(now: now)
        setup.dismissedWeekCard = card?.id == EducationCopy.doseChangedCard.id ? -1 : treatmentWeek(now: now)
        forcedWeek = nil
        log.record("week_card_dismissed", ["card": card?.id ?? ""])
        saveProgress()
    }

    /// The youth safety line shows on Starting-phase cards.
    func showsYouthSafetyLine(now: Date = Date()) -> Bool {
        (setup.ageRange == "Under 25" || debug.treatsAsUnder25) && treatmentPhase(now: now) == .starting
    }

    // MARK: Milestones

    /// Called when a dose is taken: at most one milestone, shown once.
    func checkMilestones(now: Date = Date()) {
        var shown = Set(setup.shownMilestones ?? [])
        let days = (treatmentDay(now: now) ?? 1) - 1
        var due: Milestone?
        if !shown.contains(Milestone.firstDose.rawValue) {
            due = .firstDose
        } else {
            // The latest one that has come due and hasn't been shown.
            due = [Milestone.weekSix, .weekThree, .firstWeek].first { milestone in
                !shown.contains(milestone.rawValue) && days >= (milestone.days ?? .max)
            }
        }
        guard let due else { return }
        // Earlier ones that were passed over don't come back later.
        for milestone in Milestone.allCases where (milestone.days ?? .max) <= (due.days ?? -1) {
            shown.insert(milestone.rawValue)
        }
        shown.insert(due.rawValue)
        setup.shownMilestones = shown.sorted()
        showMilestone(due)
        saveProgress()
    }

    func showMilestone(_ milestone: Milestone) {
        milestoneToday = milestone
        Haptics.play(.success)
        log.record("milestone_shown", ["milestone": milestone.rawValue])
    }

    /// "New bottle": the first refill is a milestone too.
    func noteRefill() {
        var shown = Set(setup.shownMilestones ?? [])
        guard !shown.contains(Milestone.firstBottle.rawValue) else { return }
        shown.insert(Milestone.firstBottle.rawValue)
        setup.shownMilestones = shown.sorted()
        showMilestone(.firstBottle)
        saveProgress()
    }

    /// Milestones that have happened, with their dates, for the history list.
    func milestoneRows() -> [(milestone: Milestone, date: Date)] {
        guard let start = setup.treatmentStartDate else { return [] }
        let shown = Set(setup.shownMilestones ?? [])
        return Milestone.allCases.compactMap { milestone in
            guard shown.contains(milestone.rawValue), let days = milestone.days,
                  let date = Calendar.current.date(byAdding: .day, value: days, to: start) else { return nil }
            return (milestone, date)
        }
    }

    // MARK: The prescriber summary

    struct SummaryData: Equatable {
        struct Week: Equatable, Identifiable {
            var index: Int
            var days: [WeekDay]
            var sleep: Double?
            var energy: Double?
            var third: Double?
            var id: Int { index }
        }

        var medication: String
        var start: Date
        var end: Date
        var doseChange: Date?
        var taken = 0
        var late = 0
        var missed = 0
        var expected = 0
        var weeks: [Week] = []
        /// "Nausea · 9 days, mostly weeks 1–2"
        var sideEffects: [String] = []
        var notes: [(date: Date, text: String)] = []

        static func == (a: SummaryData, b: SummaryData) -> Bool {
            a.medication == b.medication && a.start == b.start && a.taken == b.taken && a.weeks == b.weeks
        }
    }

    /// The first six weeks, from the dose records and the check-ins.
    func summaryData(now: Date = Date()) -> SummaryData {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: setup.treatmentStartDate ?? ladderNow(now))
        let today = calendar.startOfDay(for: ladderNow(now))
        let last = min(calendar.date(byAdding: .day, value: 41, to: start) ?? today, today)
        var data = SummaryData(
            medication: setup.medication.nameWithStrength ?? dose.state.medicationName,
            start: start, end: last, doseChange: doseRecentlyChanged ? setup.lastDoseChangeDate : nil
        )
        var effectDays: [String: [Int]] = [:]
        for weekIndex in 0..<6 {
            var days: [WeekDay] = []
            for offset in 0..<7 {
                guard let day = calendar.date(byAdding: .day, value: weekIndex * 7 + offset, to: start) else { continue }
                let item = WeekDay(
                    date: day, entry: moodEntry(on: day), record: dose.state.record(on: day),
                    isToday: calendar.isDate(day, inSameDayAs: today), isFuture: day > today
                )
                days.append(item)
                guard !item.isFuture else { continue }
                data.expected += 1
                if item.record?.takenAt != nil {
                    data.taken += 1
                    if item.record?.late == true { data.late += 1 }
                } else if item.record?.missed == true {
                    data.missed += 1
                }
                for name in item.entry?.sideEffects.keys.sorted() ?? [] {
                    effectDays[name, default: []].append(weekIndex + 1)
                }
                if let note = item.entry?.note { data.notes.append((day, note)) }
            }
            func average(_ values: [Int]) -> Double? {
                values.isEmpty ? nil : Double(values.reduce(0, +)) / Double(values.count)
            }
            let entries = days.compactMap(\.entry)
            data.weeks.append(SummaryData.Week(
                index: weekIndex + 1, days: days,
                sleep: average(entries.compactMap(\.sleep)), energy: average(entries.compactMap(\.energy)),
                third: average(entries.compactMap(\.thirdValue))
            ))
        }
        data.sideEffects = effectDays.sorted { $0.value.count > $1.value.count }.map { name, weeks in
            let count = weeks.count
            let from = weeks.min() ?? 1
            let to = weeks.max() ?? 1
            let span = from == to ? "week \(from)" : "weeks \(from)–\(to)"
            return "\(name) · \(count) \(count == 1 ? "day" : "days"), \(span)"
        }
        return data
    }

    /// Debug: six weeks of doses and check-ins, so the summary has something to show.
    func debugSeedSummary(now: Date = Date()) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        setup.treatmentStartDate = calendar.date(byAdding: .day, value: -42, to: today)
        setup.lastDoseChangeDate = nil
        forcedWeek = nil
        var records: [DoseState.DayRecord] = []
        var entries: [MoodEntry] = []
        for back in 1...42 {
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            var record = DoseState.DayRecord(date: day)
            if back % 14 == 5 {
                record.missed = true
                record.status = .missed
            } else {
                record.takenAt = calendar.date(bySettingHour: back % 13 == 0 ? 10 : 8, minute: 5 + back % 40, second: 0, of: day)
                record.late = back % 13 == 0
                record.status = record.late ? .late : .onTime
            }
            if back % 4 != 0 {
                let week = (42 - back) / 7
                let mood = min(5, max(1, 2 + week / 2 + (back % 3 == 0 ? 1 : 0) - (back % 5 == 0 ? 1 : 0)))
                let phase = TreatmentPhase(week: week)
                entries.append(MoodEntry(
                    date: day, mood: mood, sleep: 2 + back % 3, energy: 2 + (back + 1) % 3,
                    thirdKind: phase.thirdSlider, thirdValue: 2 + back % 3,
                    contributors: ["Sleep"],
                    sideEffects: week < 2 && back % 2 == 0 ? ["Nausea": .mild] : (back == 30 ? ["Headache": .moderate] : [:]),
                    note: back % 9 == 0 ? "Felt a little steadier today." : nil, phase: phase
                ))
                record.mood = mood
            }
            records.append(record)
        }
        dose.replaceHistory(records)
        moodEntries = entries.sorted { $0.date < $1.date }
        saveMoodFile()
        saveProgress()
    }
}
