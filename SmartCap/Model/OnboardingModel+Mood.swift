import Foundation

/// Which day a check-in is for, and how it was opened.
struct CheckInRequest: Identifiable, Equatable, Sendable {
    var date: Date
    var source: String
    var id: String { "\(date.timeIntervalSince1970)-\(source)" }
}

/// The answers while the form is open.
struct MoodDraft: Equatable, Sendable {
    var mood: Int?
    var sleep: Int?
    var energy: Int?
    var third: Int?
    var contributors: Set<String> = []
    var sideEffects: [String: MoodEntry.Severity] = [:]
    var noneToday = false
    var note = ""
}

enum MoodWords {
    static let mood = ["Very low", "Low", "Okay", "Good", "Great"]
    static let sleep = ["Poorly", "Restless", "Okay", "Well", "Great"]
    static let energy = ["Drained", "Low", "Okay", "Good", "Full"]

    static func third(_ kind: MoodEntry.ThirdKind) -> (title: String, words: [String]) {
        switch kind {
        case .anxiety: ("Anxiety", ["Very tense", "Tense", "Some", "A little", "Calm"])
        case .enjoyment: ("Enjoyment", ["Nothing", "Little", "Some", "Quite a bit", "A lot"])
        case .feelingFlat: ("Feeling flat", ["Very muted", "Muted", "A bit", "Mostly there", "Fully there"])
        }
    }

    static func ends(_ kind: MoodEntry.ThirdKind) -> (low: String, high: String) {
        switch kind {
        case .anxiety: ("Very tense", "Calm")
        case .enjoyment: ("Nothing felt good", "A lot felt good")
        case .feelingFlat: ("Very muted", "Fully there")
        }
    }

    static let contributors: [(name: String, symbol: String)] = [
        ("Work", "briefcase"), ("Sleep", "bed.double"), ("Health", "heart.text.square"),
        ("Exercise", "figure.walk"), ("Family", "house"), ("Friends", "person.2"),
        ("Relationship", "heart"), ("School", "book"), ("Weather", "cloud.sun"), ("Money", "creditcard"),
    ]

    static let sideEffects = [
        "Nausea", "Headache", "Trouble sleeping", MoodEntry.restless, "Appetite changes",
        "Tired", "Dizzy", "Sexual side effects", "Other",
    ]

    static func word(_ words: [String], _ value: Int?) -> String? {
        guard let value, words.indices.contains(value - 1) else { return nil }
        return words[value - 1]
    }

    /// "Good · slept well · energy okay"
    static func summary(_ entry: MoodEntry) -> String {
        var parts = [word(mood, entry.mood) ?? ""]
        if let sleep = word(sleep, entry.sleep) { parts.append("slept \(sleep.lowercased())") }
        if let energy = word(energy, entry.energy) { parts.append("energy \(energy.lowercased())") }
        return parts.joined(separator: " · ")
    }
}

/// The mood journal's rules (Part 10). The screens hold none of their own.
extension OnboardingModel {
    // MARK: Phase

    /// Weeks since the start, or since the last dose change.
    func treatmentWeek(now: Date = Date()) -> Int {
        if let forcedWeek { return forcedWeek }
        guard let start = setup.treatmentStartDate else { return 0 }
        return TreatmentPhase.week(start: start, lastDoseChange: setup.lastDoseChangeDate, now: ladderNow(now))
    }

    func treatmentPhase(now: Date = Date()) -> TreatmentPhase {
        TreatmentPhase(week: treatmentWeek(now: now))
    }

    /// True while the phase was restarted by a dose change.
    var doseRecentlyChanged: Bool {
        guard let change = setup.lastDoseChangeDate, let start = setup.treatmentStartDate else { return false }
        return change > start
    }

    // MARK: Entries

    func moodEntry(on day: Date) -> MoodEntry? {
        moodEntries.first { Calendar.current.isDate($0.date, inSameDayAs: day) }
    }

