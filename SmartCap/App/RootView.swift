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
                ProgressLine(value: progress)
                    // Sits in the gap under the status bar, clear of the back button.
                    .offset(y: -5)
                    .transition(.opacity)
            }
        }
        .animation(.cap, value: route)
        .safeAreaInset(edge: .bottom, alignment: .trailing, spacing: 0) {
            controllerButton
        }
        .fullScreenCover(isPresented: $model.isScanPresented) {
            ScanScreen()
                .environment(model)
                .safeAreaInset(edge: .bottom, alignment: .trailing, spacing: 0) { controllerButton }
                .sheet(isPresented: debugMenuBinding(overScan: true)) {
                    DebugMenu().environment(model)
                }
        }
        .sheet(isPresented: debugMenuBinding(overScan: false)) {
            DebugMenu().environment(model)
        }
        .background {
            if PrototypeControls.isAvailable {
                DebugGestureInstaller { model.isDebugMenuPresented = true }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .debugShake)) { _ in
            if PrototypeControls.isAvailable {
                model.isDebugMenuPresented = true
            }
        }
        .onOpenURL { model.handle(url: $0) }
        .onChange(of: model.debug, initial: true) {
            model.applyDebugSettings()
        }
        // Keep light controls on tan even when the navy header needs a light system status bar.
        .environment(\.colorScheme, .light)
        .preferredColorScheme(route == .welcome || route == .pairing || route == .home ? .dark : .light)
    }

    /// The prototype's "Controls" button. It only exists in DEBUG builds, or
    /// behind the prototype flag: see `PrototypeControls`.
    @ViewBuilder
    private var controllerButton: some View {
        if PrototypeControls.isAvailable {
            AchooAction("Controls", style: .quiet, compact: true, fullWidth: false) {
                model.isDebugMenuPresented = true
            }
            .accessibilityLabel("Open state controller")
            .padding(.trailing, 12)
            .padding(.bottom, 4)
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
            .toolbarVisibility(route == .home ? .hidden : .automatic, for: .navigationBar)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(route == .home || route == .scanComplete)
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
        case .home: HomeScreen()
        default: PlannedScreenView(route: route)
        }
    }
}
