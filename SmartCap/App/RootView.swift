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
            if let line = route.usesCapFrame ? nil : (model.setupBars.map { ProgressLine(bars: $0) } ?? route.progress.map { ProgressLine(value: $0) }) {
                // In the nav bar's row, beside the back button. It stays put
                // while the steps slide underneath.
                line
                    .padding(.leading, model.path.isEmpty ? BrandSpace.page : 68)
                    .padding(.trailing, route.hasTopSkip ? 76 : BrandSpace.page)
                    .padding(.top, 18)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(.cap, value: route)
        .overlay(alignment: .trailing) { controllerButton }
        .sheet(isPresented: $model.isDebugMenuPresented) {
            DebugMenu().environment(model)
        }
        .sheet(isPresented: Binding(
            get: { model.isAnchorQuestionPresented && !model.isRoutineEditorPresented },
            set: { model.isAnchorQuestionPresented = $0 }
        )) {
            AnchorTimeSheet(offersNotNow: true, source: "routine").environment(model)
        }
        .sheet(item: $model.checkInRequest) { request in
            CheckInScreen(source: request.source, date: request.date)
                .environment(model)
                .presentationDetents([.large])
                .presentationCornerRadius(BrandRadius.sheet)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $model.isRoutineEditorPresented) {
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
        .overlay {
            // Presenting with the Afterlight game: the lock screen and after.
            if PrototypeControls.isAvailable, GameLink.shared.isOn { PresentationPhone() }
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
        if PrototypeControls.isAvailable, !StudyRunner.shared.isActive, !model.isCapturingScreens, !GameLink.shared.isOn {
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
}

/// Maps a route to its screen, and records the screen view.
struct RouteView: View {
    @Environment(OnboardingModel.self) private var model
    let route: Route
    @State private var appeared: Date?

    var body: some View {
        screen
            .toolbarVisibility(route == .home || route.usesCapFrame ? .hidden : .automatic, for: .navigationBar)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                if route != .home, route != .welcome, !model.path.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        BackCircle {
                            if !model.path.isEmpty { model.path.removeLast() }
                        }
                        .accessibilityIdentifier("nav.back")
                    }
                }
                if let name = model.setup.medication.name, route != .home, route != .welcome, !model.path.isEmpty, route.progress == nil, !route.isSetupStep {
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
        case .home: MainTabScreen().id(model.appMapResetCount)
        case .scanIntro: ScanIntroScreen()
        case .scanCheck: ScanCheckScreen()
        case .refillIntro: RefillIntroScreen()
        case .contactIntro: ContactIntroScreen()
        case .refillMethod:
            RefillMethodScreen(onSkip: nil) { area in
                model.pharmacySearchArea = area
                model.push(.pharmacyResults)
            }
        case .pharmacyResults:
            PharmacyResultsScreen(area: model.pharmacySearchArea) { model.finishRefillSetupInOnboarding() }
        case .addMedication: AddMedicationScreen()
        case .labelScan: LabelScanScreen()
        case .medicationType: MedicationTypeScreen()
        case .medicationStrength: MedicationStrengthScreen()
        case .medicationReview: MedicationReviewScreen()
        case .routineIntro: RoutineIntroScreen()
        case .routineList: RoutineListScreen()
        case .roomSpot: RoomSpotScreen()
        case .addCap: AddCapScreen()
        case .screwOn: ScrewOnScreen()
        case .capTutorial: CapTutorialScreen()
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
        case .phaseSheet: SheetHost { PhaseSheet() }
        case .thisWeek: WeekCardsList()
        case .feelingNothing: SheetHost { FeelingNothingSheet() }
        default: PlannedScreenView(route: route)
        }
    }
}
