import AchooDesignSystem
import SwiftUI

/// The mood line for a run of days. Days with no check-in leave a gap.
struct MoodLineChart: View {
    /// One value per day, `nil` where there was no check-in.
    let values: [Int?]
    var todayIndex: Int?
    var selected: Int?
    var onSelect: ((Int) -> Void)?
    var drawDuration = 0.6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let step = values.count > 1 ? size.width / CGFloat(values.count - 1) : 0
            let point: (Int, Int) -> CGPoint = { index, value in
                CGPoint(x: CGFloat(index) * step, y: size.height * (1 - CGFloat(value - 1) / 4))
            }

            ZStack {
                // Five faint levels.
                ForEach(0..<5, id: \.self) { level in
                    Rectangle().fill(DS.Colour.line.opacity(0.6)).frame(height: 1)
                        .position(x: size.width / 2, y: size.height * CGFloat(level) / 4)
                }
                if let todayIndex, values.indices.contains(todayIndex) {
                    Path { path in
                        path.move(to: CGPoint(x: CGFloat(todayIndex) * step, y: 0))
                        path.addLine(to: CGPoint(x: CGFloat(todayIndex) * step, y: size.height))
                    }
                    .stroke(DS.Colour.inkTertiary, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                }
                if values.allSatisfy({ $0 == nil }) {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: size.height / 2))
                        path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                    }
                    .stroke(DS.Colour.inkTertiary, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                } else {
                    Path { path in
                        var isDrawing = false
                        for (index, value) in values.enumerated() {
                            guard let value else {
                                isDrawing = false
                                continue
                            }
                            if isDrawing { path.addLine(to: point(index, value)) } else { path.move(to: point(index, value)) }
                            isDrawing = true
                        }
                    }
                    .trim(from: 0, to: progress)
                    .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                    ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                        if let value {
                            let isSelected = selected == index
                            Circle()
                                .fill(DS.Colour.ink)
                                .frame(width: isSelected ? 14 : 10, height: isSelected ? 14 : 10)
                                .frame(width: BrandSize.touch, height: BrandSize.touch)
                                .contentShape(Rectangle())
                                .onTapGesture { onSelect?(index) }
                                .position(point(index, value))
                                .opacity(progress > 0.05 ? 1 : 0)
                                .accessibilityHidden(onSelect == nil)
                                .accessibilityLabel("Day \(index + 1), \(MoodWords.mood[value - 1])")
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                }
            }
        }
        .animation(DS.Motion.springSnappy, value: selected)
        .onAppear {
            if reduceMotion {
                progress = 1
            } else {
                withAnimation(.easeOut(duration: DS.Motion.seconds(drawDuration))) { progress = 1 }
            }
        }
    }
}

/// The three treatment stages, filled up to today.
struct StageBar: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let week = model.treatmentWeek()
        let phase = model.treatmentPhase()
        // Starting is weeks 0–2, Adjusting 3–5, Steady from 6: three weeks each on the bar.
        let fills: [CGFloat] = (0..<3).map { index in
            min(max(CGFloat(week + 1) / 3 - CGFloat(index), 0), 1)
        }

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("Week \(week) · \(phase.rawValue.capitalized)")
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.ink)
                if model.doseRecentlyChanged {
                    Text("· Dose changed").captionStyle()
                }
            }
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { index in
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(DS.Colour.line)
                            Rectangle().fill(DS.Colour.ink).frame(width: proxy.size.width * fills[index])
                        }
                    }
                    .frame(height: 6)
                }
            }
            HStack {
                Text("Starting").captionStyle().frame(maxWidth: .infinity, alignment: .leading)
                Text("Adjusting").captionStyle().frame(maxWidth: .infinity, alignment: .leading)
                Text("Steady").captionStyle().frame(maxWidth: .infinity, alignment: .leading)
            }
            Text(EducationCopy.stageLine(phase)).secondaryStyle().fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// "Your week so far": the mood line, the treatment stage, the week at a
