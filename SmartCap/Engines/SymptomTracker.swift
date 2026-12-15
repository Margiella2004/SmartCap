import Foundation

/// Follows each symptom from the day it was first ticked until the person says
/// it's gone. Everything is worked out from the saved check-ins, so editing a
/// past day just changes the story. Pure functions; the screens hold no rules.
///
/// - A symptom ticked in a check-in is tracked from then on: every later
///   check-in shows its slider, from None to Strong.
/// - After `noneStreakToAsk` check-ins in a row at None, saving today's
///   check-in asks "Still noticing it?". Yes resets the count; No closes it.
/// - A check-in that leaves a followed symptom out counts as None for it.
///   Days without a check-in don't count either way.
/// - A closed symptom ticked again starts a new run.
enum SymptomTracker {
    // needs clinician review
    static let noneStreakToAsk = 3

    struct Tracked: Equatable, Sendable {
        var name: String
        /// The day this run started.
        var startedOn: Date
        /// The latest answer; nil means None.
        var last: MoodEntry.Severity?
        /// Check-ins in a row at None since it was last noticed or kept.
        var noneStreak: Int

        /// "Day 4": days since it started, counting that day as 1.
        func day(on date: Date, calendar: Calendar = .current) -> Int {
            (calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: startedOn), to: calendar.startOfDay(for: date)
            ).day ?? 0) + 1
        }
    }

    /// The symptoms being tracked going into `day`, from the check-ins before it.
    /// Strongest first, then the newest.
    static func tracked(in entries: [MoodEntry], before day: Date, calendar: Calendar = .current) -> [Tracked] {
        let cutoff = calendar.startOfDay(for: day)
        var active: [String: Tracked] = [:]
        for entry in entries.sorted(by: { $0.date < $1.date }) where entry.date < cutoff {
            apply(entry, to: &active)
        }
        return sorted(Array(active.values))
    }

    /// The symptoms to ask about after the check-in on `day` was saved.
    static func due(in entries: [MoodEntry], on day: Date, calendar: Calendar = .current) -> [Tracked] {
        let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)) ?? day
        return tracked(in: entries, before: next, calendar: calendar)
            .filter { $0.noneStreak >= noneStreakToAsk }
    }

    private static func apply(_ entry: MoodEntry, to active: inout [String: Tracked]) {
        for name in active.keys where entry.sideEffects[name] == nil {
            active[name]?.last = nil
            active[name]?.noneStreak += 1
        }
        for (name, severity) in entry.sideEffects {
            if var symptom = active[name] {
                symptom.last = severity
                symptom.noneStreak = 0
                active[name] = symptom
            } else {
                active[name] = Tracked(name: name, startedOn: entry.date, last: severity, noneStreak: 0)
            }
        }
        for name in entry.symptomsKept ?? [] {
            active[name]?.noneStreak = 0
        }
        for name in entry.symptomsClosed ?? [] {
            active[name] = nil
        }
    }

    private static func sorted(_ symptoms: [Tracked]) -> [Tracked] {
        func rank(_ severity: MoodEntry.Severity?) -> Int {
            switch severity {
            case .strong: 3
            case .moderate: 2
            case .mild: 1
            case nil: 0
            }
        }
        return symptoms.sorted {
            if rank($0.last) != rank($1.last) { return rank($0.last) > rank($1.last) }
            if $0.startedOn != $1.startedOn { return $0.startedOn > $1.startedOn }
            return $0.name < $1.name
        }
    }
}
