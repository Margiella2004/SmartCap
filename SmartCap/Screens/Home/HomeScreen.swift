import AchooDesignSystem
import SwiftUI

/// Home: the week at a glance, the dose in big figures, and tiles for the
/// bottle, the check-in and the nudge.
struct HomeScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private enum Destination: Hashable {
        case settings, history, medication, locate, control, confirmation, notTaken, help, alarm, calendar, day
        case supply, refillReview, refillSettings
    }

    @State private var destination: Destination?
    /// The settings row the app map asked for.
    @State private var appMapSettings: SettingsScreen.Section?
    /// The earlier day whose summary is showing, or `nil` for today.
    @State private var selectedDay: Date?
    /// The day the mood calendar or day detail opens on.
    @State private var calendarDay = Date()
    /// The floating day log, shown while an earlier day is picked.
    @State private var logExpanded = false
    @State private var logHeight: CGFloat = 0
    @State private var showsSummary = false
    @State private var showsPairingSheet = false
    /// What to open once the dose sheet has slid away.
    @State private var now = Date()
    @State private var toast: String?

    /// Switches the tab bar: the tiles' menus lead into Journal and Settings.
    var onOpenTab: (MainTab) -> Void = { _ in }

    private var dose: DoseStore { model.dose }

    var body: some View {
        let state = dose.state

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                WeekStrip(
                    history: state.history,
                    today: now,
                    isTodayTaken: state.phase == .taken,
                    selectedDay: $selectedDay,
                    blankBefore: model.setup.setupCompletedAt,
                    onSeeAll: { onOpenTab(.journal) },
                    showsSeeAll: false
                )
                .padding(.top, BrandSpace.small)

                Group {
                    statusArea(state)
                        .padding(.top, BrandSpace.medium)

                    if model.showsRefillBanner(now: now) {
                        RefillBanner(
                            onSetUp: { model.openRefillSetup() },
                            onClose: { withAnimation(DS.Motion.springStandard) { model.dismissRefillBanner() } }
                        )
                        .padding(.top, BrandSpace.page)
                        .transition(.opacity)
                    }

                    if let card = model.homeCard(now: now) {
                        HomeCardView(card: card) { toast = $0 }
                            .padding(.top, BrandSpace.page)
                            .transition(.opacity)
                            .id(card.id)
                    }

                    if DoseActivityCenter.shared.isRunning {
                        lockScreenLine
                    }
                }
                .padding(.horizontal, BrandSpace.fieldGap)

                tiles(state)
                    .padding(.top, BrandSpace.page)
                    .padding(.horizontal, BrandSpace.fieldGap)
            }
            .padding(.bottom, selectedDay == nil ? BrandSpace.page : logHeight + BrandSpace.page)
        }
        .overlay {
            if let day = selectedDay {
                FloatingSheet(
                    expanded: $logExpanded, height: $logHeight,
                    onClose: closeDayLog,
                    onCalendar: {
                        calendarDay = day
                        destination = .calendar
                    }
                ) {
                    DayLogContent(day: day, expanded: logExpanded, source: "home_day") {
                        calendarDay = $0
                        destination = .day
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: selectedDay)
        .task {
            // Testing: `-takeAfter 3` marks today's dose taken 3 s after Home opens.
            let wait = UserDefaults.standard.double(forKey: "takeAfter")
            guard PrototypeControls.isAvailable, wait > 0 else { return }
            try? await Task.sleep(for: .seconds(wait))
            dose.markTaken(at: model.ladderNow())
        }
        .onChange(of: destination) { _, value in
            if value == nil { appMapSettings = nil }
        }
        .onChange(of: model.appMapTarget, initial: true) { _, target in
            guard let target, target.tab == .today else { return }
            model.appMapTarget = nil
            switch target {
            case .control: destination = .control
            case .findBottle: destination = .locate
            case .notTaken: destination = .notTaken
            case .confirmation: destination = .confirmation
            case .medicationDetails: destination = .medication
            case .help: destination = .help
            case .settings(let section): appMapSettings = section; destination = .settings
            // Home itself: back to the top, closing any page opened from it.
            case .home: destination = nil
            default: break
            }
        }
        .onChange(of: model.isDoseFocusRequested, initial: true) { _, requested in
            guard requested else { return }
            model.isDoseFocusRequested = false
            selectedDay = nil
        }
        .background(BrandColor.paper)
        .foregroundStyle(DS.Colour.ink)
        .animation(DS.Motion.springStandard, value: model.homeCard(now: now)?.id)
        .toast($toast, duration: 2)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $destination) { destination in
            switch destination {
            case .settings:
                SettingsScreen(startsAt: appMapSettings)
            case .history:
                WeekSoFarScreen()
            case .medication:
                MedicationDetailsScreen()
            case .locate: FindBottleScreen()
            case .control: ControlScreen()
            case .help:
                HelpTabScreen()
                    .safeAreaInset(edge: .top, spacing: 0) { PushedTopBar(title: "Need help now?").background(BrandColor.paper) }
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationBarBackButtonHidden(true)
            case .alarm: SettingsScreen(startsAt: .alarm)
            case .calendar: MoodCalendarScreen(start: calendarDay)
            case .day: DayDetailScreen(start: calendarDay)
            case .confirmation: ConfirmationScreen()
            case .notTaken: NotTakenScreen()
            case .supply: SupplyScreen()
            case .refillReview: RefillReviewScreen()
            case .refillSettings: RefillSettingsScreen()
            }
        }
        .sheet(isPresented: $showsPairingSheet) { pairingSheet }
        .navigationDestination(isPresented: $showsSummary) { PrescriberSummaryScreen() }
        .onChange(of: model.checkInSkipped) { _, skipped in
            guard skipped else { return }
            model.checkInSkipped = false
            toast = "Check-in skipped. You can do it later from Home"
        }
        .onAppear {
            model.syncDose()
            DoseActivityCenter.shared.refresh()
            model.checkContactSheet(now: now)
        }
        .onChange(of: scenePhase) { _, value in
            if value == .active {
                now = Date()
                DoseActivityCenter.shared.refresh()
                dose.tick()
            }
        }
        .onChange(of: model.isCheckInRequested, initial: true) { _, requested in
            guard requested else { return }
            model.isCheckInRequested = false
            model.openCheckIn(source: "link")
        }
        .task {
            while !Task.isCancelled {
                now = Date()
                // A sped-up ladder moves a minute every second or so.
                let wait: Double = model.debug.ladderSpeed > 1 ? 1 : 30
                do { try await Task.sleep(for: .seconds(wait)) } catch { return }
            }
        }
    }

    // MARK: Status

    /// Today's dose in big figures. An earlier day picked in the week strip
    /// opens in the floating day log instead.
    private func statusArea(_ state: DoseState) -> some View {
        HomeStatusBlock(
            headline: statusHeadline(state),
            pillsLeft: state.pillsLeft,
            capacity: model.bottleCapacity,
            medicationName: model.medication?.nameWithStrength ?? "Your medication",
            detail: model.doseHeadline(now: now).detail,
            battery: model.cap?.batteryPercent,
            isConnected: state.isCapConnected,
            isQuiet: state.phase == .missed,
            isTaken: state.phase == .taken,
            onBattery: { destination = .control },
            onBottle: { openDose(state) },
            today: now
        )
    }

    private func closeDayLog() {
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
            logExpanded = false
            selectedDay = nil
        }
    }

    private func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    /// "Taken 8:12 AM", "Due until 11:00 AM", "Missed".
    private func statusHeadline(_ state: DoseState) -> String {
        switch state.phase {
        case .taken: "Taken today at \(clock(state.takenAt ?? now))"
        case .missed: "Missed"
        case .upcoming: state.schedule.map { "Next \(ScheduleEngine.displayText($0.expected))" } ?? "Due \(state.window.label.lowercased())"
        case .capOpen, .pillOut: "Opened"
        case .aboutToTake, .ringing, .paused, .away: "Due until \(clock(state.window.end(on: now)))"
        }
    }

    // MARK: Tiles

    private func tiles(_ state: DoseState) -> some View {
        let gap: CGFloat = 4
        return VStack(spacing: gap) {
            HStack(spacing: gap) {
                supplyTile(state)
                checkInTile(state)
            }
            .frame(minHeight: 196)
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: gap) {
                nudgeTile(state)
                locationTile(state)
            }
            .frame(minHeight: 196)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The bottle's picture opens what's left to see once the dose is settled:
    /// the confirmation when taken, the missed screen when missed.
    private func openDose(_ state: DoseState) {
        guard model.cap != nil else {
            model.pairingPhase = .ready
            showsPairingSheet = true
            return
        }
        switch state.phase {
        case .taken: destination = .confirmation
        case .missed: destination = .notTaken
        default: break
        }
    }

    /// Pills left, and where the next refill stands. The round button does
    /// the one thing that matters now: set up, order, or "I picked it up".
    private func supplyTile(_ state: DoseState) -> some View {
        let status = model.supplyStatus(now: now)
        let plan = model.refillPlan
        let days = model.supplyDaysLeft
        let daysText = days == 1 ? "1 day left" : "\(days) days left"
        let value: String = switch status {
        case .good, .notSetUp: daysText
        case .orderNow: "Order soon"
        case .orderToday: "Order today"
        case .ordered: "Ordered"
        case .shouldBeReady: "Should be ready"
        case .pickUpBy: "Pick up by \(RefillCopy.weekday(plan.order.map(RefillCopy.pickUpBy) ?? now))"
        case .delayed: "Delayed"
        case .out: "Out of pills"
        }
        let detail: String? = switch status {
        case .notSetUp: "Refills not set up"
        case .good: model.needsRenewal ? "Needs renewal" : nil
        case .orderNow, .orderToday: daysText
        case .ordered: "Ready around \(RefillCopy.weekday(plan.order?.readyAround ?? now))"
        case .shouldBeReady, .delayed: "Check your texts"
        case .pickUpBy, .out: nil
        }
        let glyph: TileGlyph
        let roundLabel: String
        switch status {
        case .notSetUp:
            glyph = .line(.plus); roundLabel = "Set up refills"
        case .ordered, .shouldBeReady, .pickUpBy, .delayed:
            glyph = .line(.check); roundLabel = "I picked it up"
        default:
            glyph = .symbol("arrow.clockwise"); roundLabel = plan.pharmacy?.connects == true ? "Order a refill" : "Call your pharmacy"
        }
        return ControlTile(
            label: "Supply", value: value, detail: detail,
            glyph: glyph, roundLabel: roundLabel,
            needsYou: status.needsYou,
            isQuiet: status == .notSetUp,
            identifier: "home.supply",
            action: { destination = .supply },
            roundAction: { supplyRoundAction(status) }
        ) {
            Button("Recount pills", systemImage: "number") { destination = .medication }
            Button("Refill settings", systemImage: "gearshape") { destination = .refillSettings }
        }
    }

    private func supplyRoundAction(_ status: SupplyStatus) {
        let plan = model.refillPlan
        switch status {
        case .notSetUp:
            model.openRefillSetup()
        case .ordered, .shouldBeReady, .pickUpBy, .delayed:
            model.refillSheet = .pickedUp
        default:
            if plan.pharmacy == nil {
                model.openRefillSetup()
            } else if plan.pharmacy?.connects == true {
                destination = .refillReview
            } else if let line = model.callPharmacy() {
                toast = line
            }
        }
    }

    /// Mood without the pill: always there, taken or not, cap or no cap.
    private func checkInTile(_ state: DoseState) -> some View {
        let entry = model.moodEntry(on: model.ladderNow(now))
        return ControlTile(
            label: "Check-in",
            value: entry.map { MoodWords.mood[$0.mood - 1] } ?? "Not yet today",
            glyph: .line(entry == nil ? .smile : .pencil),
            roundLabel: entry == nil ? "Check in" : "Edit today's check-in",
            needsYou: entry == nil && state.phase == .taken && model.autoCheckIn,
            isQuiet: entry == nil,
            identifier: "home.checkin",
            action: { model.openCheckIn(source: "home_row") },
            roundAction: { model.openCheckIn(source: "home_round") }
        ) {
            Button("See your week", systemImage: "list.bullet.rectangle") { onOpenTab(.journal) }
            Button("Need help now?", systemImage: "questionmark.bubble") { destination = .help }
        }
    }

    /// ▶ plays the nudge on the bottle. Volume and tone live in its settings.
    private func nudgeTile(_ state: DoseState) -> some View {
        let settings = state.settings
        return ControlTile(
            label: "Nudge",
            value: state.isCapConnected ? settings.tone.title : "Unavailable",
            detail: state.isCapConnected ? "Volume: \(CapSettings.volumeLabels[min(max(settings.volume, 0), 2)])" : nil,
            glyph: .symbol("play.fill"),
            roundLabel: "Play the nudge on your bottle",
            isQuiet: !state.isCapConnected,
            identifier: "home.nudge",
            action: { destination = .alarm },
            roundAction: {
                guard state.isCapConnected else {
                    toast = "Your bottle isn't connected"
                    return
                }
                dose.ringCap()
                TonePlayer.shared.play(settings.tone, volume: settings.volume)
                toast = "Playing on your bottle"
            }
        ) {
            Button("Nudge settings", systemImage: "bell") { destination = .alarm }
        }
    }

    /// Find your bottle. The redesign of its screen comes next.
    private func locationTile(_ state: DoseState) -> some View {
        let spot = model.chosenSpot?.displayName
        return ControlTile(
            label: "Location",
            value: state.isCapConnected ? (spot.map { "On the \($0)" } ?? "At home") : "Last seen at home",
            glyph: .line(.navigation),
            roundLabel: "Find your bottle",
            isQuiet: !state.isCapConnected,
            identifier: "home.location",
            action: { destination = .locate },
            roundAction: { destination = .locate }
        ) {
            Button("Ring the bottle", systemImage: "speaker.wave.2") {
                dose.ringCap()
                toast = "Playing on your bottle"
            }
            Button("Bottle controls", systemImage: "slider.horizontal.3") { destination = .control }
        }
    }

    /// "Showing on your lock screen · Turn off"
    private var lockScreenLine: some View {
        HStack(spacing: BrandSpace.micro) {
            Text("Showing on your lock screen ·").captionStyle()
            Button { DoseActivityCenter.shared.end() } label: {
                Text("Turn off").captionStyle().underline()
                    .frame(minHeight: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Showing on your lock screen. Turn off")
    }

    // MARK: Pairing

    private var pairingSheet: some View {
        NavigationStack {
            PairingScreen(
                onComplete: {
                    showsPairingSheet = false
                    model.savePairedCapFromHome()
                },
                onSkip: { showsPairingSheet = false }
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        model.cancelPairing()
                        showsPairingSheet = false
                    }
                }
            }
        }
        .tint(BrandColor.ink)
        .preferredColorScheme(.light)
        .environment(model)
    }
}
