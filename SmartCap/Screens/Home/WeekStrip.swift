import AchooDesignSystem
import SwiftUI

/// How one day's dose went, for the week strip and the history list.
enum DayStatus: Equatable {
    case taken, takenLate, missed, todayPending, future, empty

    init(day: Date, today: Date, record: DoseState.DayRecord?, calendar: Calendar = .current) {
        let isToday = calendar.isDate(day, inSameDayAs: today)
        if !isToday, day > today {
            self = .future
        } else if record?.takenAt != nil {
            self = record?.late == true ? .takenLate : .taken
        } else if record?.missed == true {
            self = .missed
        } else {
            self = isToday ? .todayPending : .empty
        }
    }

    var isTaken: Bool { self == .taken || self == .takenLate }
}

enum DoseFormat {
    /// "8:12"
    static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm"
        return formatter.string(from: date)
    }

    /// "Sat, Dec 12th"
    static func shortDay(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date) + ", " + monthDay(date)
    }

    /// "Dec 12th"
    static func monthDay(_ date: Date) -> String {
        let day = Calendar.current.component(.day, from: date)
        let suffix = switch day {
        case 11, 12, 13: "th"
        default: switch day % 10 { case 1: "st"; case 2: "nd"; case 3: "rd"; default: "th" }
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter.string(from: date) + " \(day)\(suffix)"
    }

    /// "Taken at 8:12", "Taken late at 10:41", "Missed" or "Nothing recorded".
    static func summary(_ record: DoseState.DayRecord?) -> String {
        guard let record else { return "Nothing recorded" }
        if let takenAt = record.takenAt {
            return (record.late ? "Taken late at " : "Taken at ") + time(takenAt)
        }
        return record.missed ? "Missed" : "Nothing recorded"
    }
}

/// A day on Home: purple with its face once the mood is logged, light purple
/// while it isn't, grey for days still to come.
/// One colour per mood. Purple is kept for a day with only the dose taken.
/// Checked, with that purple, for colour-blind separation and 3:1 against
/// white; the face is drawn on top too, so the colour is never the only cue.
enum MoodPalette {
    static func color(_ mood: Int) -> Color {
        switch mood {
        case ...1: Color(red: 0x3E / 255, green: 0x5B / 255, blue: 0xB8 / 255) // Very low, indigo
        case 2: Color(red: 0x2C / 255, green: 0x9F / 255, blue: 0xB4 / 255)    // Low, teal
        case 3: Color(red: 0xE3 / 255, green: 0x6A / 255, blue: 0x3A / 255)    // Okay, coral
        case 4: Color(red: 0xC2 / 255, green: 0x48 / 255, blue: 0x9E / 255)    // Good, pink
        default: Color(red: 0x2E / 255, green: 0x86 / 255, blue: 0xDE / 255)   // Great, sky blue
        }
    }

    /// The same colour, faded towards white: a mood logged with no dose yet.
    static func faded(_ mood: Int) -> Color {
        color(mood).mix(with: .white, by: 0.8)
    }
}

/// A full circle, with a 6pt bite out of the top-right edge for a late dose.
struct NotchedCircle: Shape {
    let isCut: Bool

    func path(in rect: CGRect) -> Path {
        let circle = Path(ellipseIn: rect)
        guard isCut else { return circle }
        let reach = rect.width / 2 * 0.7071
        let bite = CGRect(x: rect.midX + reach - 6, y: rect.midY - reach - 6, width: 12, height: 12)
        return circle.subtracting(Path(ellipseIn: bite))
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct DiagonalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}