/// glance, and every day with what happened on it.
struct WeekSoFarScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset = 0
    @State private var selected: Int?
    @State private var openDay: Date?

    var body: some View {
        let days = model.week(offset: offset)
        let past = days.filter { !$0.isFuture }
        let checkIns = past.filter { $0.entry != nil }.count
        let missed = past.filter { $0.record?.missed == true }.count
        let isEmpty = checkIns == 0 && past.allSatisfy { $0.record == nil }

        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.medium) {
                VStack(alignment: .leading, spacing: 4) {
                    AchooText("Your week so far", BrandType.hero, color: DS.Colour.ink)
                        .accessibilityAddTraits(.isHeader)
                    HStack {
                        Text(rangeText(days)).secondaryStyle()
                        Spacer()
                        Button { move(1) } label: { Image(systemName: "chevron.left") }
                            .buttonStyle(RoundIconButtonStyle())
                            .accessibilityLabel("Earlier week")
                        Button { move(-1) } label: { Image(systemName: "chevron.right") }
                            .buttonStyle(RoundIconButtonStyle())
                            .accessibilityLabel("Later week")
                            .disabled(offset == 0)
                            .opacity(offset == 0 ? 0.35 : 1)
                    }
                }

                VStack(alignment: .leading, spacing: BrandSpace.small) {
                    ZStack(alignment: .top) {
                        MoodLineChart(
                            values: days.map { $0.isFuture ? nil : $0.entry?.mood },
                            todayIndex: days.firstIndex { $0.isToday },
                            selected: selected,
                            onSelect: { index in
                                if selected == index { openDay = days[index].date } else { selected = index }
                            }
                        )
                        .frame(height: 110)
                        .padding(.horizontal, 8)
                        .padding(.top, 22)
                        .id(offset)

                        if let selected, days.indices.contains(selected), let entry = days[selected].entry {
                            Text("\(days[selected].date.formatted(.dateTime.weekday(.abbreviated))) · \(MoodWords.mood[entry.mood - 1])")
                                .achooTypography(BrandType.metadata)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(BrandColor.quiet, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                        } else if isEmpty {
                            Text("Your week will fill in as you check in").secondaryStyle()
                        }
                    }
                    HStack(spacing: 0) {
                        ForEach(days) { day in
                            Text(day.date.formatted(.dateTime.weekday(.narrow)))
                                .captionStyle()
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                    Rectangle().fill(DS.Colour.line).frame(height: 1)
                    StageBar()
                }
                .cardSurface()

                HStack(spacing: 0) {
                    glance("\(checkIns) of 7", "Check-ins")
                    Rectangle().fill(DS.Colour.line).frame(width: 1, height: 48)
                    glance("\(missed)", missed == 0 && !isEmpty ? "Every dose taken" : "Doses missed")
                }
                .cardSurface(padding: 16)

                if isEmpty, offset == 0 {
                    PrimaryButton("Check in now") { model.openCheckIn(source: "week") }
                } else {
                    GroupedCard {
                        ForEach(past) { day in
                            dayRow(day, isLast: day.id == past.last?.id)
                        }
                    }
                }

                let milestones = model.milestoneRows()
                if !milestones.isEmpty {
                    AchooText("Milestones", BrandType.section, color: DS.Colour.ink)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, BrandSpace.small)
                    GroupedCard {
                        ForEach(milestones, id: \.milestone) { row in
                            GroupedRow(
                                title: row.milestone.short,
                                value: row.date.formatted(.dateTime.month(.wide).day()),
                                showsDivider: row.milestone != milestones.last?.milestone
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 32)
        }
        .background { AchooBackdrop(.workflow) }
        .foregroundStyle(DS.Colour.ink)
        .gesture(DragGesture(minimumDistance: 40).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
            move(value.translation.width > 0 ? 1 : -1)
        })
        .navigationDestination(item: $openDay) { DayDetailScreen(start: $0) }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.log.record("screen_view", ["screen": "weekSoFar"]) }
    }

    private func move(_ by: Int) {
        let next = max(offset + by, 0)
        guard next != offset else { return }
        Haptics.play(.select)
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
            offset = next
            selected = nil
        }
    }

    /// "Dec 14 – 20"
    private func rangeText(_ days: [OnboardingModel.WeekDay]) -> String {
        guard let first = days.first?.date, let last = days.last?.date else { return "" }
        let sameMonth = Calendar.current.isDate(first, equalTo: last, toGranularity: .month)
        let start = first.formatted(.dateTime.month(.abbreviated).day())
        let end = sameMonth ? last.formatted(.dateTime.day()) : last.formatted(.dateTime.month(.abbreviated).day())
        return "\(start) – \(end)"
    }

    private func glance(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 34, weight: .semibold).monospacedDigit())
                .contentTransition(.numericText())
            Text(label).secondaryStyle()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func dayRow(_ day: OnboardingModel.WeekDay, isLast: Bool) -> some View {
        let name = day.isToday ? "Today" : day.date.formatted(.dateTime.weekday(.wide))
        let missedDose = day.record?.missed == true
        let dose = day.record?.takenAt.map { "taken \(DoseFormat.time($0))" } ?? (missedDose ? "dose missed" : nil)

        return HStack(spacing: BrandSpace.small) {
            ZStack(alignment: .bottomTrailing) {
                if let entry = day.entry {
                    MoodFaceView(value: Double(entry.mood), size: 28)
                } else if day.isToday {
                    Circle().strokeBorder(DS.Colour.ink, lineWidth: 1.5).frame(width: 28, height: 28)
                } else {
                    MoodFaceView(value: 3, size: 28, isDashed: true)
                }
                if missedDose {
                    Image(systemName: "circle.slash")
                        .font(.system(size: 11))
                        .background(DS.Colour.card, in: Circle())
                        .offset(x: 5, y: 4)
                        .accessibilityHidden(true)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(name).achooTypography(BrandType.fieldValue)
                Text(subtitle(day, dose: dose)).secondaryStyle()
            }
            Spacer(minLength: 4)
            if day.entry != nil {
                Image(systemName: "chevron.right").foregroundStyle(DS.Colour.inkTertiary).accessibilityHidden(true)
            } else if day.isToday {
                Button("Check in") { model.openCheckIn(for: day.date, source: "week") }
                    .buttonStyle(CapsuleChoiceStyle(isFilled: true))
            } else if model.canAddCheckIn(for: day.date) {
                Button("Add") { model.openCheckIn(for: day.date, source: "week_add") }
                    .buttonStyle(CapsuleChoiceStyle(isFilled: false))
                    .accessibilityLabel("Add a check-in for \(name)")
            }
        }
        .padding(.horizontal, BrandSpace.medium)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .onTapGesture { openDay = day.date }
        .overlay(alignment: .bottom) {
            if !isLast { Rectangle().fill(DS.Colour.line).frame(height: 1).padding(.leading, BrandSpace.medium) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private func subtitle(_ day: OnboardingModel.WeekDay, dose: String?) -> String {
        if let entry = day.entry {
            let parts = [MoodWords.mood[entry.mood - 1], dose, entry.addedLater ? "added later" : nil].compactMap { $0 }
            return parts.joined(separator: " · ")
        }
        let base = day.isToday ? "Not checked in yet" : "No check-in"
        return [base, dose].compactMap { $0 }.joined(separator: " · ")
    }
}

/// One day: the face, the sliders as they were answered, and what was noted.
/// Swipe sideways to move between days.
struct DayDetailScreen: View {
    @Environment(OnboardingModel.self) private var model
    let start: Date
    @State private var day: Date?
    @State private var toast: String?
    @State private var showsHelp = false

    private var days: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: model.ladderNow())
        return (0..<28).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    var body: some View {
        // Stacked cards: the days either side peek in, smaller and fainter.
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(days, id: \.self) { date in
                    page(date)
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                            content
                                .scaleEffect(phase.isIdentity ? 1 : 0.96)
                                .opacity(phase.isIdentity ? 1 : 0.5)
                        }
                        .id(date)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 8, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $day)
        .onAppear { if day == nil { day = Calendar.current.startOfDay(for: start) } }
        .background { AchooBackdrop(.workflow) }
        .foregroundStyle(DS.Colour.ink)
        .toast($toast)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showsHelp) {
            CheckInScreen(source: "day_detail", startsAtHelp: true).environment(model)
        }
        .onChange(of: model.checkInRequest) { old, new in
            // Back from editing: say so.
            if old != nil, new == nil, !model.checkInSkipped { toast = "Updated" }
            model.checkInSkipped = false
        }
    }

    private func page(_ date: Date) -> some View {
        let entry = model.moodEntry(on: date)
        let record = model.dose.state.record(on: date)

        return ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.medium) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        AchooText(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()),
                                  BrandType.hero, color: DS.Colour.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text(entry == nil ? "No check-in this day" : (entry?.addedLater == true ? "Added later" : "Checked in"))
                            .secondaryStyle()
                    }
                    Spacer(minLength: 8)
                    if let takenAt = record?.takenAt {
                        TagChip(title: "Dose taken \(DoseFormat.time(takenAt))")
                    } else if record?.missed == true {
                        TagChip(title: "Dose missed")
                    }
                }

                VStack(spacing: BrandSpace.small) {
                    if let entry {
                        MoodFaceView(value: Double(entry.mood), size: 96)
                        Text(MoodWords.mood[entry.mood - 1]).achooTypography(BrandType.fieldValue)
                        Button("Edit") { model.openCheckIn(for: date, source: "day_edit") }
                            .buttonStyle(CapsuleChoiceStyle(isFilled: false))
                    } else {
                        MoodFaceView(value: 3, size: 96, isDashed: true)
                        if model.canAddCheckIn(for: date) {
                            Button("Add check-in") { model.openCheckIn(for: date, source: "day_add") }
                                .buttonStyle(CapsuleChoiceStyle(isFilled: true))
                        }
                    }
                }
                .frame(maxWidth: .infinity)

                if let entry {
                    if entry.tier == .needsHelpNow {
                        Button { showsHelp = true } label: {
                            HStack {
                                Text("Need to talk to someone? Get support now").achooTypography(BrandType.fieldValue)
                                Spacer()
                                Image(systemName: "arrow.right").accessibilityHidden(true)
                            }
                            .foregroundStyle(DS.Colour.ink)
                            .cardSurface(padding: 16)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }

                    let third = MoodWords.third(entry.thirdKind)
                    VStack(spacing: BrandSpace.medium) {
                        readOnly("Sleep", entry.sleep, MoodWords.sleep)
                        readOnly("Energy", entry.energy, MoodWords.energy)
                        readOnly(third.title, entry.thirdValue, third.words)
                    }
                    .cardSurface()

                    if !entry.contributors.isEmpty || !entry.sideEffects.isEmpty || entry.note != nil {
                        AchooText("Symptoms", BrandType.section, color: DS.Colour.ink)
                            .accessibilityAddTraits(.isHeader)
                        FlowLayout(spacing: 8) {
                            ForEach(entry.contributors, id: \.self) { TagChip(title: $0) }
                            ForEach(entry.sideEffects.keys.sorted(), id: \.self) { name in
                                TagChip(title: "\(name) · \(entry.sideEffects[name]?.rawValue.capitalized ?? "")")
                            }
                        }
                        if let note = entry.note {
                            Text(note).achooTypography(BrandType.body).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 32)
        }
    }

    private func readOnly(_ title: String, _ value: Int?, _ words: [String]) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title).achooTypography(BrandType.fieldValue)
                Spacer()
                Text(MoodWords.word(words, value) ?? "Not answered")
                    .achooTypography(BrandType.lead)
                    .foregroundStyle(value == nil ? DS.Colour.inkTertiary : DS.Colour.inkSecondary)
            }
            HStack(spacing: 0) {
                ForEach(1...5, id: \.self) { stop in
                    Circle()
                        .fill(stop == value ? DS.Colour.ink : DS.Colour.line)
                        .frame(width: stop == value ? 16 : 8, height: stop == value ? 16 : 8)
                        .frame(maxWidth: .infinity)
                }
            }
            .background { Rectangle().fill(DS.Colour.line).frame(height: 2).padding(.horizontal, 24) }
            .frame(height: 18)
        }
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(MoodWords.word(words, value) ?? "Not answered")
    }
}
