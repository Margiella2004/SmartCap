import Foundation

/// Morning or night. Set in "Set a schedule" (M5); everything downstream reads it.
enum DoseTimeOfDay: String, Codable, CaseIterable, Sendable {
    case morning, night

    /// "Morning dose"
    var doseLabel: String { self == .morning ? "Morning dose" : "Night dose" }
    /// "morning"
    var noun: String { rawValue }
}

/// A wall-clock time with no date: "8:00 wherever you are".
struct ClockTime: Codable, Hashable, Sendable, Comparable {
    /// Minutes after midnight, 0..<1440.
    var minutes: Int

    init(minutes: Int) {
        self.minutes = ((minutes % 1440) + 1440) % 1440
    }

    init(_ hour: Int, _ minute: Int = 0) {
        self.init(minutes: hour * 60 + minute)
    }

    var hour: Int { minutes / 60 }
    var minute: Int { minutes % 60 }

    func adding(minutes delta: Int) -> ClockTime {
        ClockTime(minutes: minutes + delta)
    }

    /// The nearest 5 minutes, for display.
    var roundedToFive: ClockTime {
        ClockTime(minutes: Int((Double(minutes) / 5).rounded()) * 5)
    }

    /// "8:00", "12:30"
    var text: String {
        let twelve = hour % 12 == 0 ? 12 : hour % 12
        return "\(twelve):" + String(format: "%02d", minute)
    }

    /// "8:00 AM"
    var textWithPeriod: String {
        text + (hour < 12 ? " AM" : " PM")
    }

    static func < (a: ClockTime, b: ClockTime) -> Bool { a.minutes < b.minutes }

    /// This time on a given day, in the calendar's time zone.
    func date(on day: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: day)
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: start) ?? start
    }

    init(of date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        self.init((parts.hour ?? 0), parts.minute ?? 0)
    }
}

/// The one time the person tells us: when they usually do the activity next to
/// the dose. Everything about the reminder comes from it (Part 5).
struct ScheduleAnchor: Codable, Equatable, Sendable {
    enum Relation: String, Codable, Sendable {
        /// The anchor happens before the dose: the normal case.
        case before
        /// The dose is first in the routine; the anchor follows it.
        case after
    }

    enum Confidence: String, Codable, Sendable {
        case set, unsure, learned
    }

    var activityId: UUID
    var relation: Relation
    var usualTime: ClockTime
    /// Saturday and Sunday, when "Different on weekends" is on.
    var weekendTime: ClockTime?
    var confidence: Confidence = .set
    var askedAt: Date
    var lastSuggestionAt: Date?
    var lastKeptAt: Date?
}

/// Settings → Dose → Reminder. Quiet hours live in the cap's alert settings.
struct ReminderSettings: Codable, Equatable, Sendable {
    enum Length: String, Codable, CaseIterable, Sendable {
        case short, normal, long

        /// Minutes from the expected dose time to the window closing.
        var minutesAfterExpected: Int {
            switch self {
            case .short: 50
            case .normal: 110
            case .long: 170
            }
        }

        var title: String {
            switch self {
            case .short: "Short"
            case .normal: "Normal"
            case .long: "Long"
            }
        }
    }

    var length: Length = .normal
    var capLight = true
    var notification = true
    var capSound = true
    var lastCall = true
    /// "Learn from my cap": off hides the suggestion to move the reminder.
    var learn = true
}

/// One timed step of the reminder ladder.
struct LadderStep: Codable, Equatable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case capLight, notification, capSound, lastCall, close
    }

    var kind: Kind
    var at: Date
}

/// One day's reminder window, with exact times. Displayed times are rounded to
/// the nearest 5 minutes; these are not.
struct DoseSchedule: Codable, Equatable, Sendable {
    /// The start of the calendar day the window opens on.
    var doseDay: Date
    /// D: when we expect the dose.
    var expected: Date
    var opens: Date
    var closes: Date
    /// The steps that will fire, in order. "close" is always last.
    var ladder: [LadderStep]
    /// "Morning dose"
    var label: String

    func step(_ kind: LadderStep.Kind) -> LadderStep? {
        ladder.first { $0.kind == kind }
    }

    func contains(_ date: Date) -> Bool {
        date >= opens && date < closes
    }
}

/// How a dose day turned out against its window.
enum DoseStatus: String, Codable, Sendable {
    /// Inside the window.
    case onTime
    /// After the window closed, the same dose day.
    case late
    /// The window closed and nothing was taken.
    case missed
    /// Up to 2 hours before the window opened. Counts as on time.
    case early

    var countsAsOnTime: Bool { self == .onTime || self == .early }
}

/// Where a "taken" came from.
enum DoseSource: String, Codable, Sendable {
    case cap, manual
}
