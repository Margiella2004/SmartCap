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

    /// "Taken at 8:12", "Taken late at 10:41", "Missed" or "Nothing recorded".
    static func summary(_ record: DoseState.DayRecord?) -> String {
        guard let record else { return "Nothing recorded" }
        if let takenAt = record.takenAt {
            return (record.late ? "Taken late at " : "Taken at ") + time(takenAt)
        }
        return record.missed ? "Missed" : "Nothing recorded"
    }
}

/// Seven days across the screen, paged back through earlier weeks. Tapping a
/// past day selects it; tapping today clears the selection.
struct WeekStrip: View {
    let history: [DoseState.DayRecord]
    let today: Date
    /// The past day being looked at, or `nil` for today.
    @Binding var selectedDay: Date?
    var weeksBack = 12
    let onSeeAll: () -> Void

    private let calendar = Calendar.current

    var body: some View {
        VStack(alignment: .trailing, spacing: BrandSpace.tight) {
            Button(action: onSeeAll) {
                Text("See all")
                    .achooTypography(BrandType.lead)
                    .foregroundStyle(BrandColor.onBrandSecondary)
                    .frame(minHeight: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, BrandSpace.page)

            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(weeks, id: \.self) { start in
                        week(startingAt: start)
                            .padding(.horizontal, BrandSpace.page)
                            .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.trailing)
        }
    }

    /// The first day of each week shown, oldest first, ending with this week.
    private var weeks: [Date] {
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? calendar.startOfDay(for: today)
        return (0...weeksBack).reversed().compactMap {
            calendar.date(byAdding: .weekOfYear, value: -$0, to: thisWeek)
        }
    }

    private func week(startingAt start: Date) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { offset in
                if let day = calendar.date(byAdding: .day, value: offset, to: start) {
                    dayColumn(day)
                }
            }
        }
    }

    private func dayColumn(_ day: Date) -> some View {
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let record = history.first { calendar.isDate($0.date, inSameDayAs: day) }
        let status = DayStatus(day: day, today: today, record: record, calendar: calendar)
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false

        return Button {
            Haptics.play(.buttonPress)
            selectedDay = isToday ? nil : day
        } label: {
            VStack(spacing: BrandSpace.tight) {
                DayLetter(letter: letter(for: day), isToday: isToday)
                DayCircle(status: status, isSelected: isSelected,
                          foreground: BrandColor.onBrand, secondary: BrandColor.onBrandSecondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(status == .future)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(accessibilityValue(status, record: record, isToday: isToday))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func letter(for day: Date) -> String {
        let index = calendar.component(.weekday, from: day) - 1
        return calendar.veryShortStandaloneWeekdaySymbols[index]
    }

    private func accessibilityValue(_ status: DayStatus, record: DoseState.DayRecord?, isToday: Bool) -> String {
        switch status {
        case .future: "Upcoming"
        case .todayPending: "Today, not taken yet"
        default: (isToday ? "Today, " : "") + DoseFormat.summary(record)
        }
    }
}

/// The weekday letter. Today's sits in a filled circle under a small pointer.
private struct DayLetter: View {
    let letter: String
    let isToday: Bool

    var body: some View {
        VStack(spacing: 2) {
            Triangle()
                .fill(BrandColor.accent)
                .frame(width: 8, height: 5)
                .opacity(isToday ? 1 : 0)
            Text(letter)
                .achooTypography(BrandType.metadata)
                .foregroundStyle(isToday ? BrandColor.ink : BrandColor.onBrandSecondary)
                .frame(width: 24, height: 24)
                .background(isToday ? BrandColor.accent : .clear, in: Circle())
        }
    }
}

/// One day's 36pt circle.
struct DayCircle: View {
    let status: DayStatus
    var isSelected = false
    var size: CGFloat = 36
    var foreground = DS.Colour.ink
    var secondary = DS.Colour.inkTertiary

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            switch status {
            case .taken, .takenLate, .todayPending:
                // Today fills from the centre outward when the dose is taken.
                Circle().strokeBorder(foreground, lineWidth: 2.5)
                NotchedCircle(isCut: status == .takenLate).fill(foreground)
                    .scaleEffect(status.isTaken || reduceMotion ? 1 : 0.01)
                    .opacity(status.isTaken ? 1 : 0)
            case .missed:
                Circle().strokeBorder(secondary, lineWidth: 1.5)
                DiagonalLine()
                    .stroke(secondary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .padding(size * 0.3)
            case .future, .empty:
                Circle().fill(DS.Colour.line)
            }
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: status)
        .overlay {
            // The selection ring sits 3pt outside the circle.
            Circle().strokeBorder(foreground, lineWidth: 2)
                .padding(-5)
                .opacity(isSelected ? 1 : 0)
                .animation(DS.Motion.fadeQuick, value: isSelected)
        }
        .padding(5)
    }
}

/// A full circle, with a 6pt bite out of the top-right edge for a late dose.
private struct NotchedCircle: Shape {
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

private struct DiagonalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}
