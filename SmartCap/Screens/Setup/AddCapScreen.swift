import AchooDesignSystem
import SwiftUI
import UIKit

/// P1–P7 and E1–E4: finding and pairing the cap, in the order Oura pairs a
/// ring: connect, select, your cap, connecting, connected. Everything is
/// faked; the debug menu picks what the cap does. Every picture is a named
/// slot for the user's own artwork.
struct AddCapScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @State private var isClosing = false

    var body: some View {
        let step = model.capSetup.step

        CapFrame(isDark: false, onBack: back(from: step)) {
            Group {
                switch step {
                case .entry, .searching: connect(searching: step == .searching)
                case .available:
                    if model.capSetup.found.count > 1 { select } else { connect(found: true) }
                case .hold: yourCap(connecting: false)
                case .pairing: yourCap(connecting: true)
                case .paired: paired
                case .cantFind: CantFindCap()
                case .bluetoothOff: bluetooth(denied: false)
                case .bluetoothDenied: bluetooth(denied: true)
                case .failed: trouble
                }
            }
            .transition(.opacity)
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

    /// The bar's back chevron: one step back, or out of the cap setup.
    private func back(from step: CapStep) -> (() -> Void)? {
        switch step {
        case .entry:
            return { if !model.path.isEmpty { model.path.removeLast() } }
        case .hold, .failed:
            return { model.setCapStep(model.capSetup.found.count > 1 ? .available : .entry) }
        case .pairing, .paired:
            return nil
        default:
            return { model.setCapStep(.entry) }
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
            // One cap nearby: straight to it, no list to choose from.
            if model.capSetup.found.count == 1, await wait(0.6) {
                model.capSetup.chosen = model.capSetup.found.first?.serial
                model.setCapStep(.hold)
            }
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

    /// Connect your cap: press the top, then Connect. The search runs here too.
    private func connect(searching: Bool = false, found: Bool = false) -> some View {
        CapLightStep(
            art: ArtName.capConnect,
            title: "Connect your cap",
            line: "Press the top of your cap until the light pulses, and check Bluetooth is on."
        ) { EmptyView() } extra: { EmptyView() } actions: {
            if searching {
                CapWorkingRow(text: "Looking for your cap")
                QuietLink(title: "I can't see my cap") { model.setCapStep(.cantFind) }
            } else if found {
                CapWorkingRow(text: "Found your cap")
                Color.clear.frame(height: BrandSize.touch)
            } else {
                PrimaryButton("Connect") { model.searchForCap() }
                QuietLink(title: "Don't have a cap yet?") { isClosing = true }
            }
        }
    }

    /// Select your cap: one row per cap found, closest first.
    private var select: some View {
        let caps = model.capSetup.found.sorted { $0.signal > $1.signal }
        return CapListStep(title: "Select your cap") {
            VStack(spacing: BrandSpace.tight) {
                ForEach(Array(caps.enumerated()), id: \.element.id) { index, cap in
                    Button {
                        Haptics.play(.select)
                        model.log.record("cap_chosen", ["serial": cap.serial])
                        model.capSetup.chosen = cap.serial
                        model.setCapStep(.hold)
                    } label: {
                        HStack(spacing: BrandSpace.small) {
                            ArtSlot(name: ArtName.capCard, size: 52)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("SmartCap").achooTypography(BrandType.fieldValue)
                                Text(index == 0 ? "\(cap.serial) · Closest" : cap.serial).secondaryStyle()
                            }
                            Spacer(minLength: BrandSpace.tight)
                            Image(systemName: "chevron.right")
                                .foregroundStyle(DS.Colour.inkTertiary)
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(DS.Colour.ink)
                        .padding(BrandSpace.medium)
                        .capCard()
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("SmartCap \(cap.serial)\(index == 0 ? ", closest" : "")")
                }
            }
        } actions: {
            QuietLink(title: "My cap isn't shown") { model.setCapStep(.cantFind) }
        }
    }

    /// Your cap, then Connecting: the same screen, the picture inside a turning ring.
    private func yourCap(connecting: Bool) -> some View {
        let serial = model.capSetup.chosen ?? model.capSetup.found.first?.serial ?? ""
        return CapLightStep(
            art: ArtName.capYours,
            title: "SmartCap",
            line: serial,
            isFaded: connecting
        ) {
            if connecting { ConnectingRing() }
        } extra: { EmptyView() } actions: {
            if connecting {
                CapWorkingRow(text: "Connecting")
                Color.clear.frame(height: BrandSize.touch)
            } else {
                PrimaryButton("Connect") { model.setCapStep(.pairing) }
                QuietLink(title: "This is not my cap") {
                    model.setCapStep(model.capSetup.found.count > 1 ? .available : .cantFind)
                }
            }
        }
    }

    private var paired: some View {
        CapLightStep(
            art: ArtName.capPaired,
            title: "Your cap is connected",
            line: "Next, put it on your bottle."
        ) { EmptyView() } extra: { EmptyView() } actions: {
            PrimaryButton("Continue") {
                model.capSetup.fit = .screw
                model.push(.screwOn)
            }
            Color.clear.frame(height: BrandSize.touch)
        }
    }

    private func bluetooth(denied: Bool) -> some View {
        CapLightStep(
            art: ArtName.capBluetooth,
            title: denied ? "SmartCap needs Bluetooth access" : "Turn on Bluetooth",
            line: denied ? "Allow it in Settings to connect your cap." : "Your cap talks to your phone over Bluetooth."
        ) { EmptyView() } extra: { EmptyView() } actions: {
            PrimaryButton("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            if denied {
                QuietLink(title: "Set up later") { model.setUpCapLater() }
            } else {
                Color.clear.frame(height: BrandSize.touch)
            }
        }
    }

    private var trouble: some View {
        CapLightStep(
            art: ArtName.capTrouble,
            title: "Trouble connecting",
            line: "Keep your phone close to your cap and try again."
        ) { EmptyView() } extra: { EmptyView() } actions: {
            PrimaryButton("Try again") { model.setCapStep(.pairing) }
            QuietLink(title: "Set up later") { model.setUpCapLater() }
        }
    }
}

/// A list step: a centred title and line at the top, rows, a link at the bottom.
struct CapListStep<Content: View, Actions: View>: View {
    let title: String
    var line: String?
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: BrandSpace.medium) {
                    OnboardingTitle(title: title, message: line)
                    content
                }
                .padding(.horizontal, Metrics.margin)
                .padding(.top, BrandSpace.page)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 4) { actions }
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, 8)
        }
    }
}

