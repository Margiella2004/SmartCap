import AchooDesignSystem
import SwiftUI
import UIKit

/// P1–P7 and E1–E4: finding and pairing the cap. Everything is faked; the
/// debug menu picks what the cap does.
struct AddCapScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @State private var isClosing = false

    var body: some View {
        let step = model.capSetup.step

        Group {
            if step.isError {
                CapFrame(isDark: true, onBack: step.previous.map { previous in { model.setCapStep(previous) } }) {
                    Group {
                        switch step {
                        case .cantFind: CantFindCap()
                        case .bluetoothOff: bluetooth(denied: false)
                        case .bluetoothDenied: bluetooth(denied: true)
                        default: failed
                        }
                    }
                    .transition(.opacity)
                }
            } else {
                photoStep(step)
                    .toolbarVisibility(.hidden, for: .navigationBar)
            }
        }
        .animation(DS.Motion.fadeIn, value: step)
        .task(id: step) { await run(step) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.returnedFromSettings() }
        }
        .onAppear {
            if let state = model.pendingState, let match = CapStep.allCases.first(where: { state.hasPrefix($0.code) }) {
                model.pendingState = nil
                model.setCapStep(match)
            }
        }
        .alert("Stop setting up your cap?", isPresented: $isClosing) {
            Button("Keep going", role: .cancel) {}
            Button("Set up later") { model.setUpCapLater() }
        }
    }

    /// The fake timings for the steps that move on by themselves.
    private func run(_ step: CapStep) async {
        func wait(_ seconds: Double) async -> Bool {
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return false }
            return model.capSetup.step == step
        }
        switch step {
        case .searching:
            let never = model.debug.capFlow.search == .neverFound
            if await wait(never ? OnboardingModel.capTimeout : OnboardingModel.capSearchTime) {
                model.capSearchFinished()
            }
        case .available:
            // One cap nearby: no list to choose from.
            if model.capSetup.found.count == 1, await wait(0.6) { model.setCapStep(.pairing) }
        case .pairing:
            let fails = model.debug.capFlow.pairingFails
            if await wait(fails ? OnboardingModel.capTimeout : (model.capSetup.isRepairing ? 1 : 2)) {
                model.capPairingFinished()
            }
        case .paired:
            // Connected: on to the bottle without another tap.
            if await wait(1.4), model.currentRoute == .addCap {
                model.capSetup.fit = .screw
                model.push(.screwOn)
            }
        default:
            break
        }
    }

    // MARK: Steps

    /// Press the top, hold the phone to it, connected: one photo each.
    @ViewBuilder
    private func photoStep(_ step: CapStep) -> some View {
        switch step {
        case .entry, .press, .searching:
            CapPhotoStep(
                art: ArtName.capPress,
                title: "Press the top of your cap",
                line: "Press the top of your cap until the light pulses, and make sure Bluetooth is on.",
                onBack: { if !model.path.isEmpty { model.path.removeLast() } }
            ) {
                if step == .searching {
                    CapWorkingRow(text: "Looking for your cap")
                    QuietLink(title: "I can't see my cap") { model.setCapStep(.cantFind) }
                } else {
                    PrimaryButton("Connect") { model.searchForCap() }
                    noCapLink
                }
            }
        case .available:
            if model.capSetup.found.count > 1 {
                available
            } else {
                CapPhotoStep(
                    art: ArtName.capPress, title: "Press the top of your cap",
                    line: "Press the top of your cap until the light pulses, and make sure Bluetooth is on.",
                    onBack: { model.setCapStep(.entry) }
                ) {
                    CapWorkingRow(text: "Found your cap")
                }
            }
        case .hold, .pairing:
            CapPhotoStep(
                art: ArtName.capTap,
                title: "Connect your cap",
                line: "Hold the top of your phone against your cap, then connect.",
                onBack: { model.setCapStep(.entry) }
            ) {
                if step == .pairing {
                    CapWorkingRow(text: "Connecting")
                } else {
                    PrimaryButton("Connect") { model.setCapStep(.pairing) }
                    noCapLink
                }
            }
        default:
            CapPhotoStep(
                art: ArtName.capConnected,
                title: "Your cap is connected",
                line: "Next, put it on your bottle.",
                onBack: nil
            ) {
                PrimaryButton("Continue") {
                    model.capSetup.fit = .screw
                    model.push(.screwOn)
                }
                Color.clear.frame(height: BrandSize.touch)
            }
        }
    }

    private var noCapLink: some View {
        Button { isClosing = true } label: {
            Text("Don't have a cap yet?")
                .achooTypography(BrandType.action)
                .foregroundStyle(DS.Colour.ink)
                .frame(maxWidth: .infinity, minHeight: BrandSize.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var available: some View {
        let caps = model.capSetup.found.sorted { $0.signal > $1.signal }
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: BrandSpace.small) {
                    CapBackButton { model.setCapStep(.entry) }
                    OnboardingTitle(title: "Choose your cap")
                    ForEach(Array(caps.enumerated()), id: \.element.id) { index, cap in
                        Button {
                            Haptics.play(.select)
                            model.log.record("cap_chosen", ["serial": cap.serial])
                            model.setCapStep(.hold)
                        } label: {
                            HStack(spacing: BrandSpace.small) {
                                ArtSlot(name: ArtName.capCard, size: 52)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("SmartCap").achooTypography(BrandType.fieldValue)
                                    Text(cap.serial).secondaryStyle()
                                    if index == 0 { Text("Closest").captionStyle() }
                                }
                                Spacer(minLength: BrandSpace.tight)
                                Image(systemName: "chevron.right").accessibilityHidden(true)
                            }
                            .foregroundStyle(DS.Colour.ink)
                            .padding(BrandSpace.medium)
                            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous)
                                    .strokeBorder(index == 0 ? DS.Colour.ink : DS.Colour.line, lineWidth: index == 0 ? 2 : 1)
                            }
                            .contentShape(RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityLabel("SmartCap \(cap.serial)\(index == 0 ? ", closest" : "")")
                    }
                }
                .padding(.horizontal, Metrics.margin)
            }
            QuietLink(title: "I can't see my cap") { model.setCapStep(.cantFind) }
                .padding(.bottom, 8)
        }
        .background(CapPhotoStep<EmptyView>.paper.ignoresSafeArea())
    }

    private func bluetooth(denied: Bool) -> some View {
        CapDarkStep(
            art: ArtName.capBluetooth,
            title: denied ? "SmartCap needs Bluetooth access" : "Turn on Bluetooth",
            line: denied ? "Allow it in Settings to connect your cap." : "Your cap talks to your phone over Bluetooth."
        ) {
            EmptyView()
        } actions: {
            CapButton("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            if denied {
                QuietLink(title: "Set up later", onDark: true) { model.setUpCapLater() }
            }
        }
    }

    private var failed: some View {
        CapDarkStep(
            art: ArtName.capFailed,
            title: "We couldn't pair your cap",
            line: "Press the top of your cap and try again."
        ) {
            EmptyView()
        } actions: {
            CapButton("Try again") { model.setCapStep(.press) }
            QuietLink(title: "Get help", onDark: true) { model.setCapStep(.cantFind) }
        }
    }
}

