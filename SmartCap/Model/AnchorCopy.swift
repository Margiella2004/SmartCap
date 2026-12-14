import Foundation

/// The words and default times for the anchor-time question (Part 5.3):
/// "When do you usually have coffee?"
enum AnchorCopy {
    /// Preset name → the verb phrase used in the question, and its "-ing" form.
    private static let verbs: [String: (plain: String, gerund: String)] = [
        "wake up": ("wake up", "waking up"),
        "brush teeth": ("brush your teeth", "brushing your teeth"),
        "shower": ("shower", "showering"),
        "get dressed": ("get dressed", "getting dressed"),
        "coffee": ("have coffee", "having coffee"),
        "breakfast": ("eat breakfast", "eating breakfast"),
        "leave for class/work": ("leave for class or work", "leaving for class or work"),
        "dinner": ("have dinner", "having dinner"),
        "wind down": ("wind down", "winding down"),
        "read": ("read", "reading"),
        "wash up": ("wash up", "washing up"),
        "go to bed": ("go to bed", "going to bed"),
    ]

    /// First words that make a custom activity read as a verb: "Stretch", "Walk the dog".
    private static let knownVerbs: Set<String> = [
        "stretch", "walk", "run", "meditate", "exercise", "pray", "study", "cook", "pack",
        "feed", "water", "tidy", "clean", "shave", "floss", "drive", "commute",
        "work", "nap", "call", "watch", "listen", "play", "practise", "practice", "swim",
    ]

    private static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// "When do you usually have coffee?"
    static func question(for activity: String) -> String {
        let name = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        if let verb = verbs[key(name)] { return "When do you usually \(verb.plain)?" }
        let first = key(name).split(separator: " ").first.map(String.init) ?? ""
        if knownVerbs.contains(first) { return "When do you usually \(name.lowercased())?" }
        return "When is \u{201C}\(name)\u{201D} usually?"
    }

    /// "brushing your teeth", for "You'll take it after brushing your teeth".
    static func gerund(for activity: String) -> String {
        let name = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        return verbs[key(name)]?.gerund ?? "\u{201C}\(name)\u{201D}"
    }

    /// "have coffee", for "Right where you have coffee".
    static func plain(for activity: String) -> String {
        let name = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        return verbs[key(name)]?.plain ?? "do \u{201C}\(name)\u{201D}"
    }

    /// "coffee", for "after coffee at 8:00".
    static func short(for activity: String) -> String {
        let name = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        return verbs[key(name)] == nil ? "\u{201C}\(name)\u{201D}" : name.lowercased()
    }

    /// The time the wheel starts on for an activity.
    static func prefill(for activity: String, timeOfDay: DoseTimeOfDay) -> ClockTime {
        switch (key(activity), timeOfDay) {
        case ("wake up", _): ClockTime(7)
        case ("brush teeth", .morning), ("shower", .morning): ClockTime(7, 15)
        case ("get dressed", _): ClockTime(7, 30)
        case ("coffee", _): ClockTime(8)
        case ("breakfast", _): ClockTime(8, 15)
        case ("leave for class/work", _): ClockTime(8, 30)
        case ("dinner", _): ClockTime(19)
        case ("wind down", _): ClockTime(21, 30)
        case ("read", _): ClockTime(22)
        case ("wash up", _), ("shower", .night): ClockTime(22, 15)
        case ("brush teeth", .night): ClockTime(22, 30)
        case ("go to bed", _): ClockTime(23)
        default: timeOfDay == .morning ? ClockTime(8) : ClockTime(22)
        }
    }
}
