import AchooDesignSystem
import SwiftUI

/// Every month of moods in one scroll, opened from the face on Home's day
/// card. Logged days show their face on purple, days without a check-in are a
/// light purple circle, days still to come are a grey number. The picked day's
/// log sits in a sheet at the bottom.
struct MoodCalendarScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var selected: Date
    @State private var openDay: Date?
    @State private var width: CGFloat = 0
    /// The day's log: floating at the bottom, pulled up to full width, or closed.
    @State private var showsLog = true
    @State private var logExpanded = false
    @State private var logHeight: CGFloat = 0

    private static let circle: CGFloat = 34
    private static let inset = BrandSpace.small

    init(start: Date) {
        _selected = State(initialValue: Self.calendar.startOfDay(for: start))
    }

    /// Sunday first, like the week strip on Home.
    private static var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1
        return calendar
    }

    private var calendar: Calendar { Self.calendar }
    private var today: Date { calendar.startOfDay(for: Date()) }
    private var column: CGFloat { max(width - Self.inset * 2, 0) / 7 }

    private func monthStart(_ date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date
    }

    private func weekStart(_ date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
    }

    /// The first day the app has anything for; earlier days are plain numbers.
    private var firstDay: Date {
        let dates = model.dose.state.history.map(\.date) + model.moodEntries.map(\.date)
            + [model.setup.setupCompletedAt ?? today]
        return calendar.startOfDay(for: dates.min() ?? today)
    }

    /// From the first month with data (at least two months back, so there is
    /// something to scroll) through next month.
    private var months: [Date] {
        let thisMonth = monthStart(today)
        let floor = calendar.date(byAdding: .month, value: -2, to: thisMonth) ?? thisMonth
        var month = min(monthStart(firstDay), floor)
        let last = calendar.date(byAdding: .month, value: 1, to: thisMonth) ?? thisMonth
        var result: [Date] = []
        while month <= last {
            result.append(month)
            guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
            month = next
        }
        return result
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(months, id: \.self) { monthBlock($0) }
                }
                .padding(.horizontal, Self.inset)
                .padding(.bottom, showsLog ? logHeight + BrandSpace.page : BrandSpace.page)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .background(BrandColor.paper)
            .foregroundStyle(DS.Colour.ink)
            .safeAreaInset(edge: .top, spacing: 0) { topBar(proxy) }
            .overlay {
                if showsLog {
                    FloatingSheet(expanded: $logExpanded, height: $logHeight, onClose: closeLog) {
                        logContent
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .onAppear {
                model.log.record("screen_view", ["screen": "mood_calendar"])
                proxy.scrollTo(weekStart(selected), anchor: .center)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .navigationDestination(item: $openDay) { DayDetailScreen(start: $0) }
    }

    // MARK: Top bar

    private func topBar(_ proxy: ScrollViewProxy) -> some View {
        VStack(spacing: BrandSpace.small) {
            ZStack {
                Text("Mood")
                    .achooTypography(BrandType.medium)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    BackCircle { dismiss() }
                        .accessibilityIdentifier("pushed.back")
                    Spacer()
                    Button("Today") {
                        Haptics.play(.select)
                        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
                            selected = today
                            proxy.scrollTo(weekStart(today), anchor: .center)
                        }
                    }
                    .achooTypography(BrandType.medium)
                    .foregroundStyle(DS.Colour.ink)
                    .padding(.horizontal, BrandSpace.medium)
                    .frame(height: 36)
                    .background(BrandColor.unvisited, in: Capsule())
                    .frame(minHeight: BrandSize.touch)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
                }
            }
            .frame(height: BrandSize.touch)
            .padding(.horizontal, BrandSpace.tight)

            weekdayLetters
                .padding(.horizontal, Self.inset)
                .padding(.bottom, 6)
        }
        .background(BrandColor.paper)
        .overlay(alignment: .bottom) { hairline }
    }

    private var weekdayLetters: some View {
        HStack(spacing: 0) {
            ForEach(Array(calendar.veryShortWeekdaySymbols.enumerated()), id: \.offset) { _, letter in
                Text(letter)
                    .achooTypography(BrandType.footnote)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private var hairline: some View {
        Rectangle().fill(DS.Colour.line).frame(height: 1)
    }

    // MARK: Months

    /// The month's name sits over the column of the 1st, like a calendar page.
    private func monthBlock(_ month: Date) -> some View {
        let lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        let days = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        let slots: [Date?] = Array(repeating: nil, count: lead)
            + (0..<days).map { calendar.date(byAdding: .day, value: $0, to: month) }
        let rows = stride(from: 0, to: slots.count, by: 7).map { Array(slots[$0..<min($0 + 7, slots.count)]) }
        let offset = CGFloat(lead) * column

        return VStack(alignment: .leading, spacing: 0) {
            Text(month.formatted(.dateTime.month(.abbreviated)))
                .achooTypography(BrandType.section)
                .foregroundStyle(calendar.isDate(month, equalTo: today, toGranularity: .month) ? BrandColor.accent : DS.Colour.ink)
                .padding(.leading, offset + 8)
                .padding(.top, 28)
                .padding(.bottom, 6)
                .accessibilityLabel(month.formatted(.dateTime.month(.wide).year()))
                .accessibilityAddTraits(.isHeader)

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                VStack(spacing: 0) {
                    hairline.padding(.leading, index == 0 ? offset : 0)
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { slot in
                            if slot < row.count, let day = row[slot] {
                                dayCell(day)
                            } else {
                                Color.clear.frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .padding(.vertical, 10)
                }
                .id(row.compactMap { $0 }.first.map(weekStart))
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let isFuture = day > today
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let isBeforeStart = day < firstDay
        let mood = mood(on: day)
        let isSelected = calendar.isDate(day, inSameDayAs: selected)
        let isQuiet = isFuture || isBeforeStart

        return Button {
            Haptics.play(.select)
            withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
                selected = day
                showsLog = true
            }
        } label: {
            VStack(spacing: 6) {
                Text(day.formatted(.dateTime.day()))
                    .achooTypography(BrandType.badge)
                    .foregroundStyle(isToday ? BrandColor.onBrand : isQuiet ? DS.Colour.inkTertiary : DS.Colour.inkSecondary)
                    .frame(minWidth: 24, minHeight: 22)
                    .background(BrandColor.accent.opacity(isToday ? 1 : 0), in: Capsule())

                Group {
                    if isQuiet {
                        Color.clear
                    } else if let mood {
                        MoodDayCircle(
                            mood: mood, isFuture: false,
                            doseTaken: model.dose.state.record(on: day)?.takenAt != nil,
                            isSelected: isSelected, size: Self.circle
                        )
                            .padding(-4)
                    } else {
                        Circle()
                            .fill(BrandColor.accentWash)
                            .overlay {
                                Circle()
                                    .strokeBorder(BrandColor.accentDeep, lineWidth: 2)
                                    .padding(-4)
                                    .opacity(isSelected ? 1 : 0)
                            }
                    }
                }
                .frame(width: Self.circle, height: Self.circle)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isQuiet)
        .accessibilityLabel((isToday ? "Today, " : "") + day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(isFuture ? "Upcoming" : mood.flatMap { Mood(rawValue: $0)?.title } ?? "No check-in")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func mood(on day: Date) -> Int? {
        model.dose.state.record(on: day)?.mood ?? model.moodEntry(on: day)?.mood
    }

    // MARK: Day log

    private var logContent: some View {
        DayLogContent(day: selected, expanded: logExpanded, source: "calendar") { openDay = $0 }
    }

    private func closeLog() {
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
            logExpanded = false
            showsLog = false
        }
    }
}

/// One day's log, for the floating sheet on Home and in the calendar. Pulled
/// up, the rest of that week's logs follow.
struct DayLogContent: View {
    @Environment(OnboardingModel.self) private var model
    let day: Date
    let expanded: Bool
    /// Where a check-in started from, for the log.
    let source: String
    let open: (Date) -> Void

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 1
        return calendar
    }

    private var today: Date { calendar.startOfDay(for: Date()) }

    private var firstDay: Date {
        let dates = model.dose.state.history.map(\.date) + model.moodEntries.map(\.date)
            + [model.setup.setupCompletedAt ?? today]
        return calendar.startOfDay(for: dates.min() ?? today)
    }

    private func weekDay(_ date: Date) -> OnboardingModel.WeekDay {
        OnboardingModel.WeekDay(
            date: date,
            entry: model.moodEntry(on: date),
            record: model.dose.state.record(on: date),
            isToday: calendar.isDate(date, inSameDayAs: today),
            isFuture: date > today
        )
    }

    private func row(_ day: OnboardingModel.WeekDay, isLast: Bool) -> some View {
        LogRow(
            day: day,
            canAdd: day.entry == nil && (day.isToday || model.canAddCheckIn(for: day.date)),
            isLast: isLast,
            open: { open(day.date) },
            add: { model.openCheckIn(for: day.date, source: source) }
        )
    }

    var body: some View {
        let start = calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? day
        let others = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
            .filter { !calendar.isDate($0, inSameDayAs: day) && $0 <= today && $0 >= firstDay }
            .reversed()
            .map(weekDay)

        VStack(alignment: .leading, spacing: 0) {
            row(weekDay(day), isLast: true)
                .id(day)
                .transition(.opacity)

            if expanded, !others.isEmpty {
                Text("Same week")
                    .achooTypography(BrandType.section)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, BrandSpace.page)
                    .padding(.leading, BrandSpace.medium)
                    .padding(.bottom, BrandSpace.medium)
                ForEach(Array(others.enumerated()), id: \.element.id) { index, day in
                    row(day, isLast: index == others.count - 1)
                }
            }
        }
        .animation(DS.Motion.fadeQuick, value: day)
    }
}

/// A sheet like the one in Maps: it floats with margins and round corners
/// while low, and fills the width (square at the bottom) when pulled up. Drag
/// the handle up or down; the ✕ closes it.
struct FloatingSheet<Content: View>: View {
    @Binding var expanded: Bool
    /// The floating height, so the page behind can scroll clear of it.
    @Binding var height: CGFloat
    let onClose: () -> Void
    /// When set, a calendar button beside the ✕ opens the full calendar.
    var onCalendar: (() -> Void)?
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag: CGFloat = 0

    private static var margin: CGFloat { 10 }
    private static var radius: CGFloat { 34 }
    private static var topGap: CGFloat { 12 }

    var body: some View {
        GeometryReader { proxy in
            let bottom = proxy.safeAreaInsets.bottom
            let shape = UnevenRoundedRectangle(
                topLeadingRadius: Self.radius,
                bottomLeadingRadius: expanded ? 0 : Self.radius,
                bottomTrailingRadius: expanded ? 0 : Self.radius,
                topTrailingRadius: Self.radius,
                style: .continuous
            )

            ZStack(alignment: .bottom) {
                // Pulled up, the calendar behind dims; a tap there drops the sheet back.
                Color.black.opacity(expanded ? 0.18 : 0)
                    .ignoresSafeArea()
                    .allowsHitTesting(expanded)
                    .onTapGesture { set(expanded: false) }

                VStack(spacing: 0) {
                    header
                        .contentShape(Rectangle())
                        .gesture(dragGesture)
                    if expanded {
                        ScrollView { content().padding(.bottom, bottom + BrandSpace.page) }
                            .scrollBounceBehavior(.basedOnSize)
                    } else {
                        content()
                            .padding(.bottom, BrandSpace.small)
                            .contentShape(Rectangle())
                            .gesture(dragGesture)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: expanded ? proxy.size.height + bottom - Self.topGap : nil, alignment: .top)
                .background {
                    shape
                        .fill(BrandColor.logsSheet)
                        .shadow(color: AchooTokens.Depth.sheet.color, radius: AchooTokens.Depth.sheet.radius, y: AchooTokens.Depth.sheet.y)
                }
                .clipShape(shape)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { value in
                    if !expanded { height = value + Self.margin * 2 }
                }
                .padding(.horizontal, expanded ? 0 : Self.margin)
                .padding(.bottom, expanded ? -bottom : Self.margin)
                .offset(y: offset)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }

    /// Down follows the finger; up gives a little, then the sheet snaps open.
    private var offset: CGFloat {
        drag > 0 ? drag : (expanded ? 0 : drag * 0.25)
    }

    private var header: some View {
        VStack(spacing: 0) {
            Capsule().fill(BrandColor.unvisited).frame(width: 40, height: 5)
                .padding(.top, 8)
                .accessibilityHidden(true)
            HStack {
                Text("Daily log")
                    .achooTypography(BrandType.section)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let onCalendar {
                    Button(action: onCalendar) {
                        Image(systemName: "calendar")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(BrandColor.accentDeep)
                            .frame(width: 30, height: 30)
                            .background(BrandColor.accentWash, in: Circle())
                            .frame(width: BrandSize.touch, height: BrandSize.touch)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open mood calendar")
                }
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DS.Colour.inkSecondary)
                        .frame(width: 30, height: 30)
                        .background(BrandColor.unvisited, in: Circle())
                        .frame(width: BrandSize.touch, height: BrandSize.touch)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close day log")
            }
            .padding(.leading, BrandSpace.medium)
            .padding(.trailing, 6)
            .padding(.bottom, 4)
        }
        .accessibilityAction(named: expanded ? "Make smaller" : "Expand") { set(expanded: !expanded) }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($drag) { value, state, _ in state = value.translation.height }
            .onEnded { value in
                let dy = value.predictedEndTranslation.height
                if dy < -60 {
                    set(expanded: true)
                } else if dy > 80 {
                    if expanded { set(expanded: false) } else { onClose() }
                }
            }
    }

    private func set(expanded value: Bool) {
        guard value != expanded else { return }
        Haptics.play(.select)
        withAnimation(reduceMotion ? DS.Motion.crossfade : .spring(response: 0.42, dampingFraction: 0.86)) {
            expanded = value
        }
    }
}