private extension View {
    /// The white card with a hairline border used for the cap rows.
    func capCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
        return background(DS.Colour.card, in: shape)
            .overlay { shape.strokeBorder(BrandColor.cardBorder) }
            .contentShape(shape)
    }
}

/// A dashed ring that turns slowly around the cap's picture while it connects.
private struct ConnectingRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isTurning = false

    var body: some View {
        Circle()
            .stroke(DS.Colour.inkTertiary, style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [12, 10]))
            .frame(width: 230, height: 230)
            .rotationEffect(.degrees(isTurning ? 360 : 0))
            .animation(reduceMotion ? nil : .linear(duration: 8).repeatForever(autoreverses: false), value: isTurning)
            .onAppear { isTurning = true }
            .accessibilityHidden(true)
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
        CapListStep(title: "Can't find your cap", line: "What do you see on your cap?") {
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
                            .foregroundStyle(DS.Colour.ink)
                            .frame(minHeight: BrandSize.touch)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(open == index ? "Hides the fix" : "Shows the fix")

                        if open == index {
                            Text(row.fix)
                                .secondaryStyle()
                                .fixedSize(horizontal: false, vertical: true)
                            PrimaryButton("Search again") { model.searchForCap() }
                        }
                    }
                    .padding(.horizontal, BrandSpace.medium)
                    .padding(.vertical, BrandSpace.tight)
                    .capCard()
                }
            }
            .animation(DS.Motion.springStandard, value: open)
        } actions: {
            QuietLink(title: "Set up later") { model.setUpCapLater() }
        }
    }
}
