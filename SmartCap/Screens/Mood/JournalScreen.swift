import AchooDesignSystem
import SwiftUI

/// The Journal tab: one week at a glance. A one-line summary, the mood line
/// over last week's, then each day with its mood, dose and symptoms. The week
/// picker under the bars moves a week at a time (or swipe); tapping its dates opens
/// the calendar, where a day brings the Journal to that day's log.
struct JournalScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset = 0
    /// A day whose log the page should scroll to.
    @State private var scrollTarget: Date?
    @State private var showsCalendar = false
    /// A day picked in the calendar, opened once the sheet has gone.
    @State private var pickedDay: Date?

    private struct Summary {
        var average: Double?
        var previousAverage: Double?
        var checkIns = 0
        var spread = 0
        var taken = 0
        var doseDays = 0
        var symptom: String?
        var symptomDays = 0
        var previousSymptomDays: Int?
    }

    var body: some View {
        let days = model.week(offset: offset)
        let previous = model.week(offset: offset + 1)
        let summary = summarise(days, previous: previous)
        let hasEnough = summary.checkIns >= JournalCopy.minimumCheckIns

        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header(summary, hasEnough: hasEnough)
                        .padding(.horizontal, BrandSpace.page)
                        .padding(.top, BrandSpace.medium)

                    WeekBars(days: days) { date in
                        Haptics.play(.select)
                        scrollTarget = date
                    }
                    .frame(height: 227)
                    .padding(.horizontal, 31)
                    .padding(.top, 52)
                    .id(offset)

                    weekPicker(days)
                        .padding(.horizontal, BrandSpace.small)
                        .padding(.top, BrandSpace.small)

                    logsSheet(days)
                        .padding(.top, BrandSpace.small)
                }
            }
            .onChange(of: scrollTarget) { _, target in
                guard let target else { return }
                scrollTarget = nil
                withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
                    proxy.scrollTo(LogAnchor(date: target), anchor: .top)
                }
            }
        }
        .background(BrandColor.paper)
        .foregroundStyle(DS.Colour.ink)
        .gesture(DragGesture(minimumDistance: 40).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
            move(value.translation.width > 0 ? 1 : -1)
        })
        .sheet(isPresented: $showsCalendar, onDismiss: openPickedDay) {
            JournalCalendarSheet(shownWeek: days.first?.date ?? Date()) { day in
                pickedDay = day
                showsCalendar = false
            }
            .environment(model)
            .presentationDetents([.height(500), .large])
        }
        .onAppear { model.log.record("screen_view", ["screen": "journal"]) }
    }

    /// A log row's scroll target; the bars already use the bare date.
    private struct LogAnchor: Hashable { let date: Date }

    /// Today: the question and today's date. An earlier week names the week;
    /// its dates are in the picker under the bars.
    private func pastHeading() -> Text {
        if offset == 0 {
            return Text("How are you feeling today?\n")
                + Text(DoseFormat.shortDay(model.ladderNow())).foregroundStyle(BrandColor.accent)
        }
        guard let number = weekNumber(model.week(offset: offset)) else { return Text("How that week went") }
        return Text("How ") + Text("week \(number)").foregroundStyle(BrandColor.accent) + Text(" went")
    }

    // MARK: Week picker

    /// "‹  Dec 8 – 14  ›": the arrows move a week, the dates open the calendar.
    private func weekPicker(_ days: [OnboardingModel.WeekDay]) -> some View {
        HStack(spacing: 0) {
            Button { move(1) } label: { Image(systemName: "chevron.left") }
                .buttonStyle(RoundIconButtonStyle())
                .accessibilityLabel("Earlier week")
                .accessibilityIdentifier("journal.week.earlier")
            Spacer(minLength: 0)
            Button {
                Haptics.play(.select)
                showsCalendar = true
            } label: {
                HStack(spacing: BrandSpace.tight) {
                    Image(systemName: "calendar")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(DS.Colour.ink)
                        .accessibilityHidden(true)
                    weekTitle(days, type: BrandType.medium)
                }
                .frame(minWidth: 140, minHeight: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the calendar")
            .accessibilityIdentifier("journal.week.dates")
            Spacer(minLength: 0)
            Button { move(-1) } label: { Image(systemName: "chevron.right") }
                .buttonStyle(RoundIconButtonStyle())
                .accessibilityLabel("Later week")
                .accessibilityIdentifier("journal.week.later")
                .disabled(offset == 0)
                .opacity(offset == 0 ? 0.35 : 1)
        }
    }

    /// "Week 3  Dec 7 – 13": the treatment week in ink, the dates greyed.
    /// Weeks before the start show only the dates.
    private func weekTitle(_ days: [OnboardingModel.WeekDay], type: AchooTypeToken) -> some View {
        let range = rangeText(days)
        let title: Text = if let number = weekNumber(days) {
            Text("Week \(number)").foregroundStyle(DS.Colour.ink)
                + Text("  \(range)").foregroundStyle(DS.Colour.inkTertiary)
        } else {
            Text(range).foregroundStyle(DS.Colour.inkSecondary)
        }
        return title
            .achooTypography(type)
            .lineLimit(1)
            .accessibilityLabel(weekNumber(days).map { "Week \($0), \(range)" } ?? range)
    }

    /// Week 1 is the Monday-to-Sunday week the treatment started in.
    private func weekNumber(_ days: [OnboardingModel.WeekDay]) -> Int? {
        guard let first = days.first?.date,
              let start = model.setup.treatmentStartDate ?? model.setup.setupCompletedAt else { return nil }
        let calendar = JournalCalendarSheet.calendar
        guard let startWeek = calendar.dateInterval(of: .weekOfYear, for: start)?.start,
              let shownWeek = calendar.dateInterval(of: .weekOfYear, for: first)?.start else { return nil }
        let weeks = calendar.dateComponents([.weekOfYear], from: startWeek, to: shownWeek).weekOfYear ?? 0
        return weeks >= 0 ? weeks + 1 : nil
    }

    /// The calendar's day: the Journal moves to its week and scrolls to its log.
    private func openPickedDay() {
        guard let day = pickedDay else { return }
        pickedDay = nil
        let calendar = JournalCalendarSheet.calendar
        if let picked = calendar.dateInterval(of: .weekOfYear, for: day)?.start,
           let current = calendar.dateInterval(of: .weekOfYear, for: model.ladderNow())?.start {
            offset = max(calendar.dateComponents([.weekOfYear], from: picked, to: current).weekOfYear ?? 0, 0)
        }
        model.log.record("journal_calendar_pick", ["weeks_back": String(offset)])
        // Once the week's logs have drawn.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            scrollTarget = day
        }
    }

    // MARK: Summary

    private func header(_ summary: Summary, hasEnough: Bool) -> some View {
        let word = hasEnough
            ? JournalCopy.headline(average: summary.average ?? 3, previous: summary.previousAverage, spread: summary.spread)
            : JournalCopy.tooFewHeadline
        // "Lighter", "Steady"…; too few check-ins get their own words, not "Taking".
        let label = hasEnough
            ? (word.split(separator: " ").first.map(String.init) ?? word).replacingOccurrences(of: ".", with: "").capitalized
            : JournalCopy.tooFewLabel

        return VStack(alignment: .leading, spacing: 20) {
            pastHeading()
                .achooTypography(BrandType.hero)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("journal.headline")

            HStack(spacing: 9) {
                MoodFaceView(value: summary.average ?? 3, size: 22)
                    .frame(width: 30, height: 30)
                    .background(BrandColor.moodGoodFace, in: Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text(offset == 0 ? "This Week" : "That Week").achooTypography(BrandType.footnote).foregroundStyle(DS.Colour.inkSecondary)
                    Text(label).achooTypography(BrandType.strong)
                }
            }
            .padding(.leading, 10)
            .padding(.trailing, BrandSpace.small)
            .frame(height: 53)
            .background(BrandColor.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityValue(hasEnough ? detailLine(summary) : JournalCopy.tooFewBody)
        }
    }

    /// "Nausea is easing · 6 of 7 doses"
    private func detailLine(_ summary: Summary) -> String {
        let symptom = JournalCopy.symptomLine(
            name: summary.symptom, days: summary.symptomDays, previousDays: summary.previousSymptomDays
        )
        let doses = summary.doseDays > 0 ? "\(summary.taken) of \(summary.doseDays) doses" : nil
        let checkIns = "\(summary.checkIns) \(summary.checkIns == 1 ? "check-in" : "check-ins")"
        return [symptom, doses, summary.checkIns < JournalCopy.minimumCheckIns ? checkIns : nil]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private func summarise(_ days: [OnboardingModel.WeekDay], previous: [OnboardingModel.WeekDay]) -> Summary {
        func average(_ days: [OnboardingModel.WeekDay]) -> Double? {
            let moods = days.filter { !$0.isFuture }.compactMap { $0.entry?.mood }
            return moods.isEmpty ? nil : Double(moods.reduce(0, +)) / Double(moods.count)
        }
        func symptomDays(_ days: [OnboardingModel.WeekDay]) -> [String: Int] {
            var counts: [String: Int] = [:]
            for day in days where !day.isFuture {
                for name in (day.entry?.sideEffects ?? [:]).keys { counts[name, default: 0] += 1 }
            }
            return counts
        }

        let past = days.filter { !$0.isFuture }
        let moods = past.compactMap { $0.entry?.mood }
        var summary = Summary()
        summary.average = average(days)
        summary.checkIns = moods.count
        summary.spread = (moods.max() ?? 0) - (moods.min() ?? 0)
        let recorded = past.filter { $0.record != nil }
        summary.doseDays = recorded.count
        summary.taken = recorded.filter { $0.record?.takenAt != nil }.count

        let previousMoods = previous.compactMap { $0.entry?.mood }
        if previousMoods.count >= JournalCopy.minimumCheckIns { summary.previousAverage = average(previous) }

        let counts = symptomDays(days)
        let before = symptomDays(previous)
        let hasPrevious = !previousMoods.isEmpty
        // The symptom to talk about: this week's most noticed, or last week's if it has gone.
        if let top = counts.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }) {
            summary.symptom = top.key
            summary.symptomDays = top.value
            summary.previousSymptomDays = hasPrevious ? before[top.key] ?? 0 : nil
        } else if hasPrevious {
            summary.previousSymptomDays = before.values.max() ?? 0
        }
        return summary
    }

    // MARK: Chart

    private func chart(
        _ days: [OnboardingModel.WeekDay], previous: [OnboardingModel.WeekDay], average: Double?
    ) -> some View {
        let hasPrevious = previous.contains { $0.entry != nil }
        return VStack(alignment: .leading, spacing: BrandSpace.small) {
            JournalChart(
                current: days.map { $0.isFuture ? nil : $0.entry?.mood },
                previous: previous.map { $0.entry?.mood },
                average: average
            )
            .frame(height: 120)
            .id(offset)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Mood through the week")

            HStack(spacing: 0) {
                ForEach(days) { day in
                    Text(day.date.formatted(.dateTime.weekday(.narrow)))
                        .achooTypography(day.isToday ? BrandType.strong : BrandType.metadata)
                        .foregroundStyle(day.isToday ? DS.Colour.ink : DS.Colour.inkTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)

            HStack(spacing: BrandSpace.medium) {
                legend("This week", colour: BrandColor.accent)
                if hasPrevious { legend("Previous week", colour: BrandColor.unvisited) }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, BrandSpace.micro)
        }
    }

    private func legend(_ title: String, colour: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(colour).frame(width: 8, height: 8)
            Text(offset == 0 || title != "This week" ? title : "That week").captionStyle()
        }
        .accessibilityHidden(true)
    }

    // MARK: Logs

    private func logsSheet(_ days: [OnboardingModel.WeekDay]) -> some View {
        let shown = Array(days.filter { !$0.isFuture }.reversed())
        return VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(BrandColor.unvisited).frame(width: 49, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
                .padding(.bottom, 28)
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, day in
                LogRow(
                    day: day,
                    canAdd: day.entry == nil && (day.isToday || model.canAddCheckIn(for: day.date)),
                    isLast: index == shown.count - 1,
                    next: shown.indices.contains(index + 1) ? shown[index + 1] : nil,
                    open: { model.openCheckIn(for: day.date, source: "journal_edit") },
                    add: { model.openCheckIn(for: day.date, source: day.isToday ? "journal" : "journal_add") }
                )
                .id(LogAnchor(date: day.date))
            }
        }
        .padding(.bottom, BrandSpace.page)
        .frame(maxWidth: .infinity, minHeight: 520, alignment: .top)
        .background(BrandColor.logsSheet, in: UnevenRoundedRectangle(topLeadingRadius: BrandRadius.sheet, topTrailingRadius: BrandRadius.sheet, style: .continuous))
        .shadow(color: AchooTokens.Depth.sheet.color, radius: AchooTokens.Depth.sheet.radius, y: AchooTokens.Depth.sheet.y)
    }

    private func move(_ by: Int) {
        let next = max(offset + by, 0)
        guard next != offset else { return }
        Haptics.play(.select)
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) { offset = next }
    }

    /// "Dec 8 – 14"
    private func rangeText(_ days: [OnboardingModel.WeekDay]) -> String {
        guard let first = days.first?.date, let last = days.last?.date else { return "" }
        let sameMonth = Calendar.current.isDate(first, equalTo: last, toGranularity: .month)
        let start = first.formatted(.dateTime.month(.abbreviated).day())
        let end = sameMonth ? last.formatted(.dateTime.day()) : last.formatted(.dateTime.month(.abbreviated).day())
        return "\(start) – \(end)"
    }
}