    /// The form's starting answers: the saved entry; or, for a new check-in,
    /// each tracked symptom at its last answer.
    func moodDraft(for day: Date) -> MoodDraft {
        guard let entry = moodEntry(on: day) else {
            var draft = MoodDraft()
            for symptom in trackedSymptoms(before: day) {
                draft.sideEffects[symptom.name] = symptom.last
            }
            return draft
        }
        return MoodDraft(
            mood: entry.mood, sleep: entry.sleep, energy: entry.energy, third: entry.thirdValue,
            contributors: Set(entry.contributors), sideEffects: entry.sideEffects,
            noneToday: false, note: entry.note ?? ""
        )
    }

    // MARK: Symptoms

    /// The symptoms followed going into `day` (SymptomTracker).
    func trackedSymptoms(before day: Date) -> [SymptomTracker.Tracked] {
        SymptomTracker.tracked(in: moodEntries, before: day)
    }

    /// The symptoms to ask "Still noticing it?" about after `day`'s check-in.
    func symptomsDue(on day: Date) -> [SymptomTracker.Tracked] {
        SymptomTracker.due(in: moodEntries, on: day)
    }

    /// The answers to "Still noticing it?": gone ones stop being tracked, kept
    /// ones start their None count again.
    func answerStillNoticing(gone: [String], kept: [String], on day: Date) {
        guard let index = moodEntries.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: day) }) else { return }
        var entry = moodEntries[index]
        if !gone.isEmpty { entry.symptomsClosed = Array(Set(entry.symptomsClosed ?? []).union(gone)).sorted() }
        if !kept.isEmpty { entry.symptomsKept = Array(Set(entry.symptomsKept ?? []).union(kept)).sorted() }
        moodEntries[index] = entry
        saveMoodFile()
        log.record("symptoms_still_noticing", ["gone": String(gone.count), "kept": String(kept.count)])
    }

    /// "Undo" after stopping: the symptoms are tracked again.
    func undoClosedSymptoms(on day: Date) {
        guard let index = moodEntries.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: day) }) else { return }
        moodEntries[index].symptomsClosed = nil
        saveMoodFile()
        log.record("symptoms_closed_undo")
    }

    /// Saves a check-in, replacing the day's entry, and decides its support tier.
    @discardableResult
    func saveMood(_ draft: MoodDraft, for day: Date, now: Date = Date()) -> MoodEntry? {
        guard let mood = draft.mood else { return nil }
        let calendar = Calendar.current
        let date = calendar.startOfDay(for: day)
        let existing = moodEntry(on: day)
        let phase = existing?.phase ?? treatmentPhase(now: day)
        let note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        var entry = MoodEntry(
            date: date, mood: mood, sleep: draft.sleep, energy: draft.energy,
            thirdKind: existing?.thirdKind ?? phase.thirdSlider, thirdValue: draft.third,
            contributors: draft.contributors.sorted(), sideEffects: draft.noneToday ? [:] : draft.sideEffects,
            note: note.isEmpty ? nil : note, phase: phase,
            addedLater: existing?.addedLater ?? !calendar.isDate(day, inSameDayAs: ladderNow(now))
        )
        entry.symptomsClosed = existing?.symptomsClosed
        entry.symptomsKept = existing?.symptomsKept
        entry.tier = forcedTier ?? supportTier(
            today: entry, recent: moodEntries, phase: phase
        )
        moodEntries.removeAll { calendar.isDate($0.date, inSameDayAs: day) }
        moodEntries.append(entry)
        moodEntries.sort { $0.date < $1.date }
        saveMoodFile()
        // The week strip and Home read the face from the day's record.
        dose.setMood(mood, on: day)
        log.record("checkin_saved", [
            "tier": String(entry.tier.rawValue), "phase": phase.rawValue,
            "edited": String(existing != nil), "added_later": String(entry.addedLater),
        ])
        return entry
    }

    func loadMood() {
        guard let moodFileURL, let data = try? Data(contentsOf: moodFileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        moodEntries = (try? decoder.decode([MoodEntry].self, from: data)) ?? []
    }

    func saveMoodFile() {
        guard let moodFileURL else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(moodEntries) else { return }
        try? data.write(to: moodFileURL, options: [.atomic, .completeFileProtection])
    }

    // MARK: Opening the check-in

    func openCheckIn(for day: Date? = nil, source: String) {
        let day = day ?? ladderNow()
        checkInRequest = CheckInRequest(date: day, source: source)
        log.record("checkin_opened", ["source": source])
    }

    /// True when the check-in should slide up by itself after a dose.
    var autoCheckIn: Bool { setup.checkInRemindersOff != true }

    /// Check-ins can be added for the last 7 days only.
    func canAddCheckIn(for day: Date, now: Date = Date()) -> Bool {
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: day), to: calendar.startOfDay(for: ladderNow(now))
        ).day ?? 0
        return (0...7).contains(days)
    }

    /// "Feeling nothing yet?" is offered in the early phases when the last
    /// five check-ins are flat or low, with no upward trend.
    func offersFeelingNothing(now: Date = Date()) -> Bool {
        guard treatmentPhase(now: now) != .steady else { return false }
        let last = moodEntries.suffix(5).map(\.mood)
        guard last.count == 5, last.allSatisfy({ $0 <= 3 }) else { return false }
        return (last.last ?? 0) <= (last.first ?? 0)
    }

    // MARK: Support contacts

    func setPrescriber(name: String, contact: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedContact = contact.trimmingCharacters(in: .whitespacesAndNewlines)
        setup.prescriber = trimmedName.isEmpty && trimmedContact.isEmpty
            ? nil : PrescriberContact(name: trimmedName.isEmpty ? "My prescriber" : trimmedName, contact: trimmedContact)
        log.record("prescriber_set", ["set": String(setup.prescriber != nil)])
        saveProgress()
    }

    // MARK: A week, for the Journal

    struct WeekDay: Identifiable, Equatable {
        var date: Date
        var entry: MoodEntry?
        var record: DoseState.DayRecord?
        var isToday: Bool
        var isFuture: Bool
        var id: Date { date }
    }

    /// Monday to Sunday, `offset` weeks back from this one.
    func week(offset: Int, now: Date = Date()) -> [WeekDay] {
        let calendar = Calendar.moodWeeks
        let today = calendar.startOfDay(for: ladderNow(now))
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start,
              let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: thisWeek) else { return [] }
        return (0..<7).compactMap { index in
            guard let day = calendar.date(byAdding: .day, value: index, to: start) else { return nil }
            return WeekDay(
                date: day, entry: moodEntry(on: day), record: dose.state.record(on: day),
                isToday: calendar.isDate(day, inSameDayAs: today), isFuture: day > today
            )
        }
    }

    // MARK: Debug

    enum MoodSeed: String, CaseIterable, Identifiable {
        case twoWeeks, mixedWeek, emptyWeek, flatFive, symptomStreak
        var id: String { rawValue }
        var label: String {
            switch self {
            case .twoWeeks: "Seed 2 weeks of entries"
            case .mixedWeek: "Seed a mixed week"
            case .emptyWeek: "Seed an empty week"
            case .flatFive: "Flat mood for 5 days"
            case .symptomStreak: "Symptoms: nausea easing, headache ongoing"
            }
        }
    }

    func debugSeedMood(_ seed: MoodSeed, now: Date = Date()) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: ladderNow(now))
        func day(_ back: Int) -> Date { calendar.date(byAdding: .day, value: -back, to: today) ?? today }
        func entry(_ back: Int, _ mood: Int, later: Bool = false, effects: [String: MoodEntry.Severity] = [:]) -> MoodEntry {
            let phase = treatmentPhase(now: day(back))
            return MoodEntry(
                date: day(back), mood: mood, sleep: 2 + (back % 3), energy: 2 + ((back + 1) % 3),
                thirdKind: phase.thirdSlider, thirdValue: 2 + (back % 4),
                contributors: back % 2 == 0 ? ["Sleep", "Work"] : ["Friends"], sideEffects: effects,
                note: back % 4 == 0 ? "Slept badly, felt a bit off in the morning." : nil,
                phase: phase, addedLater: later
            )
        }
        switch seed {
        case .symptomStreak:
            // Nausea has been left at None twice, so leaving it at None today
            // asks "Still noticing nausea?". Headache is still there.
            moodEntries = [
                entry(4, 3, effects: ["Nausea": .moderate, "Headache": .mild]),
                entry(3, 3, effects: ["Nausea": .mild, "Headache": .mild]),
                entry(2, 4, effects: ["Headache": .moderate]),
                entry(1, 4, effects: ["Headache": .mild]),
            ]
        case .twoWeeks:
            // The happy path: every past day has a check-in, a symptom or two,
            // a note, and a dose taken in the morning.
            let symptoms: [[String: MoodEntry.Severity]] = [
                ["Headache": .mild, "Trouble sleeping": .mild],
                ["Nausea": .mild],
                ["Tired": .mild, "Headache": .mild],
                ["Trouble sleeping": .mild],
                ["Appetite changes": .mild, "Tired": .mild],
            ]
            let notes = [
                "Slept badly, felt a bit off in the morning.",
                "Good walk after work. Felt lighter.",
                "Busy day, a little tired by the evening.",
                "Saw friends for dinner.",
            ]
            moodEntries = (1...14).map {
                var item = entry($0, [3, 2, 3, 4, 3, 4, 4][$0 % 7], effects: symptoms[$0 % symptoms.count])
                item.note = notes[$0 % notes.count]
                return item
            }
            var records = dose.state.history.filter { $0.date < day(14) || calendar.isDate($0.date, inSameDayAs: today) }
            for back in 1...14 {
                var record = DoseState.DayRecord(date: day(back))
                record.takenAt = calendar.date(bySettingHour: 8, minute: [0, 5, 10, 15, 20][back % 5], second: 0, of: day(back))
                record.status = .onTime
                record.mood = moodEntries.first { calendar.isDate($0.date, inSameDayAs: day(back)) }?.mood
                records.append(record)
            }
            dose.replaceHistory(records)
        case .mixedWeek:
            moodEntries = [
                entry(1, 4), entry(2, 2, effects: ["Headache": .moderate]),
                entry(4, 3, later: true), entry(5, 1), entry(6, 3),
            ]
            var records = dose.state.history.filter { $0.date < day(7) || calendar.isDate($0.date, inSameDayAs: today) }
            for back in 1...6 {
                var record = DoseState.DayRecord(date: day(back))
                if back == 3 || back == 5 {
                    record.missed = true
                    record.status = .missed
                } else {
                    record.takenAt = calendar.date(bySettingHour: 8, minute: 8 + back, second: 0, of: day(back))
                    record.status = .onTime
                }
                record.mood = moodEntries.first { calendar.isDate($0.date, inSameDayAs: day(back)) }?.mood
                records.append(record)
            }
            dose.replaceHistory(records)
        case .emptyWeek:
            moodEntries = []
            // Today's dose stays: the heading reads it from the same state.
            dose.replaceHistory(dose.state.history.filter { calendar.isDate($0.date, inSameDayAs: today) })
        case .flatFive:
            moodEntries = (1...5).map { entry($0, $0 % 2 == 0 ? 2 : 3) }
        }
        moodEntries.sort { $0.date < $1.date }
        saveMoodFile()
        log.record("debug_seed_mood", ["seed": seed.rawValue])
    }

    /// "Set phase": the start date moves so today falls in that phase.
    func debugSetPhase(_ phase: TreatmentPhase, doseChanged: Bool = false, now: Date = Date()) {
        let days: Int = switch phase {
        case .starting: 5
        case .adjusting: 24
        case .steady: 50
        }
        let calendar = Calendar.current
        forcedWeek = nil
        if doseChanged {
            setup.treatmentStartDate = calendar.date(byAdding: .day, value: -40, to: now)
            setup.lastDoseChangeDate = calendar.date(byAdding: .day, value: -2, to: now)
        } else {
            setup.treatmentStartDate = calendar.date(byAdding: .day, value: -days, to: now)
            setup.lastDoseChangeDate = nil
        }
        log.record("debug_phase", ["phase": phase.rawValue, "dose_changed": String(doseChanged)])
        saveProgress()
    }
}

extension Calendar {
    /// Weeks run Monday to Sunday wherever moods are shown: the Journal, its
    /// calendar, the mood calendar and the day logs.
    static var moodWeeks: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar
    }

    /// "M T W T F S S", in this calendar's order.
    var orderedVeryShortWeekdaySymbols: [String] {
        (0..<7).map { veryShortWeekdaySymbols[($0 + firstWeekday - 1) % 7] }
    }
}
