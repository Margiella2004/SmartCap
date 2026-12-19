import AchooDesignSystem
import SwiftUI

// SmartCap design-system parts, moved out of the screen files on 2026-12-17
// so the sketch lab and the screens share one copy.

// From Screens/Home/HomeRows.swift
/// A section heading in the display face, with an optional underlined link on the right.
struct HomeSectionHeader: View {
    let title: String
    var linkTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            AchooText(title, BrandType.section)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: BrandSpace.small)
            if let linkTitle, let action {
                Button(action: action) {
                    Text(linkTitle)
                        .achooTypography(BrandType.action)
                        .underline()
                        .foregroundStyle(DS.Colour.ink)
                        .frame(minWidth: BrandSize.touch, minHeight: BrandSize.touch, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// From Screens/Home/HomeRows.swift
/// "Sertraline 50 mg · Morning", with the count and the cap's state on the right.
struct MedicationRow: View {
    let name: String
    let timeOfDay: String
    let pillsLeft: Int
    let capStatus: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BrandSpace.small) {
                BottleIcon()
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(DS.Colour.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(timeOfDay).secondaryStyle()
                }
                Spacer(minLength: BrandSpace.tight)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(pillsLeft) left")
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(DS.Colour.ink)
                        .contentTransition(.numericText(countsDown: true))
                    Text(capStatus).captionStyle()
                }
                .lineLimit(1)
                .fixedSize()
            }
            .padding(.vertical, BrandSpace.small)
        }
        .buttonStyle(RowCardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens medication details")
    }
}

// From Screens/Home/HomeRows.swift
/// "Kitchen cap", with where it is, whether it's connected and its battery.
struct CapRow: View {
    let name: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    AchooText(name, BrandType.fieldValue)
                    Text(detail).secondaryStyle()
                }
                Spacer(minLength: BrandSpace.tight)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DS.Colour.inkTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, BrandSpace.small)
        }
        .buttonStyle(RowCardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens cap settings")
    }
}

// From Screens/Home/HomeRows.swift
/// What happened on one earlier day: when the dose was taken, and the mood if
/// the person answered.
struct DaySummaryCard: View {
    let day: Date
    let record: DoseState.DayRecord?
    /// That day's check-in, for what was part of it. Read-only here.
    var entry: MoodEntry?
    /// Tapping the face opens the month of moods.
    var onFace: (() -> Void)?

    var body: some View {
        AchooCard {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                Text(day, format: .dateTime.weekday(.wide).month(.wide).day())
                    .secondaryStyle()
                AchooText(DoseFormat.summary(record), BrandType.welcome)
                if let value = record?.mood, let mood = Mood(rawValue: value) {
                    Button { onFace?() } label: {
                        HStack(spacing: BrandSpace.compact) {
                            MoodFace(mood: mood)
                                .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
                                .frame(width: 36, height: 36)
                                .background(BrandColor.quiet, in: Circle())
                                .accessibilityHidden(true)
                            AchooText(mood.title, BrandType.fieldValue)
                        }
                        .frame(minHeight: BrandSize.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(onFace == nil)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Mood: \(mood.title)")
                    .accessibilityHint(onFace == nil ? "" : "Opens your mood calendar")
                }
                if let entry, !entry.contributors.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(entry.contributors, id: \.self) { TagChip(title: $0) }
                    }
                }
            }
        }
    }
}

// From Screens/Home/HomeRows.swift
/// The bottle in a rounded square, as used beside the medication's name.
struct BottleIcon: View {
    var size: CGFloat = 44

