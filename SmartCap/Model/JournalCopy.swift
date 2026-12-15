import Foundation

/// The words the Journal uses to sum up a week. Plain and never a verdict:
/// there is no "bad week".
enum JournalCopy {
    /// How many check-ins a week needs before it gets a headline and a chart.
    static let minimumCheckIns = 3

    // needs clinician review
    static func headline(average: Double, previous: Double?, spread: Int) -> String {
        if let previous {
            if average - previous >= 0.5 { return "lighter week." }
            if previous - average >= 0.5 { return "heavier week." }
        }
        return spread >= 3 ? "mixed week." : "steady week."
    }

    // needs clinician review
    static let tooFewHeadline = "taking shape."
    /// The week card's word while there are too few check-ins.
    static let tooFewLabel = "Still filling in"
    // needs clinician review
    static let tooFewBody = "A few more check-ins and your week will take shape."

    /// "Nausea is easing", "Nausea on 3 days". `nil` when nothing was noticed.
    // needs clinician review
    static func symptomLine(name: String?, days: Int, previousDays: Int?) -> String? {
        guard let name, days > 0 else {
            return previousDays.map { $0 > 0 } == true ? "No symptoms noticed this week" : nil
        }
        if let previousDays, previousDays > days { return "\(name) is easing" }
        if let previousDays, previousDays > 0, previousDays < days { return "\(name) showed up more" }
        return "\(name) on \(days) \(days == 1 ? "day" : "days")"
    }
}
