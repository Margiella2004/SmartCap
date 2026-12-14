import AchooDesignSystem
import SwiftUI

/// The navigation shell: one stack driven by `Route`, the scan as a full-screen
/// cover, the progress line, and the debug menu.
struct RootView: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let route = model.currentRoute

        NavigationStack(path: $model.path) {
            RouteView(route: .welcome)
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route)
                }
        }
        .tint(BrandColor.ink)
        .overlay(alignment: .top) {
            if let progress = route.progress {
                // In the nav bar's row, beside the back button. It stays put
                // while the steps slide underneath.
                ProgressLine(value: progress)
                    .padding(.leading, model.path.isEmpty ? BrandSpace.page : 68)
                    .padding(.trailing, route.hasTopSkip ? 76 : BrandSpace.page)
                    .padding(.top, 18)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(.cap, value: route)
        .overlay(alignment: .trailing) { controllerButton }
        .fullScreenCover(isPresented: $model.isScanPresented) {
            ScanScreen()
                .environment(model)
                .overlay(alignment: .trailing) { controllerButton }
                .sheet(isPresented: debugMenuBinding(overScan: true)) {
                    DebugMenu().environment(model)
                }
        }
        .sheet(isPresented: debugMenuBinding(overScan: false)) {
            DebugMenu().environment(model)
        }
        .sheet(isPresented: Binding(
            get: { model.isAnchorQuestionPresented && !model.isScanPresented && !model.isRoutineEditorPresented },
            set: { model.isAnchorQuestionPresented = $0 }
        )) {
            AnchorTimeSheet(offersNotNow: true, source: "routine").environment(model)
        }
        .sheet(item: $model.checkInRequest) { request in
            CheckInScreen(source: request.source, date: request.date, startsAtHelp: request.startsAtHelp)
                .environment(model)
                .presentationDetents([.large])
                .presentationCornerRadius(0)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: Binding(
            get: { model.isRoutineEditorPresented && !model.isScanPresented },
            set: { model.isRoutineEditorPresented = $0 }
        )) {
            RoutineEditorSheet().environment(model)
        }
        .background {
            if PrototypeControls.isAvailable {
                DebugGestureInstaller { model.isDebugMenuPresented = true }
            }
            if PrototypeControls.isAvailable {
                // User testing: every touch, for the heatmap export.
                TapRecorderInstaller(model: model)
                // User testing: the study runner's window.
                StudyOverlayInstaller(model: model)
            }
        }
        .overlay {
            // Prototype: `-gradientLab YES` shows the breathing gradient alone;
            // `-findDemo YES` plays the light finder on a loop.
            if PrototypeControls.isAvailable, UserDefaults.standard.bool(forKey: "gradientLab") {
                BreathGradient()
            }
            if PrototypeControls.isAvailable, UserDefaults.standard.bool(forKey: "findDemo") {
                FindDemoScreen()
            }
            // `-stateGallery YES`: every component's states, on one page.
            if PrototypeControls.isAvailable, UserDefaults.standard.bool(forKey: "stateGallery") {
                StateGalleryScreen()
            }
        }
        .overlay {
            // Shake anywhere after onboarding: what's left in the bottle.
            SupplyPeekOverlay()
        }
        .onReceive(NotificationCenter.default.publisher(for: .deviceShake)) { _ in
            if model.isOnboardingComplete {
                model.showSupplyPeek()
            } else if PrototypeControls.isAvailable, ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] != nil {
                model.isDebugMenuPresented = true
            }
        }
        .onOpenURL { model.handle(url: $0) }
        .task {
            // `-captureMap YES`: photograph every screen for the app map by itself.
            guard PrototypeControls.isAvailable, UserDefaults.standard.bool(forKey: "captureMap") else { return }
            try? await Task.sleep(for: .seconds(2))
            await model.captureAppMap()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            model.timeZoneChanged()
        }
        .onChange(of: model.debug, initial: true) {
            model.applyDebugSettings()
        }
        // One light theme everywhere.
        .environment(\.colorScheme, .light)
        .transaction { transaction in
            // The debug menu's preview: every move becomes a short fade.
            if model.debug.previewReduceMotion, transaction.animation != nil {
                transaction.animation = DS.Motion.crossfade
            }
        }
        .preferredColorScheme(route == .welcome || route == .pairing || route.usesCapFrame ? .dark : .light)
    }

    /// The prototype's "Controls" button. It only exists in DEBUG builds, or
    /// behind the prototype flag: see `PrototypeControls`.
    @ViewBuilder
    private var controllerButton: some View {
        // During a study the task tab takes this place.
        if PrototypeControls.isAvailable, !StudyRunner.shared.isActive, !model.isCapturingScreens {
            // A small tab on the right edge, clear of the buttons pinned to the bottom.
            Button { model.isDebugMenuPresented = true } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(BrandColor.ink)
                    .frame(width: 36, height: 44)
                    .background(BrandColor.quiet)
                    .frame(width: 44, height: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open state controller")
            .offset(y: 110)
        }
    }

    /// A sheet can't be presented from under the scan cover, so the debug menu is
    /// attached in both places and each one only answers for its own layer.
    private func debugMenuBinding(overScan: Bool) -> Binding<Bool> {
        Binding(
            get: { model.isDebugMenuPresented && model.isScanPresented == overScan },
            set: { if !$0 { model.isDebugMenuPresented = false } }
        )
    }
}