/// This week's mood line in the accent, over last week's in grey, with a
/// dashed line at the week's average. Days with no check-in leave a gap.
private struct JournalChart: View {
    let current: [Int?]
    let previous: [Int?]
    let average: Double?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let inset: CGFloat = size.width / 14
            let step = (size.width - inset * 2) / 6
            let y: (Double) -> CGFloat = { size.height * (1 - CGFloat($0 - 1) / 4) }

            ZStack {
                Rectangle().fill(DS.Colour.line).frame(height: 1).position(x: size.width / 2, y: size.height)

                if let average {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: y(average)))
                        path.addLine(to: CGPoint(x: size.width, y: y(average)))
                    }
                    .stroke(DS.Colour.inkTertiary, style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                }

                line(previous, inset: inset, step: step, y: y)
                    .stroke(BrandColor.unvisited, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

                line(current, inset: inset, step: step, y: y)
                    .trim(from: 0, to: progress)
                    .stroke(BrandColor.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

                ForEach(Array(current.enumerated()), id: \.offset) { index, value in
                    if let value {
                        Circle().fill(BrandColor.accent).frame(width: 8, height: 8)
                            .position(x: inset + CGFloat(index) * step, y: y(Double(value)))
                            .opacity(progress > 0.05 ? 1 : 0)
                    }
                }
            }
        }
        .onAppear {
            if reduceMotion { progress = 1 } else {
                withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: DS.Motion.seconds(0.4))) { progress = 1 }
            }
        }
    }

    private func line(_ values: [Int?], inset: CGFloat, step: CGFloat, y: (Double) -> CGFloat) -> Path {
        Path { path in
            var isDrawing = false
            for (index, value) in values.enumerated() {
                guard let value else {
                    isDrawing = false
                    continue
                }
                let point = CGPoint(x: inset + CGFloat(index) * step, y: y(Double(value)))
                if isDrawing { path.addLine(to: point) } else { path.move(to: point) }
                isDrawing = true
            }
        }
    }
}

/// A straight vertical line the height of its frame.
struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY + 4))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - 4))
        return path
    }
}
