import AchooDesignSystem
import SwiftUI

/// Home: the date, the week at a glance, today's dose, the medication and the cap.
struct HomeScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private enum Destination: Hashable {
        case settings, history, medication, locate
    }

    @State private var destination: Destination?
    /// The earlier day whose summary is showing, or `nil` for today.
    @State private var selectedDay: Date?
    @State private var showsCheckIn = false
    @State private var checkInSource = "home"
    @State private var showsPairingSheet = false
    @State private var showsDose = false
    /// What to open once the dose sheet has slid away.
    @State private var afterDose: Destination?
    @State private var checkInAfterDose = false
    @State private var now = Date()

    private var dose: DoseStore { model.dose }

    var body: some View {
        let state = dose.state

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header

                WeekStrip(
                    history: state.history,
                    today: now,
                    selectedDay: $selectedDay,
                    onSeeAll: { destination = .history }
                )
                .padding(.top, BrandSpace.tight)

                Group {
                    moduleArea(state)
                        .padding(.top, BrandSpace.page)

                    if DoseActivityCenter.shared.isRunning, selectedDay == nil {
                        lockScreenLine
                    }

                    HomeSectionHeader(title: "Your medication", linkTitle: "Edit") { destination = .medication }
                        .padding(.top, DS.Space.sectionGap)
                    MedicationRow(
                        name: model.medication?.nameWithStrength ?? "Your medication",
                        timeOfDay: state.window.label,
                        pillsLeft: state.pillsLeft,
                        capStatus: capStatus(state),
                        action: { destination = .medication }
                    )
                    .padding(.top, BrandSpace.small)

                    HomeSectionHeader(title: "Your cap")
                        .padding(.top, DS.Space.sectionGap)
                    Group {
                        if let cap = model.cap {
                            CapRow(name: capName(state), detail: capDetail(state, cap: cap)) {
                                destination = .settings
                            }
                        } else {
                            pairCapCard
                        }
                    }
                    .padding(.top, BrandSpace.small)
                }
                .padding(.horizontal, BrandSpace.page)
            }
            .padding(.bottom, 40)
        }
        .onChange(of: model.isDoseFocusRequested, initial: true) { _, requested in
            guard requested else { return }
            model.isDoseFocusRequested = false
            selectedDay = nil
            showsDose = true
        }
        .background { AchooBackdrop(.brand) }
        .foregroundStyle(DS.Colour.ink)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $destination) { destination in
            switch destination {
            case .settings:
                SettingsScreen()
            case .history:
                HistoryScreen()
            case .medication:
                MedicationDetailsScreen()
            case .locate:
                LocateScreen(
                    space: spotSpace, objectID: spotID,
                    spotName: state.spotName, roomName: state.roomName
                )
            }
        }
        .sheet(isPresented: $showsPairingSheet) { pairingSheet }
        .sheet(isPresented: $showsDose, onDismiss: doseSheetClosed) {
            DoseSheet(
                space: spotSpace, spotID: spotID,
                actions: sheetActions
            )
            .environment(model)
        }
        .fullScreenCover(isPresented: $showsCheckIn) {
            CheckInScreen(source: checkInSource)
                .environment(model)
        }
        .onAppear {
            model.syncDose()
            DoseActivityCenter.shared.refresh()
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
            checkInSource = "link"
            showsCheckIn = true
        }
        .task {
            while !Task.isCancelled {
                now = Date()
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: BrandSpace.tight) {
            HStack {
                Spacer()
                Button { destination = .settings } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(DS.Colour.ink)
                        .frame(width: 36, height: 36)
                        .background(DS.Colour.card, in: Circle())
                        .overlay { Circle().strokeBorder(BrandColor.cardBorder) }
                        .frame(width: BrandSize.touch, height: BrandSize.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }

            Text("Today, \(now.formatted(.dateTime.month(.wide).day()))")
                .achooTypography(BrandType.welcome)
                .foregroundStyle(BrandColor.onBrand)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, BrandSpace.page)
    }

    // MARK: Dose module and day summary

    /// Today's dose, or the summary of the earlier day picked in the week strip.
    private func moduleArea(_ state: DoseState) -> some View {
        ZStack(alignment: .top) {
            if let day = selectedDay {
                VStack(spacing: BrandSpace.micro) {
                    DaySummaryCard(day: day, record: state.record(on: day))
                    Button { selectedDay = nil } label: {
                        Text("Back to today")
                            .achooTypography(BrandType.action)
                            .foregroundStyle(BrandColor.ink)
                            .underline()
                            .padding(.horizontal, BrandSpace.medium)
                            .frame(minHeight: BrandSize.touch)
                            .background(BrandColor.card, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .transition(.opacity)
                .id(day)
            } else {
                DoseCompactCard(
                    state: state,
                    medicationName: model.medication?.nameWithStrength ?? "Your medication",
                    hasCap: model.cap != nil,
                    onOpen: { showsDose = true },
                    onPause: { dose.pauseAlert() },
                    onRing: { dose.ringCap() },
                    onTookIt: { dose.markTaken() },
                    onCheckIn: {
                        checkInSource = "home"
                        showsCheckIn = true
                    }
                )
                .transition(.opacity)
            }
        }
        .animation(DS.Motion.easeInOut(0.25), value: selectedDay)
    }

    /// The full module's actions. The ones that leave the sheet close it first.
    private var sheetActions: DoseModule.Actions {
        DoseModule.Actions(
            locate: {
                afterDose = .locate
                showsDose = false
            },
            openCap: {
                afterDose = .settings
                showsDose = false
            },
            ring: { dose.ringCap() },
            pause: { dose.pauseAlert() },
            tookIt: { dose.markTaken() },
            undo: {
                Haptics.play(.buttonPress)
                dose.undoTaken()
            },
            checkIn: {
                checkInAfterDose = true
                showsDose = false
            }
        )
    }

    private func doseSheetClosed() {
        if let next = afterDose {
            afterDose = nil
            destination = next
        }
        if checkInAfterDose {
            checkInAfterDose = false
            checkInSource = "home"
            showsCheckIn = true
        }
    }

    /// The scanned home, or the sample apartment when the scan was skipped.
    private var spotSpace: SpaceModel {
        model.space ?? .premade
    }

    private var spotID: String {
        if model.space != nil, let id = model.chosenSpotID { return id }
        return "kitchenTable"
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
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Showing on your lock screen. Turn off")
    }

    // MARK: Cap

    private func capStatus(_ state: DoseState) -> String {
        guard model.cap != nil else { return "No cap" }
        return state.isCapConnected ? "Cap connected" : "Not connected"
    }

    /// "Kitchen cap"
    private func capName(_ state: DoseState) -> String {
        state.settings.capName ?? "\(state.roomName) cap"
    }

    /// "Kitchen table · Connected · 82%"
    private func capDetail(_ state: DoseState, cap: CapInfo) -> String {
        guard state.isCapConnected else { return "\(state.spotName) · Not connected" }
        return "\(state.spotName) · Connected · \(cap.batteryPercent)%"
    }

    private var pairCapCard: some View {
        AchooCard(inset: BrandSpace.providerInset) {
            HStack(spacing: BrandSpace.small) {
                CapArt(style: .capOnly, light: .pulsing(period: 2))
                    .frame(width: 52, height: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: BrandSpace.micro) {
                    AchooText("Pair your smart cap", BrandType.fieldValue)
                    HelperText("Connect your cap when you have it nearby.")
                }
                Spacer(minLength: 0)
                AchooAction("Pair", style: .dark, compact: true, fullWidth: false) {
                    model.pairingPhase = .ready
                    showsPairingSheet = true
                }
            }
        }
    }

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