/// The round back button on the cap photo screens.
struct CapBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(Color(red: 0.27, green: 0.37, blue: 0.56), in: Circle())
                .frame(width: BrandSize.touch, height: BrandSize.touch, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Back")
    }
}

/// A spinner and a line, where the button would be, while the cap is busy.
struct CapWorkingRow: View {
    let text: String

    var body: some View {
        HStack(spacing: BrandSpace.small) {
            ThinSpinner(size: 22, lineWidth: 2, colour: DS.Colour.ink)
            Text(text)
                .achooTypography(BrandType.action)
                .foregroundStyle(DS.Colour.ink)
        }
        .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight)
        .accessibilityElement(children: .combine)
    }
}

/// A cap screen built around a photo: the photo across the top, a round back
/// button over it, then the title, one line, and the actions at the bottom.
struct CapPhotoStep<Actions: View>: View {
    /// The photos' own background, so their edges disappear into the screen.
    static var paper: Color { Color(red: 242 / 255, green: 238 / 255, blue: 232 / 255) }

    let art: String
    let title: String
    let line: String
    var onBack: (() -> Void)?
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .frame(height: 330)
                .overlay(alignment: .topLeading) {
                    if let onBack { CapBackButton(action: onBack).padding(.leading, Metrics.margin) }
                }

            OnboardingTitle(title: title, message: line)
                .padding(.top, 20)

            Spacer(minLength: BrandSpace.small)

            VStack(spacing: 4) { actions }
                .padding(.bottom, 4)
        }
        .padding(.horizontal, Metrics.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .top) {
            ZStack(alignment: .topTrailing) {
                Self.paper
                photo
            }
            .ignoresSafeArea()
        }
        .id(art)
        .transition(.opacity)
    }

    /// The photo keeps its drawn size and hugs the top right, as in the design.
    @ViewBuilder
    private var photo: some View {
        if let image = UIImage(named: art) {
            Image(uiImage: image)
                // The photo's left and bottom edges melt into the screen.
                .mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.16)],
                                   startPoint: .leading, endPoint: .trailing)
                        .mask {
                            LinearGradient(stops: [.init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
                                           startPoint: .top, endPoint: .bottom)
                        }
                }
                .padding(.top, art == ArtName.capConnected ? 47 : 0)
                .padding(.trailing, art == ArtName.capConnected ? 4 : 0)
                .accessibilityHidden(true)
        } else {
            ArtPanel(name: art).frame(height: 412)
        }
    }
}

/// E1: a checklist built from what the person sees on the cap.
private struct CantFindCap: View {
    @Environment(OnboardingModel.self) private var model
    @State private var open: Int?

    private let rows: [(title: String, fix: String)] = [
        ("No light", "Your cap may need charging. Charge it for 10 minutes, then try again."),
        ("A slow pulse", "It's ready. Move your phone closer and keep Bluetooth on."),
        ("A fast blink", "It's connected to another phone. Hold the top for 5 seconds to reset it."),
    ]

    var body: some View {
        CapDarkStep(title: "Can't find your cap", line: "What do you see on your cap?") {
            VStack(spacing: BrandSpace.tight) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    VStack(alignment: .leading, spacing: BrandSpace.small) {
                        Button {
                            Haptics.play(.select)
                            open = open == index ? nil : index
                        } label: {
                            HStack {
                                Text(row.title).achooTypography(BrandType.fieldValue)
                                Spacer()
                                Image(systemName: "chevron.down")
                                    .rotationEffect(.degrees(open == index ? 180 : 0))
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: BrandSize.touch)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(open == index ? "Hides the fix" : "Shows the fix")

                        if open == index {
                            Text(row.fix)
                                .achooTypography(BrandType.lead)
                                .opacity(0.8)
                                .fixedSize(horizontal: false, vertical: true)
                            CapButton("Search again") { model.searchForCap() }
                        }
                    }
                    .padding(BrandSpace.medium)
                    .background(DS.Colour.inverse.opacity(0.1), in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                }
            }
            .animation(DS.Motion.springStandard, value: open)
        } actions: {
            QuietLink(title: "Set up later", onDark: true) { model.setUpCapLater() }
        }
    }
}
