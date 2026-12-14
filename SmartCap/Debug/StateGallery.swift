import AchooDesignSystem
import SwiftUI

// Prototype: the state gallery. Every component that changes with state, on
// one scrolling page. Each card has a row of states to pick from, or "All
// states" stacks every state of every card at once.
//
// It is live: each card draws the app's own component, and the words come
// from the same functions the app uses (`HomeHeadline`, `SupplyTileContent`,
// `HomeTileCopy`, `SupplyPeek.make`, `RefillCopy`, `FindCopy`). Change a
// component or its copy and the gallery changes with it. Only the sample
// numbers below (pills left, dates, battery) belong to the gallery.
//
// Opens from the debug menu ("State gallery") or with `-stateGallery YES`.
// Adding a component: write a `StateCard` in the right section.

struct StateGalleryScreen: View {
    var onClose: (() -> Void)?
    @State private var showsAll = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: BrandSpace.page) {
                intro

                Section { homeCards } header: { SectionTitle("Home") }
                Section { weekCards } header: { SectionTitle("Week strip") }
                Section { supplyCards } header: { SectionTitle("Supply") }
                Section { findCards } header: { SectionTitle("Find my bottle") }
                Section { controlCards } header: { SectionTitle("Controls") }
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.bottom, 48)
        }
        .background(BrandColor.paper)
        .foregroundStyle(DS.Colour.ink)
        .environment(\.galleryShowsAll, showsAll)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: BrandSpace.small) {
            HStack(alignment: .firstTextBaseline) {
                Text("States")
                    .achooTypography(BrandType.hero)
                Spacer()
                if let onClose {
                    Button("Close", action: onClose)
                        .achooTypography(BrandType.action)
                        .accessibilityIdentifier("gallery.close")
                }
            }
            Text("Every component that changes. Pick a state on each card.")
                .achooTypography(BrandType.body)
                .foregroundStyle(DS.Colour.inkSecondary)
            Picker("Show", selection: $showsAll) {
                Text("One at a time").tag(false)
                Text("All states").tag(true)
            }
            .pickerStyle(.segmented)
            .padding(.top, BrandSpace.micro)
        }
        .padding(.top, BrandSpace.page)
    }

    // MARK: Home

    @ViewBuilder
    private var homeCards: some View {
        StateCard(
            title: "Status",
            place: "Top of Home: grey date, the state (purple when it's your move), pills left beside the bar",
            states: HeadingSample.allCases,
            name: { $0.rawValue }
        ) { sample in
            HomeStatusBlock(
                headline: HomeHeadline.make(phase: sample.phase, takenAt: "4:29 PM", next: "7:45 AM",
                                            windowLabel: "Morning",
                                            canSeeCap: sample != .cantSeeCap),
                pillsLeft: sample == .taken ? 17 : 18,
                capacity: 30,
                medicationName: Sample.medication,
                detail: nil,
                battery: 82,
                isConnected: sample != .cantSeeCap
            )
        }

        StateCard(
            title: "Battery tag",
            place: "On the bottle's picture",
            states: [82, 45, 12, -1],
            name: { $0 < 0 ? "Not connected" : $0 < 20 ? "Low (\($0)%)" : "\($0)%" }
        ) { level in
            BatteryTag(battery: level < 0 ? 60 : level, isConnected: level >= 0)
                .frame(maxWidth: .infinity)
        }

        StateCard(
            title: "Supply tile",
            place: "Home grid, top left",
            states: Sample.supplyOrder,
            name: { $0.debugLabel }
        ) { status in
            let sample = Sample.supply(status)
            let content = SupplyTileContent.make(
                status: status, daysLeft: sample.pills, needsRenewal: false,
                pharmacyConnects: true, order: sample.order, now: Sample.now
            )
            tile {
                ControlTile(
                    label: "Supply", value: content.value, detail: content.detail,
                    glyph: content.glyph, roundLabel: content.roundLabel,
                    needsYou: status.needsYou, isQuiet: status == .notSetUp,
                    identifier: "gallery.supply", action: {}, roundAction: {}
                ) { EmptyView() }
            }
        }

        StateCard(
            title: "Check-in tile",
            place: "Home grid, top right",
            states: [CheckInSample.notYet, .afterDose, .veryLow, .low, .okay, .good, .great],
            name: { $0.rawValue }
        ) { sample in
            let content = HomeTileCopy.checkIn(mood: sample.mood)
            tile {
                ControlTile(
                    label: "Check-in", value: content.value, glyph: content.glyph,
                    roundLabel: content.roundLabel,
                    needsYou: sample == .afterDose, isQuiet: sample.mood == nil,
                    identifier: "gallery.checkin", action: {}, roundAction: {}
                ) { EmptyView() }
            }
        }

        StateCard(
            title: "Nudge tile",
            place: "Home grid, bottom left",
            states: [true, false],
            name: { $0 ? "Connected" : "Not connected" }
        ) { connected in
            let copy = HomeTileCopy.nudge(isConnected: connected, tone: CapSettings.Tone.chime.title, volume: 1)
            tile {
                ControlTile(
                    label: "Nudge", value: copy.value, detail: copy.detail,
                    glyph: .symbol("play.fill"), roundLabel: "Play the nudge on your bottle",
                    isQuiet: !connected, identifier: "gallery.nudge", action: {}, roundAction: {}
                ) { EmptyView() }
            }
        }

        StateCard(
            title: "Location tile",
            place: "Home grid, bottom right",
            states: [LocationSample.onSpot, .atHome, .notConnected],
            name: { $0.rawValue }
        ) { sample in
            tile {
                ControlTile(
                    label: "Location",
                    value: HomeTileCopy.location(isConnected: sample != .notConnected,
                                                 spot: sample == .onSpot ? "kitchen table" : nil),
                    glyph: .line(.navigation), roundLabel: "Find your bottle",
                    isQuiet: sample == .notConnected, identifier: "gallery.location",
                    action: {}, roundAction: {}
                ) { EmptyView() }
            }
        }
    }

    /// A Home tile at its size on the grid.
    private func tile(@ViewBuilder _ content: () -> some View) -> some View {
        content()
            .frame(width: 172, height: 196)
            .frame(maxWidth: .infinity)
    }

    // MARK: Week strip

    @ViewBuilder
    private var weekCards: some View {
        StateCard(
            title: "Dose day",
            place: "Week strip on Home",
            states: [DayStatus.taken, .takenLate, .missed, .todayPending, .future, .empty],
            name: { $0.galleryName }
        ) { status in
            DayCircle(status: status).frame(maxWidth: .infinity)
        }

        StateCard(
            title: "Mood day",
            place: "Week strip and Journal calendar",
            states: [MoodDaySample.none, .doseOnly]
                + (1...5).flatMap { [MoodDaySample.moodOnly($0), .moodAndDose($0)] }
                + [.future],
            name: { $0.name }
        ) { sample in
            MoodDayCircle(mood: sample.mood, isFuture: sample == .future, doseTaken: sample.doseTaken)
                .frame(maxWidth: .infinity)
        }

        StateCard(
            title: "Mood colours",
            place: "Purple for the dose alone; each mood faded on its own, full with the dose",
            states: [0],
            name: { _ in "Palette" }
        ) { _ in
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    Text("Dose only")
                        .achooTypography(BrandType.footnote)
                        .foregroundStyle(DS.Colour.inkSecondary)
                        .gridCellColumns(2)
                    MoodDayCircle(mood: nil, isFuture: false, doseTaken: true)
                        .gridCellColumns(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    ForEach(1...5, id: \.self) { mood in
                        Text(MoodWords.mood[mood - 1])
                            .achooTypography(BrandType.footnote)
                            .foregroundStyle(DS.Colour.inkSecondary)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                GridRow {
                    ForEach(1...5, id: \.self) { MoodDayCircle(mood: $0, isFuture: false, doseTaken: false) }
                }
                GridRow {
                    ForEach(1...5, id: \.self) { MoodDayCircle(mood: $0, isFuture: false) }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Supply

    @ViewBuilder
    private var supplyCards: some View {
        StateCard(
            title: "Supply heading",
            place: "Top of the Supply screen",
            states: Sample.supplyOrder,
            name: { $0.debugLabel }
        ) { status in
            let sample = Sample.supply(status)
            SupplyHeading(pillsLeft: sample.pills, status: status, daysLeft: sample.pills, capacity: 30)
        }

        StateCard(
            title: "Pills bar",
            place: "Home and the Supply screen",
            states: [30, 15, 7, 1, 0],
            name: { $0 == 30 ? "Full" : $0 == 0 ? "Empty" : $0 <= RefillCopy.orderNowDays ? "\($0) left (low)" : "\($0) left" }
        ) { pills in
            SupplyBar(pillsLeft: pills, capacity: 30)
                .frame(width: 150, height: 22)
                .frame(maxWidth: .infinity)
        }

        StateCard(
            title: "Shake card",
            place: "Over any screen when you shake the phone",
            states: Sample.supplyOrder,
            name: { $0.debugLabel }
        ) { status in
            let sample = Sample.supply(status)
            SupplyPeekCard(
                peek: SupplyPeek.make(
                    status: status, pillsLeft: sample.pills, daysLeft: sample.pills, capacity: 30,
                    label: Sample.medication, takenAt: nil, pharmacy: sample.pharmacy, order: sample.order
                ),
                onButton: { _ in }
            )
        }
    }

    // MARK: Find

    @ViewBuilder
    private var findCards: some View {
        StateCard(
            title: "Finder",
            place: "Find my bottle: glow, compass and reading",
            states: FindSample.allCases,
            name: { $0.rawValue },
            padded: false
        ) { sample in
            FinderPreview(sample: sample)
        }
    }

    // MARK: Controls

    @ViewBuilder
    private var controlCards: some View {
        StateCard(
            title: "Main button",
            place: "Bottom of most screens",
            states: [true, false],
            name: { $0 ? "Ready" : "Not yet (disabled)" }
        ) { enabled in
            PrimaryButton("Continue") {}
                .disabled(!enabled)
        }

        StateCard(
            title: "Choice row",
            place: "Onboarding questions",
            states: [false, true],
            name: { $0 ? "Picked" : "Not picked" }
        ) { picked in
            SelectableRow(title: "I order myself", detail: "I ask for each refill", isSelected: picked) {}
        }
    }
}

// MARK: - The card

/// One component: its name, where it lives, a row of states, and the
/// component itself on the app's page colour.
private struct StateCard<Value: Hashable, Content: View>: View {
    let title: String
    let place: String
    let states: [Value]
    let name: (Value) -> String
    /// Off for things that fill their own frame edge to edge (the finder).
    var padded = true
    @ViewBuilder let content: (Value) -> Content

    @Environment(\.galleryShowsAll) private var showsAll
    @State private var picked: Value?

    var body: some View {
        let current = picked ?? states[0]
        VStack(alignment: .leading, spacing: BrandSpace.small) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).achooTypography(BrandType.section)
                    Spacer()
                    Text(states.count == 1 ? "1 state" : "\(states.count) states")
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(DS.Colour.inkSecondary)
                }
                Text(place)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
            }

            if showsAll {
                ForEach(states, id: \.self) { value in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(name(value))
                            .achooTypography(BrandType.badge)
                            .foregroundStyle(DS.Colour.inkSecondary)
                        stage(value)
                    }
                }
            } else {
                chips(current)
                stage(current)
                    .animation(DS.Motion.springStandard, value: current)
            }
        }
        .padding(BrandSpace.medium)
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                .strokeBorder(BrandColor.cardBorder)
        }
    }

    private func chips(_ current: Value) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(states, id: \.self) { value in
                    let isOn = value == current
                    Button {
                        Haptics.play(.select)
                        picked = value
                    } label: {
                        Text(name(value))
                            .achooTypography(BrandType.metadata)
                            .foregroundStyle(isOn ? BrandColor.onBrand : DS.Colour.ink)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(isOn ? DS.Colour.ink : BrandColor.paper, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
        .scrollClipDisabled()
    }

    private func stage(_ value: Value) -> some View {
        content(value)
            .padding(padded ? BrandSpace.medium : 0)
            .frame(maxWidth: .infinity)
            .background(BrandColor.paper)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .achooTypography(BrandType.badge)
            .tracking(0.8)
            .foregroundStyle(DS.Colour.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, BrandSpace.medium)
    }
}

private extension EnvironmentValues {
    @Entry var galleryShowsAll = false
}

// MARK: - Find

/// The finder as it looks at one moment: the glow behind, the dial in the
/// middle, the reading at the bottom.
private struct FinderPreview: View {
    let sample: FindSample

    var body: some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .global)
            let dialY: CGFloat = 200
            ZStack(alignment: .topLeading) {
                AnimatedFindGlow(closeness: sample.closeness, width: proxy.size.width,
                                 centerY: frame.minY + dialY)
                FindDial(stage: sample.stage, bearing: sample.bearing, feet: sample.feet,
                         closeness: sample.closeness, width: proxy.size.width, reduceMotion: false)
                    .frame(width: proxy.size.width, height: 300)
                    .position(x: proxy.size.width / 2, y: dialY)
                FindReading(stage: sample.stage, feet: sample.feet, bearing: sample.bearing,
                            updated: "Updated 5 min ago")
                    .padding(.horizontal, BrandSpace.page)
                    .frame(width: proxy.size.width, alignment: .leading)
                    .position(x: proxy.size.width / 2, y: 430)
            }
        }
        .frame(height: 500)
        .animation(DS.Motion.springStandard, value: sample)
    }
}

