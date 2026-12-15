import AchooDesignSystem
import SwiftUI

/// The Journal's calendar: opened by tapping the week's dates. One month at a
/// time with ‹ › to change month, the Journal's week shaded. Tapping a day
/// brings the Journal to that day's log. Weeks start on Monday, like the Journal's.
struct JournalCalendarSheet: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    /// The Monday of the week the Journal is showing.
    let shownWeek: Date
    let onPick: (Date) -> Void

    @State private var month: Date

    private static let circle: CGFloat = 28

    init(shownWeek: Date, onPick: @escaping (Date) -> Void) {
        self.shownWeek = shownWeek
        self.onPick = onPick
        _month = State(initialValue: Self.calendar.dateInterval(of: .month, for: shownWeek)?.start ?? shownWeek)
    }

    static var calendar: Calendar { .moodWeeks }

    private var calendar: Calendar { Self.calendar }
    private var today: Date { calendar.startOfDay(for: model.ladderNow()) }
    private var thisMonth: Date { calendar.dateInterval(of: .month, for: today)?.start ?? today }

    var body: some View {
        VStack(spacing: 0) {
            SheetCloseRow(identifier: "journal.calendar.close") { dismiss() }
                .padding(.horizontal, BrandSpace.tight)

            HStack {
                Text(month.formatted(.dateTime.month(.wide).year()))
                    .achooTypography(BrandType.section)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { move(-1) } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(RoundIconButtonStyle())
                    .accessibilityLabel("Earlier month")
                Button { move(1) } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(RoundIconButtonStyle())
                    .accessibilityLabel("Later month")
                    .disabled(month >= thisMonth)
                    .opacity(month >= thisMonth ? 0.35 : 1)
            }
            .padding(.leading, BrandSpace.page)
            .padding(.trailing, BrandSpace.small)

            weekdayLetters
                .padding(.horizontal, BrandSpace.small)
                .padding(.top, BrandSpace.small)

            VStack(spacing: 2) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    weekRow(row)
                }
            }
            .padding(.horizontal, BrandSpace.small)
            .padding(.top, 6)

            Spacer(minLength: 0)
        }
        .padding(.top, BrandSpace.small)
        .frame(maxHeight: .infinity, alignment: .top)
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .gesture(DragGesture(minimumDistance: 40).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
            move(value.translation.width > 0 ? -1 : 1)
        })
        .onAppear { model.log.record("screen_view", ["screen": "journal_calendar"]) }
    }

    private var weekdayLetters: some View {
        HStack(spacing: 0) {
            ForEach(Array(calendar.orderedVeryShortWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .achooTypography(BrandType.footnote)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    /// The month's days in rows of seven, blanks before the 1st and after the last.
    private var rows: [[Date?]] {
        let lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        let count = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        var slots: [Date?] = Array(repeating: nil, count: lead)
            + (0..<count).map { calendar.date(byAdding: .day, value: $0, to: month) }
        while slots.count % 7 != 0 { slots.append(nil) }
        return stride(from: 0, to: slots.count, by: 7).map { Array(slots[$0..<$0 + 7]) }
    }

    private func weekRow(_ row: [Date?]) -> some View {
        let isShown = row.compactMap { $0 }.first.map {
            calendar.isDate($0, equalTo: shownWeek, toGranularity: .weekOfYear)
        } ?? false
        return HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { slot in
                if let day = row[slot] { dayCell(day) } else { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
            }
        }
        .padding(.vertical, 6)
        .background(
            BrandColor.accentWash.opacity(isShown ? 1 : 0),
            in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous)
        )
    }

    private func dayCell(_ day: Date) -> some View {
        let isFuture = day > today
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let mood = model.dose.state.record(on: day)?.mood ?? model.moodEntry(on: day)?.mood
        let taken = model.dose.state.record(on: day)?.takenAt != nil

        return Button {
            Haptics.play(.select)
            onPick(day)
        } label: {
            VStack(spacing: 4) {
                Text(day.formatted(.dateTime.day()))
                    .achooTypography(BrandType.badge)
                    .foregroundStyle(isToday ? BrandColor.onBrand : isFuture ? DS.Colour.inkTertiary : DS.Colour.inkSecondary)
                    .frame(minWidth: 24, minHeight: 22)
                    .background(BrandColor.accent.opacity(isToday ? 1 : 0), in: Capsule())
                Group {
                    if !isFuture, mood != nil || taken {
                        MoodDayCircle(mood: mood, isFuture: false, doseTaken: taken, size: Self.circle)
                            .padding(-4)
                    } else {
                        Color.clear
                    }
                }
                .frame(width: Self.circle, height: Self.circle)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .accessibilityLabel((isToday ? "Today, " : "") + day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(isFuture ? "Upcoming" : mood.flatMap { Mood(rawValue: $0)?.title } ?? "No check-in")
        .accessibilityIdentifier("journal.calendar.day")
    }

    private func move(_ by: Int) {
        guard let next = calendar.date(byAdding: .month, value: by, to: month), next <= thisMonth else { return }
        Haptics.play(.select)
        withAnimation(DS.Motion.springStandard) { month = next }
    }
}
