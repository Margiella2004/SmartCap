import SwiftUI

/// Sample data for components that take app models (a pharmacy, a week of
/// doses). A sketch can't draw these, so the lab fills them with believable
/// values, the same for every render.
@MainActor
enum LabSamples {
    private static let calendar = Calendar.current
    private static var today: Date { calendar.startOfDay(for: Date()) }

    private static func day(_ back: Int) -> Date {
        calendar.date(byAdding: .day, value: -back, to: today) ?? today
    }

    static func capInfo(_ n: LabNode) -> CapInfo {
        CapInfo(pillCount: n.int("pillCount") ?? 24, batteryPercent: n.int("batteryPercent") ?? 82)
    }

    static func closedRange(_ n: LabNode) -> ClosedRange<Int> { 0...90 }

    static func dayRecordList(_ n: LabNode) -> [DoseState.DayRecord] {
        (0..<7).map { back in
            var record = DoseState.DayRecord(date: day(back))
            if back > 0 {
                if back == 3 { record.missed = true } else { record.takenAt = day(back).addingTimeInterval(9 * 3600) }
            }
            record.mood = back == 0 ? nil : 2 + back % 4
            return record
        }
    }

    static func homeHeadline(_ n: LabNode) -> HomeHeadline {
        HomeHeadline(text: n.text("headline") ?? "Time to take your pill", needsYou: n.flag("needsYou") ?? true)
    }

    static func mainTab(_ n: LabNode) -> MainTab {
        MainTab(rawValue: n.choice("selection") ?? "") ?? .today
    }

    static func pharmacy(_ n: LabNode) -> Pharmacy {
        var pharmacy = FakePharmacies.all[0]
        if let name = n.text("name") { pharmacy.name = name }
        return pharmacy
    }

    static func routineEntry(_ n: LabNode) -> RoutineEntry {
        .activity(n.text("name") ?? "Brush teeth", in: "bathroom")
    }

    static func routineItem(_ n: LabNode) -> RoutineItem {
        RoutineItem(id: UUID(), name: n.text("name") ?? "Brush teeth", room: .bathroom, isDose: false)
    }

    static func severityOptional(_ n: LabNode) -> MoodEntry.Severity? {
        switch n.choice("severity") {
        case "mild": .mild
        case "moderate": .moderate
        case "strong": .strong
        default: nil
        }
    }

    static func supplyPeek(_ n: LabNode) -> SupplyPeek {
        SupplyPeek.make(
            status: SupplyStatus(rawValue: n.choice("status") ?? "") ?? .orderToday,
            pillsLeft: n.int("pillsLeft") ?? 3,
            daysLeft: n.int("daysLeft") ?? 3,
            capacity: 30,
            label: n.text("label") ?? "Sertraline 50 mg",
            takenAt: nil,
            pharmacy: FakePharmacies.all.first,
            order: nil
        )
    }

    static func weekDay(_ n: LabNode) -> OnboardingModel.WeekDay {
        weekDayList(n)[1]
    }

    static func weekDayList(_ n: LabNode) -> [OnboardingModel.WeekDay] {
        let records = dayRecordList(n)
        return (0..<7).reversed().map { back in
            OnboardingModel.WeekDay(
                date: day(back),
                entry: back == 0 ? nil : moodEntry(back),
                record: records[back],
                isToday: back == 0,
                isFuture: false
            )
        }
    }

    private static func moodEntry(_ back: Int) -> MoodEntry {
        MoodEntry(
            date: day(back), mood: 2 + back % 4, sleep: 3, energy: 3,
            thirdKind: .anxiety, thirdValue: 3,
            sideEffects: back % 2 == 0 ? ["Nausea": .mild] : [:],
            phase: .starting
        )
    }
}

/// The setup progress as drawn: one piece per dash, "done | half | todo".
@MainActor
func labProgressLine(_ n: LabNode) -> ProgressLine {
    guard var items = n.list("bars"), !items.isEmpty else {
        return ProgressLine(value: n.double("value") ?? 0.5)
    }
    if items.count == 1, let count = Int(items[0]), count > 1 {
        items = Array(repeating: "todo", count: count)  // only the number of dashes was given
    }
    let stages = SetupStage.allCases
    let bars = items.prefix(stages.count).enumerated().map { index, item -> SetupBar in
        let word = item.lowercased()
        let fill: Double = switch word {
        case "done", "full", "filled", "complete": 1
        case "half", "current", "partial": 0.5
        case "todo", "empty", "": 0
        default: min(max(Double(word.replacingOccurrences(of: "%", with: "")).map { $0 > 1 ? $0 / 100 : $0 } ?? 0, 0), 1)
        }
        return SetupBar(stage: stages[index], fill: fill)
    }
    return ProgressLine(bars: bars)
}

/// The components whose init isn't the plain memberwise one.
@MainActor
extension LabFactory {
    static let custom: [String: @MainActor (LabNode) -> AnyView] = [
        "PrimaryButton": { n in AnyView(PrimaryButton(n.text("title") ?? "Continue") {}) },
        "LinkButton": { n in AnyView(LinkButton(n.text("title") ?? "Not now") {}) },
        "PlainTextButton": { n in
            AnyView(PlainTextButton(n.text("title") ?? "Not now", color: LabTokens.color(n.token("color")) ?? DS.Colour.ink) {})
        },
        "CapButton": { n in AnyView(CapButton(n.text("title") ?? "Continue") {}) },
        "GroupLabel": { n in AnyView(GroupLabel(n.text("text") ?? "Group")) },
        "HelperText": { n in AnyView(HelperText(n.text("text") ?? "A short helper line.")) },
        "ProgressLine": { n in AnyView(labProgressLine(n)) },
        "Screen": { n in AnyView(LabScreenFrame(node: n)) },
        "GroupedCard": { n in
            // Settings rows sit in the settings screens' own group, which adds
            // their side padding and the hairlines between them.
            let rows = n.slot("content")
            if rows.contains(where: { ["SettingsRow", "ToggleRow"].contains($0.component) }) {
                return AnyView(SettingsGroup { LabSlot(rows) })
            }
            return AnyView(GroupedCard { LabSlot(rows) })
        },
    ]
}