private enum FindSample: String, CaseIterable, Hashable {
    case searching = "Searching"
    case far = "20 ft"
    case turning = "16 ft, to the right"
    case warming = "12 ft"
    case middle = "8 ft"
    case near = "4 ft"
    case close = "1 ft"
    case here = "Right here"
    case outOfRange = "Not in range"

    var stage: FindStage {
        switch self {
        case .searching: .searching
        case .outOfRange: .outOfRange
        case .here: .here
        default: .finding
        }
    }

    var feet: Double {
        switch self {
        case .far: 20
        case .turning: 16
        case .warming: 12
        case .middle: 8
        case .near: 4
        case .close: 1
        default: 0
        }
    }

    var bearing: Double {
        switch self {
        case .far: 140
        case .turning: 70
        case .warming: 30
        default: 0
        }
    }

    /// The same sum as the real screen: 1 − feet / 20 while finding.
    var closeness: Double {
        switch stage {
        case .searching, .outOfRange: 0
        case .finding: min(max(1 - feet / 20, 0), 1)
        case .here: 1
        }
    }
}

// MARK: - Sample data

private enum HeadingSample: String, CaseIterable, Hashable {
    case upcoming = "Before the window"
    case due = "Time to take it"
    case taken = "Taken"
    case missed = "Missed"
    case cantSeeCap = "Can't see your cap"