    var body: some View {
        BottleGlyph()
            .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            .padding(size * 0.2)
            .frame(width: size, height: size)
            .background(BrandColor.successSurface, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .accessibilityHidden(true)
    }
}

// From Screens/Home/HomeTiles.swift
/// The top of Home: grey "Today, Dec 14th", the state in a soft black (the
/// only line that changes; purple when it's the person's move), a small grey
/// "17 left" beside the bar, then the bottle.
struct HomeStatusBlock: View {
    let headline: HomeHeadline
    let pillsLeft: Int
    /// A full bottle, for the bar.
    var capacity = 30
    let medicationName: String
    let detail: String?
    /// `nil` when there is no cap.
    let battery: Int?
    let isConnected: Bool
    /// The bottle's picture opens today's dose.
    var onBottle: (() -> Void)?
    /// Today, shown above the headline: "Today, Dec 12th".
    var today = Date()

    /// The state line: a touch softer than ink, 10.6:1 on the page.
    static let stateInk = Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255)

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 2) {
                Text("Today, " + DoseFormat.monthDay(today))
                    .achooTypography(BrandType.homeHeadline)
                    .foregroundStyle(BrandColor.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                // Purple at heading size is 3.5:1: large text, so it passes.
                Text(headline.text)
                    .achooTypography(BrandType.homeHeadline)
                    .foregroundStyle(headline.needsYou ? BrandColor.accent : Self.stateInk)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.opacity)
            }
            .frame(maxWidth: .infinity)
            // One sentence for VoiceOver: "Today, Dec 14th. Taken at 4:29 PM."
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            // At the largest text sizes the count drops back under the bar.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    countText(BrandType.fieldValue)
                    tabletBar
                }
                VStack(spacing: 6) {
                    countText(BrandType.fieldValue)
                    tabletBar
                }
            }
            .padding(.top, 12)

            Button {
                Haptics.play(.buttonPress)
                onBottle?()
            } label: {
                ArtPanel(name: "art.home.bottle")
                    .frame(width: 257, height: 209)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .disabled(onBottle == nil)
            .accessibilityLabel(medicationName)
            .accessibilityHint("Opens today's dose")
            .accessibilityIdentifier("dose.card")
            .overlay(alignment: .topTrailing) {
                batteryTag.offset(x: -38, y: 4)
            }
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity)
        .animation(DS.Motion.springStandard, value: headline)
        .accessibilityElement(children: .contain)
    }

    private func countText(_ type: AchooTypeToken) -> some View {
        Text("\(pillsLeft) left")
            .achooTypography(type)
            .foregroundStyle(BrandColor.muted)
            .monospacedDigit()
            .contentTransition(.numericText(countsDown: true))
    }

    private var tabletBar: some View {
        SupplyBar(pillsLeft: pillsLeft, capacity: capacity)
            .frame(width: 150, height: 22)
    }

    private var batteryTag: some View {
        BatteryTag(battery: battery, isConnected: isConnected)
    }
}

// From Screens/Home/HomeTiles.swift
/// The top of Home: the dose in big figures, the tablets left as a bar, the
/// medication's name in small grey type, and the bottle's image slot with a
/// small battery tag.
/// Pills left as a row of segments, one per pill (grouped when the bottle
/// holds more than 30). Used on Home and, full width, on the Supply screen.
/// Purple for what is left; the deeper purple once it is running low.
struct SupplyBar: View {
    let pillsLeft: Int
    let capacity: Int
    var gap: CGFloat = 2
    /// The empty segments; lighter on a dark card.
    var track: Color = BrandColor.unvisited

    private var isLow: Bool { pillsLeft <= RefillCopy.orderNowDays }
    private var segments: Int { min(max(capacity, 1), 30) }
    private var filled: Int {
        let perSegment = Double(max(capacity, 1)) / Double(segments)
        return min(Int((Double(max(pillsLeft, 0)) / perSegment).rounded(.up)), segments)
    }

    var body: some View {
        HStack(spacing: gap) {
            ForEach(0..<segments, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(index < filled ? (isLow ? BrandColor.accentDeep : BrandColor.accent) : track)
            }
        }
        .animation(DS.Motion.springSnappy, value: filled)
        .accessibilityElement()
        .accessibilityLabel(isLow ? "Running low" : "Pills left")
        .accessibilityValue("\(pillsLeft) of \(capacity)")
    }
}

