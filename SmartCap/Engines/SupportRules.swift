import Foundation

/// Where the person is in treatment. Drives what the mood journal asks and
/// what Home teaches. Counted from the later of the start date and the last
/// dose change, so a dose change restarts at Starting.
enum TreatmentPhase: String, Codable, CaseIterable, Sendable {
    /// Weeks 0–2.
    case starting
    /// Weeks 3–5, up to the week-6 check.
    case adjusting
    /// Six weeks and on.
    case steady

    static func week(start: Date, lastDoseChange: Date? = nil, now: Date, calendar: Calendar = .current) -> Int {
        let from = max(start, lastDoseChange ?? start)
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: now)
        ).day ?? 0
        return max(days, 0) / 7
    }

    init(week: Int) {
        switch week {
        case ..<3: self = .starting
        case 3..<6: self = .adjusting
        default: self = .steady
        }
    }

    init(start: Date, lastDoseChange: Date? = nil, now: Date, calendar: Calendar = .current) {
        self.init(week: Self.week(start: start, lastDoseChange: lastDoseChange, now: now, calendar: calendar))
    }

    /// The third slider on the check-in's first screen.
    var thirdSlider: MoodEntry.ThirdKind {
        switch self {
        case .starting: .anxiety
        case .adjusting: .enjoyment
        case .steady: .feelingFlat
        }
    }
}

/// One day's check-in. Separate from the dose: mood never needs a pill.
struct MoodEntry: Codable, Equatable, Sendable, Identifiable {
    enum ThirdKind: String, Codable, Sendable {
        /// 1 very tense … 5 calm.
        case anxiety
        /// 1 nothing felt good … 5 a lot felt good.
        case enjoyment
        /// 1 very muted … 5 fully there.
        case feelingFlat
    }

    enum Severity: String, Codable, CaseIterable, Sendable {
        case mild, moderate, strong
    }

    static let restless = "Feeling restless"

    /// The start of the day.
    var date: Date
    /// 1 very low … 5 great. The only required answer.
    var mood: Int
    var sleep: Int?
    var energy: Int?
    var thirdKind: ThirdKind
    var thirdValue: Int?
    var contributors: [String] = []
    /// Empty when "None today" was chosen, or the block wasn't shown.
    var sideEffects: [String: Severity] = [:]
    var note: String?
    var tier: SupportTier = .okay
    var phase: TreatmentPhase
    /// Filled in for an earlier day.
    var addedLater = false
    /// "Still noticing it?" answered No that day: tracking stopped
    /// (SymptomTracker). Optional so older check-ins still load.
    var symptomsClosed: [String]?
    /// "Still noticing it?" answered Yes that day: the None count restarts.
    var symptomsKept: [String]?

    var id: Date { date }
}

/// Which confirm screen a check-in ends on.
enum SupportTier: Int, Codable, Comparable, CaseIterable, Sendable {
    case okay = 0
    case lowDay = 1
    case lowForAWhile = 2

    static func < (a: SupportTier, b: SupportTier) -> Bool { a.rawValue < b.rawValue }

    /// Entries saved before December 14, 2026 may hold tier 3 ("needs help
    /// now", removed with the crisis lines): they read as tier 2.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(Int.self)
        self = SupportTier(rawValue: min(max(raw, 0), 2)) ?? .okay
    }
}

/// Every threshold behind the support tiers, in one place.
///
/// These are placeholders pending clinician review. // needs clinician review
struct SupportRules: Equatable, Sendable {
    /// Mood at or below this is "low": 2 is Low, 1 is Very low.
    var lowMood = 2
    /// Mood at this level, with tension or restlessness, is tier 2 at once.
    var veryLowMood = 1
    /// Anxiety at or below this counts as tense: 2 is Tense, 1 is Very tense.
    var tenseAnxiety = 2
    /// Tier 2: low on this many…
    var lowDaysNeeded = 3
    /// …of the last this many entries, today included.
    var lowDaysWindow = 4
    /// Tier 2: mood this many stops under the recent average.
    var dropFromAverage = 2.0
    /// The days before today that the average is taken over.
    var averageDays = 7

    static let placeholder = SupportRules()
}

/// Decides the support tier when a check-in is saved.
///
/// - Parameters:
///   - today: the entry being saved.
///   - recent: earlier entries, in any order. Today's own date is ignored.
func supportTier(
    today: MoodEntry,
    recent: [MoodEntry],
    phase: TreatmentPhase,
    rules: SupportRules = .placeholder,
    calendar: Calendar = .current
) -> SupportTier {
    // Tier 2 at once: very low, with tension or restlessness.
    let tense = today.thirdKind == .anxiety && (today.thirdValue.map { $0 <= rules.tenseAnxiety } ?? false)
    let restless = today.sideEffects[MoodEntry.restless] != nil
    if today.mood <= rules.veryLowMood, tense || restless { return .lowForAWhile }

    let earlier = recent
        .filter { !calendar.isDate($0.date, inSameDayAs: today.date) && $0.date < today.date }
        .sorted { $0.date > $1.date }

    // Tier 2: low on most recent entries.
    let lately = [today] + earlier.prefix(rules.lowDaysWindow - 1)
    if lately.filter({ $0.mood <= rules.lowMood }).count >= rules.lowDaysNeeded { return .lowForAWhile }

    // Tier 2: any side effect rated strong.
    if today.sideEffects.values.contains(.strong) { return .lowForAWhile }

    // Tier 2: a sharp drop against the last week.
    let weekStart = calendar.date(byAdding: .day, value: -rules.averageDays, to: today.date) ?? today.date
    let week = earlier.filter { $0.date >= weekStart }
    if !week.isEmpty {
        let average = Double(week.map(\.mood).reduce(0, +)) / Double(week.count)
        if average - Double(today.mood) >= rules.dropFromAverage { return .lowForAWhile }
    }

    // Tier 1: a low day.
    if today.mood <= rules.lowMood { return .lowDay }
    return .okay
}