    var phase: DoseState.Phase {
        switch self {
        case .upcoming: .upcoming
        case .due, .cantSeeCap: .aboutToTake
        case .taken: .taken
        case .missed: .missed
        }
    }
}

private enum MoodDaySample: Hashable {
    case none, doseOnly, moodOnly(Int), moodAndDose(Int), future

    var mood: Int? {
        switch self {
        case .moodOnly(let mood), .moodAndDose(let mood): mood
        case .none, .doseOnly, .future: nil
        }
    }

    var doseTaken: Bool {
        switch self {
        case .moodAndDose, .doseOnly: true
        default: false
        }
    }

    var name: String {
        switch self {
        case .none: "Nothing yet"
        case .doseOnly: "Dose only"
        case .moodOnly(let mood): "\(MoodWords.mood[mood - 1]), mood only"
        case .moodAndDose(let mood): "\(MoodWords.mood[mood - 1]) + dose"
        case .future: "Still to come"
        }
    }
}

private enum CheckInSample: String, Hashable {
    case notYet = "Not yet"
    case afterDose = "Not yet, dose taken"
    case veryLow = "Done: Very low"
    case low = "Done: Low"
    case okay = "Done: Okay"
    case good = "Done: Good"
    case great = "Done: Great"

    var mood: Int? {
        switch self {
        case .notYet, .afterDose: nil
        case .veryLow: 1
        case .low: 2
        case .okay: 3
        case .good: 4
        case .great: 5
        }
    }
}