// From Screens/Home/HomeTiles.swift
/// The small tag on the bottle's picture: battery, "Charge soon" or "Not
/// connected". Nothing when there is no cap.
struct BatteryTag: View {
    let battery: Int?
    let isConnected: Bool

    var body: some View {
        if let battery {
            let low = isConnected && battery < 20
            HStack(spacing: 4) {
                (isConnected ? batterySymbol(battery) : HL.battery).view(size: 14)
                Text(!isConnected ? "Not connected" : low ? "Charge soon" : "\(battery)%")
                    .achooTypography(BrandType.progress)
            }
            .foregroundStyle(BrandColor.ink)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(low ? BrandColor.accentSoft : BrandColor.card, in: Capsule())
            .overlay { Capsule().strokeBorder(low ? Color.clear : BrandColor.cardBorder) }
            .frame(minHeight: BrandSize.touch, alignment: .top)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(!isConnected ? "Bottle not connected" : "Bottle battery \(battery) percent")
        }
    }

    private func batterySymbol(_ percent: Int) -> HL {
        switch percent {
        case ..<20: .batteryLow
        case ..<70: .batteryMedium
        default: .batteryFull
        }
    }
}

// From Screens/Home/HomeTiles.swift
struct MainTabBar: View {
    @Binding var selection: MainTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.shown) { tab in
                Button {
                    Haptics.play(.buttonPress)
                    selection = tab
                } label: {
                    tab.icon.view(size: 24)
                        .foregroundStyle(selection == tab ? BrandColor.accent : BrandColor.ink)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityIdentifier("tab.\(tab.rawValue)")
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .padding(.horizontal, BrandSpace.tight)
        .background(BrandColor.paper)
        .overlay(alignment: .top) { Rectangle().fill(BrandColor.cardBorder).frame(height: 1) }
    }
}

// From Screens/Home/WeekStrip.swift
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

// From Screens/Home/WeekStrip.swift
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

// From Screens/Home/WeekStrip.swift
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

// From Screens/Home/WeekStrip.swift
/// The weekday letter. Today's sits in a filled circle under a small pointer.
struct DayLetter: View {
    let letter: String
    let isToday: Bool

    var body: some View {
        Text(letter)
            .achooTypography(BrandType.metadata)
            .foregroundStyle(isToday ? BrandColor.ink : BrandColor.muted)
            .frame(width: 20, height: 20)
    }
}

// From Screens/Home/WeekStrip.swift
/// A small pop on today's circle as the dose lands.
struct DosePop: ViewModifier {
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

// From Screens/Home/RefillBanner.swift
/// #2. A tip card on Home, once, from two days after onboarding. Best
/// Buy's tip card: a small icon, one line, a link and ✕.
struct RefillBanner: View {
    let onSetUp: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: BrandSpace.small) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(BrandColor.accentDeep)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text(RefillCopy.bannerBody)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Haptics.play(.buttonPress)
                    onSetUp()
                } label: {
                    Text("Set up refills")
                        .achooTypography(BrandType.strong)
                        .foregroundStyle(BrandColor.accentDeep)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("banner.refill.setUp")
            }

            Spacer(minLength: 0)
        }
        .padding(.leading, BrandSpace.medium)
        .padding(.top, BrandSpace.medium)
        .padding(.bottom, BrandSpace.micro)
        .padding(.trailing, BrandSize.touch)
        .frame(maxWidth: .infinity, alignment: .leading)
        .settingsCard()
        .overlay(alignment: .topTrailing) {
            Button {
                Haptics.play(.select)
                onClose()
            } label: {
                HL.close.view(size: 14)
                    .foregroundStyle(DS.Colour.ink)
                    .frame(width: BrandSize.touch, height: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
            .accessibilityIdentifier("banner.refill.close")
        }
    }
}

