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
        .tint(route.isInverted ? .white : .black)
        .overlay(alignment: .top) {
            if let progress = route.progress {
                ProgressLine(value: progress)
                    .inverted(route.isInverted)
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
                .sheet(isPresented: debugMenuBinding(overScan: true), onDismiss: model.applyPendingPrototypeScenario) {
                    DebugMenu().environment(model)
                }
        }
        .sheet(isPresented: debugMenuBinding(overScan: false), onDismiss: model.applyPendingPrototypeScenario) {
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
        // Colours come from the palette, so this only steers system chrome:
        // a light status bar and back button on the inverted screens.
        .preferredColorScheme(route.isInverted ? .dark : .light)
    }

    /// The prototype's "Controls" button. It only exists in DEBUG builds, or
    /// behind the prototype flag: see `PrototypeControls`.
    @ViewBuilder
    private var controllerButton: some View {
        if PrototypeControls.isAvailable {
            Button { model.isDebugMenuPresented = true } label: {
                Label("Controls", systemImage: "slider.horizontal.3")
                    .font(.caption.weight(.medium))
                    .padding(12)
                    .foregroundStyle(.black)
                    .background(.white, in: Capsule())
                    .overlay(Capsule().strokeBorder(.gray.opacity(0.4)))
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
            get: { model.isDebugMenuPresented && model.isScanPresented == overScan && (overScan || model.bottlePhase == nil) },
            set: { if !$0 { model.isDebugMenuPresented = false } }
        )
    }
}

/// Maps a route to its screen, and records the screen view.
struct RouteView: View {
    @Environment(OnboardingModel.self) private var model
    let route: Route

    var body: some View {
        screen
            .inverted(route.isInverted)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(route == .home || route == .scanComplete)
            .onAppear {
                model.log.record("screen_view", ["screen": route.rawValue])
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
        case .routineLocation: RoutineLocationScreen()
        case .scanChoice: ScanChoiceScreen()
        case .roomSuggestion: RoomSuggestionScreen()
        case .scanReady: ScanReadyScreen()
        case .scanHold: ScanHoldScreen()
        case .scanComplete: ScanCompleteScreen()
        case .spot: RecommendedSpotScreen()
        case .space: SpaceScreen()
        case .placeBottle: PlaceBottleScreen()
        case .home: HomeScreen()
        }
    }
}