private enum LocationSample: String, Hashable {
    case onSpot = "On its spot"
    case atHome = "At home, no spot"
    case notConnected = "Not connected"
}

/// The numbers behind each state; the same as the debug menu's supply states.
private enum Sample {
    static let medication = "Sertraline 50 mg"
    /// From plenty to out, in the order they happen.
    static let supplyOrder: [SupplyStatus] = [
        .good, .notSetUp, .orderNow, .orderToday, .ordered, .shouldBeReady, .pickUpBy, .delayed, .out,
    ]
    static let now = Calendar.current.startOfDay(for: Date()).addingTimeInterval(9 * 3600)

    static func supply(_ status: SupplyStatus) -> (pills: Int, order: RefillOrder?, pharmacy: Pharmacy?) {
        func order(placedDaysAgo: Int, readyOffsetDays: Int, delayed: Bool = false) -> RefillOrder {
            let calendar = Calendar.current
            return RefillOrder(
                placedAt: calendar.date(byAdding: .day, value: -placedDaysAgo, to: now) ?? now,
                readyAround: calendar.date(byAdding: .day, value: readyOffsetDays, to: now) ?? now,
                status: delayed ? .delayed : .ordered
            )
        }
        let pharmacy = FakePharmacies.all.first
        return switch status {
        case .good: (18, nil, pharmacy)
        case .notSetUp: (18, nil, nil)
        case .orderNow: (6, nil, pharmacy)
        case .orderToday: (3, nil, pharmacy)
        case .out: (0, nil, pharmacy)
        case .ordered: (5, order(placedDaysAgo: 0, readyOffsetDays: 2), pharmacy)
        case .shouldBeReady: (3, order(placedDaysAgo: 2, readyOffsetDays: -1), pharmacy)
        case .pickUpBy: (1, order(placedDaysAgo: 7, readyOffsetDays: -5), pharmacy)
        case .delayed: (2, order(placedDaysAgo: 3, readyOffsetDays: -1, delayed: true), pharmacy)
        }
    }
}

private extension DoseState.Phase {
    var galleryName: String {
        switch self {
        case .upcoming: "Before the window"
        case .aboutToTake: "In the window"
        case .ringing: "Ringing"
        case .paused: "Paused"
        case .capOpen: "Cap open"
        case .pillOut: "Pill out"
        case .taken: "Taken"
        case .missed: "Missed"
        case .away: "Away"
        }
    }
}

private extension DayStatus {
    var galleryName: String {
        switch self {
        case .taken: "Taken"
        case .takenLate: "Taken late"
        case .missed: "Missed"
        case .todayPending: "Today, not yet"
        case .future: "Still to come"
        case .empty: "Nothing recorded"
        }
    }
}