// From Screens/Home/SupplyPeek.swift
/// Ordered, pick up, cap on: three circles joined by a line, like a delivery
/// tracker. Steps done or under way are white; the rest are faint.
struct RefillTracker: View {
    let step: RefillStep
    var size: CGFloat = 36
    /// A set length for the joining lines; nil stretches them to fill.
    var connector: CGFloat? = nil

    var body: some View {
        HStack(spacing: 0) {
            ForEach(RefillStep.allCases, id: \.self) { item in
                if item != .ordered {
                    Capsule()
                        .fill(.white.opacity(item.rawValue <= step.rawValue ? 1 : 0.16))
                        .frame(width: connector, height: 3)
                }
                let reached = item.rawValue <= step.rawValue
                Circle()
                    .fill(.white.opacity(reached ? 1 : 0.16))
                    .frame(width: size, height: size)
                    .overlay {
                        item.icon.view(size: size * 0.5)
                            .foregroundStyle(reached ? Color.black : .white.opacity(0.5))
                    }
            }
        }
        .accessibilityHidden(true)
    }
}

// From Screens/Home/SupplyPeek.swift
/// The card itself.
struct SupplyPeekCard: View {
    let peek: SupplyPeek
    let onButton: (SupplyPeek.Action) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let step = peek.refillStep {
                // A refill under way, laid out like Starbucks' order card: an
                // icon, the medication over the count, and the three steps top right.
                HStack(alignment: .center, spacing: 10) {
                    // Bevelled like the main button: purple on a deep-purple edge.
                    let square = RoundedRectangle(cornerRadius: 10, style: .continuous)
                    HL.pill.view(size: 18)
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(BrandColor.accent, in: square)
                        .background { square.fill(BrandColor.accentDeep).offset(y: 3) }
                        .padding(.bottom, 3)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(peek.label)
                            .achooTypography(BrandType.badge)
                            .foregroundStyle(.white.opacity(0.6))
                        Text(peek.figure)
                            .achooTypography(BrandType.section)
                            .foregroundStyle(.white)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    RefillTracker(step: step, size: 30, connector: 12)
                }
            } else {
                Text(peek.label)
                    .achooTypography(BrandType.badge)
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }

            if peek.refillStep != nil {
                // The action in purple, the detail under it.
                VStack(alignment: .leading, spacing: 0) {
                    if let action = peek.action {
                        Text(action).foregroundStyle(BrandColor.accent)
                            .achooTypography(BrandType.sheet)
                    }
                    lineText
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, BrandSpace.medium)
            } else {
                heading
                    .achooTypography(BrandType.sheet)
                    .padding(.top, 6)
                    .fixedSize(horizontal: false, vertical: true)

                lineText

                SupplyBar(pillsLeft: peek.pillsLeft, capacity: peek.capacity, track: .white.opacity(0.16))
                    .frame(height: 14)
                    .padding(.top, BrandSpace.medium)
            }

            if let button = peek.button {
                Button { onButton(button) } label: {
                    Text(button.label)
                        .achooTypography(BrandType.action)
                        .foregroundStyle(DS.Colour.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(PressScaleButtonStyle())
                .padding(.top, BrandSpace.medium)
                .accessibilityIdentifier("supplyPeek.button")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(.black, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
    }

    @ViewBuilder private var lineText: some View {
        if let line = peek.line, !line.isEmpty {
            Text(line)
                .achooTypography(BrandType.metadata)
                .foregroundStyle(.white.opacity(0.6))
                .padding(.top, 2)
        }
    }

    /// "6 pills left" in white, then "Order soon" in purple.
    private var heading: Text {
        let figure = Text(peek.figure).foregroundStyle(.white)
        guard let action = peek.action else { return figure }
        return figure + Text(" " + action).foregroundStyle(BrandColor.accent)
    }
}