/// Maps a route to its screen, and records the screen view.
struct RouteView: View {
    @Environment(OnboardingModel.self) private var model
    let route: Route
    @State private var appeared: Date?

    var body: some View {
        screen
            .toolbarVisibility(route == .home || route == .space || route.usesCapFrame ? .hidden : .automatic, for: .navigationBar)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                if route != .home, route != .scanComplete, route != .welcome, !model.path.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        BackCircle {
                            if !model.path.isEmpty { model.path.removeLast() }
                        }
                        .accessibilityIdentifier("nav.back")
                    }
                }
                if let name = model.setup.medication.name, route != .home, route != .welcome, !model.path.isEmpty, route.progress == nil {
                    ToolbarItem(placement: .principal) {
                        MedicationContextTitle(name: name, strength: model.setup.medication.strengthText)
                    }
                }
            }
            .onAppear {
                appeared = Date()
                model.log.record("screen_view", ["screen": route.rawValue])
            }
            .onDisappear {
                guard let start = appeared else { return }
                appeared = nil
                let seconds = Date().timeIntervalSince(start)
                model.log.record("screen_time", ["screen": route.rawValue, "seconds": String(format: "%.1f", seconds)])
            }
    }

    @ViewBuilder
    private var screen: some View {
        switch route {
        case .welcome: WelcomeScreen()
        case .pairing: PairingScreen()
        case .medication: MedicationScreen()
        case .timing: TimingScreen()
        case .routine: RoutineScreen()
        case .scanChoice: ScanChoiceScreen()
        case .roomSuggestion: RoomSuggestionScreen()
        case .scanReady: ScanReadyScreen()
        case .scanHold: ScanHoldScreen()
        case .scanComplete: ScanCompleteScreen()
        case .spot: RecommendedSpotScreen()
        case .space: SpaceScreen()
        case .placeBottle: PlaceBottleScreen()
        case .home: MainTabScreen()
        case .scanIntro: ScanIntroScreen()
        case .refillMethod:
            RefillMethodScreen(onSkip: { model.skipRefillSetup() }) { area in
                model.pharmacySearchArea = area
                model.push(.pharmacyResults)
            }
        case .pharmacyResults:
            PharmacyResultsScreen(area: model.pharmacySearchArea) { model.finishRefillSetupInOnboarding() }
        case .addMedication: AddMedicationScreen()
        case .labelScan: LabelScanScreen()
        case .medicationType: MedicationTypeScreen()
        case .medicationStrength: MedicationStrengthScreen()
        case .medicationSchedule: MedicationScheduleScreen()
        case .medicationStart: MedicationStartScreen()
        case .medicationPills: MedicationPillsScreen()
        case .medicationReview: MedicationReviewScreen()
        case .medicationWatch: MedicationWatchScreen()
        case .reason: ReasonScreen()
        case .spaceType: SpaceTypeScreen()
        case .routineList: RoutineListScreen()
        case .placeDose: PlaceDoseScreen()
        case .anchorTime: AnchorTimeScreen()
        case .addCap: AddCapScreen()
        case .screwOn: ScrewOnScreen()
        case .capTutorial: CapTutorialScreen()
        case .trustedContact: TrustedContactScreen()
        case .processing: ProcessingScreen()
        case .putItThere: PlaceBottleScreen()
        case .fixModel: SheetHost { FixModelSheet() }
        case .reminder: StandaloneSettingsPage { ReminderSettingsView() }
        case .support:
            StandaloneSettingsPage {
                VStack(alignment: .leading, spacing: DS.Space.sectionGap) {
                    SupportSettingsPage(kind: .trustedContact)
                    SupportSettingsPage(kind: .prescriber)
                    SupportSettingsPage(kind: .checkInReminders)
                    SupportSettingsPage(kind: .reason)
                    SupportSettingsPage(kind: .ageRange)
                }
            }
        case .moodCheckIn, .moodFactors, .moodConfirm: CheckInScreen(source: "debug")
        case .weekSoFar: WeekSoFarScreen()
        case .dayDetail: DayDetailScreen(start: Date())
        case .phaseSheet: SheetHost { PhaseSheet() }
        case .thisWeek: WeekCardsList()
        case .feelingNothing: SheetHost { FeelingNothingSheet() }
        case .prescriberSummary: PrescriberSummaryScreen()
        default: PlannedScreenView(route: route)
        }
    }
}
