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

/// Seven days across the screen with today in the middle, paged back through
/// earlier weeks. Tapping a past day selects it; tapping today clears the
/// selection. The highlight stays in the middle: once today's dose is taken
/// the days slide along under it so tomorrow moves into the middle.
struct WeekStrip: View {
    let history: [DoseState.DayRecord]
    let today: Date
    /// Today's dose is done, so the highlight moves on to tomorrow.
    var isTodayTaken = false
    /// The past day being looked at, or `nil` for today.
    @Binding var selectedDay: Date?
    var weeksBack = 12
    /// Days before this have no circle at all: the app wasn't set up yet.
    var blankBefore: Date?
    let onSeeAll: () -> Void
    /// Home has the Journal tab instead.
    var showsSeeAll = true

    private let calendar = Calendar.current
    /// One page's width, so the current page can lay out a day either side.
    @State private var pageWidth: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The middle column: today, or tomorrow once today is taken.
    private var focusDay: Date {
        let start = calendar.startOfDay(for: today)
        return isTodayTaken ? (calendar.date(byAdding: .day, value: 1, to: start) ?? start) : start
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: BrandSpace.tight) {
            if showsSeeAll {
                Button(action: onSeeAll) {
                    Text("See all")
                        .achooTypography(BrandType.lead)
                        .foregroundStyle(BrandColor.muted)
                        .frame(minHeight: BrandSize.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, BrandSpace.page)
            }

            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    // By position, so the pages keep their place when the days move on.
                    ForEach(Array(weeks.enumerated()), id: \.offset) { index, start in
                        Group {
                            if index == weeks.count - 1, pageWidth > 0 {
                                currentPage
                            } else {
                                week(startingAt: start)
                            }
                        }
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

    /// The first day of each page, oldest first. The last page runs three days
    /// either side of the middle day.
    private var weeks: [Date] {
        let thisPage = calendar.date(byAdding: .day, value: -3, to: focusDay) ?? focusDay
        return (0...weeksBack).reversed().compactMap {
            calendar.date(byAdding: .day, value: -7 * $0, to: thisPage)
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
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
    }

    /// This week's page: the highlight is fixed in the middle and nine days sit
    /// under it, one hidden past each edge, so a day can slide in or out.
    private var currentPage: some View {
        let column = pageWidth / 7
        return HStack(spacing: 0) {
            // Keyed by date, so each day keeps its circle and slides along.
            ForEach((-4...4).compactMap { calendar.date(byAdding: .day, value: $0, to: focusDay) }, id: \.self) { day in
                dayColumn(day).frame(width: column)
            }
        }
        .frame(width: pageWidth)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(BrandColor.unvisited)
                .padding(.horizontal, 2)
                .frame(width: column)
        }
        .clipped()
        // The dose lands first, then the days move along by one.
        .animation(
            reduceMotion ? DS.Motion.crossfade : .spring(response: 0.55, dampingFraction: 0.8).delay(0.35),
            value: focusDay
        )
    }

    private func dayColumn(_ day: Date) -> some View {
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let record = history.first { calendar.isDate($0.date, inSameDayAs: day) }
        var status = DayStatus(day: day, today: today, record: record, calendar: calendar)
        // The heading reads today's dose from the phase; the strip follows it,
        // so the two can never disagree.
        if isToday, isTodayTaken, !status.isTaken { status = .taken }
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        let isBlank = status == .empty && blankBefore.map { day < calendar.startOfDay(for: $0) } == true
        let isFocus = calendar.isDate(day, inSameDayAs: focusDay)

        return Button {
            Haptics.play(.buttonPress)
            selectedDay = isToday ? nil : day
        } label: {
            VStack(spacing: 4) {
                DayLetter(letter: letter(for: day), isToday: isFocus)
                    .opacity(isBlank ? 0.4 : 1)
                MoodDayCircle(
                    mood: record?.mood, isFuture: status == .future,
                    doseTaken: status == .taken || status == .takenLate,
                    isSelected: isSelected, isFocused: isFocus
                )
                    .opacity(isBlank ? 0 : 1)
                    .modifier(DosePop(isLanded: isToday && isTodayTaken && !reduceMotion))
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(status == .future || isBlank)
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

struct MoodDayCircle: View {
    let mood: Int?
    let isFuture: Bool
    /// The dose was taken that day too. A mood on its own shows faded; mood
    /// and dose together show the full colour.
    var doseTaken = true
    var isSelected = false
    /// In the grey highlight, a day still to come turns white so it shows.
    var isFocused = false

    var size: CGFloat = 31

    var body: some View {
        Circle()
            .fill(fill)
            .overlay {
                if mood == nil, doseTaken, !isFuture {
                    // Dose only: a check on the purple.
                    HL.check.view(size: size * 0.55)
                        .foregroundStyle(BrandColor.onBrand)
                }
                if let mood, !isFuture {
                    MoodFaceShape(value: Double(mood), drawsOutline: false)
                        .stroke(
                            doseTaken ? BrandColor.onBrand : MoodPalette.color(mood),
                            style: StrokeStyle(lineWidth: size * 0.052, lineCap: .round, lineJoin: .round)
                        )
                        .padding(size * 0.22)
                }
            }
            .overlay {
                Circle()
                    .strokeBorder(BrandColor.accentDeep, lineWidth: 2)
                    .padding(-4)
                    .opacity(isSelected ? 1 : 0)
            }
            .frame(width: size, height: size)
            .padding(4)
            .accessibilityHidden(true)
    }

    private var fill: Color {
        if isFuture { return isFocused ? BrandColor.card : BrandColor.unvisited }
        // No mood: purple if the dose was taken, the pale wash if not.
        guard let mood else { return doseTaken ? BrandColor.accent : BrandColor.accentWash }
        return doseTaken ? MoodPalette.color(mood) : MoodPalette.faded(mood)
    }
}

/// A small pop on today's circle as the dose lands.
private struct DosePop: ViewModifier {
    let isLanded: Bool

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(1), trigger: isLanded) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack(\.self) {
                SpringKeyframe(isLanded ? 1.18 : 1, duration: 0.18)
                SpringKeyframe(1, duration: 0.3, spring: .bouncy)
            }
        }
    }
}

/// The weekday letter. Today's sits in a filled circle under a small pointer.
private struct DayLetter: View {
    let letter: String
    let isToday: Bool

    var body: some View {
        Text(letter)
            .achooTypography(BrandType.metadata)
            .foregroundStyle(isToday ? BrandColor.ink : BrandColor.muted)
            .frame(width: 20, height: 20)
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
                Circle().strokeBorder(foreground, lineWidth: status == .todayPending ? 2.5 : 0)
                NotchedCircle(isCut: status == .takenLate).fill(foreground)
                    .scaleEffect(status.isTaken || reduceMotion ? 1 : 0.01)
                    .opacity(status.isTaken ? 1 : 0)
            case .missed:
                Circle().strokeBorder(secondary, lineWidth: 1.5)
                DiagonalLine()
                    .stroke(secondary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .padding(size * 0.3)
            case .future, .empty:
                Circle().fill(BrandColor.card)
                Circle().strokeBorder(BrandColor.cardBorder, lineWidth: 1)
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
