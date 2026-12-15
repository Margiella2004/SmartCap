import AchooDesignSystem
import SwiftUI

/// B1 to B4. The connection screen changes in place:
/// a large centred product, a big light title, a line or two of instruction, a
/// full-width button and a quiet link.
struct PairingScreen: View {
    var onComplete: (() -> Void)? = nil
    var onSkip: (() -> Void)? = nil

    @Environment(OnboardingModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var sheet: PairingSheet?

    var body: some View {
        let phase = model.pairingPhase
        let isBluetoothOff = phase == .connecting && model.pairingStatus == .bluetoothOff

        IllustratedScreen(title: title, message: message, surface: .brand, illustrationHeight: 0.46) {
            PairingArt(ring: ringMode(isBluetoothOff: isBluetoothOff), light: light(isBluetoothOff: isBluetoothOff))
        } content: {
            switch phase {
            case .connected:
                DeviceCard(cap: model.cap ?? CapInfo(pillCount: model.pillCount, batteryPercent: 100))
                    .transition(.opacity.combined(with: .offset(y: 12)))
            case .notFound:
                VStack(alignment: .leading, spacing: 16) {
                    IconRow(systemImage: "iphone", text: "Keep your phone close to the cap")
                    IconRow(systemImage: "hand.tap", text: "Press the top until the light pulses")
                    IconRow(systemImage: "dot.radiowaves.left.and.right", text: "Check that Bluetooth is on")
                }
                .transition(.opacity)
            case .ready, .connecting:
                EmptyView()
            }
        } footer: {
            footer(isBluetoothOff: isBluetoothOff)
        }
        .animation(.cap, value: phase)
        .animation(.cap, value: model.pairingStatus)
        .sheet(item: $sheet) { sheet in
            InfoSheet(
                message: sheet.message,
                buttonTitle: onSkip == nil ? "Continue without a cap" : "Close",
                onClose: { self.sheet = nil }
            ) {
                self.sheet = nil
                if let onSkip {
                    onSkip()
                } else {
                    model.continueWithoutCap()
                }
            }
        }
        .onChange(of: model.pairingStatus) { _, status in
            guard phase == .connecting else { return }
            AccessibilityNotification.Announcement(status.text).post()
        }
        .onChange(of: scenePhase) { _, newPhase in
            // Back from Settings: look again rather than leaving "Bluetooth is off" up.
            if newPhase == .active, isBluetoothOff {
                model.startPairing()
            }
        }
        .onDisappear {
            model.pairingScreenDisappeared()
        }
    }

    // MARK: Copy

    private var title: String {
        switch model.pairingPhase {
        case .ready: "Connect your cap"
        case .connecting: model.pairingStatus.text
        case .connected: "Your cap is connected"
        case .notFound: "We can't find your cap"
        }
    }

    private var message: String? {
        switch model.pairingPhase {
        case .ready: "Press the top of your cap until the light pulses, and make sure Bluetooth is on."
        case .connecting, .connected, .notFound: nil
        }
    }

    // MARK: Art

    private func ringMode(isBluetoothOff: Bool) -> OrbitRing.Mode {
        switch model.pairingPhase {
        case .ready, .notFound: .hidden
        case .connecting: isBluetoothOff ? .hidden : .orbiting
        case .connected: .closed
        }
    }

    private func light(isBluetoothOff: Bool) -> CapArt.Light {
        switch model.pairingPhase {
        case .ready: .pulsing(period: 2)
        case .connecting: isBluetoothOff ? .off : .pulsing(period: 0.7)
        case .connected: .steady
        case .notFound: .off
        }
    }

    // MARK: Footer

    /// The button and link slots always take the same space, so the product doesn't
    /// jump as the state changes.
    @ViewBuilder
    private func footer(isBluetoothOff: Bool) -> some View {
        switch model.pairingPhase {
        case .ready:
            PrimaryButton("Connect") { model.startPairing() }
            LinkButton("Don't have a cap yet?") { sheet = .noCap }
        case .connecting:
            if isBluetoothOff {
                PrimaryButton("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            } else {
                PrimaryButton("Connect") {}
                    .hidden()
                    .accessibilityHidden(true)
            }
            LinkButton("Cancel") { model.cancelPairing() }
        case .connected:
            PrimaryButton("Continue") {
                if let onComplete {
                    onComplete()
                } else {
                    model.advance()
                }
            }
            LinkButton("Cancel") {}
                .hidden()
                .accessibilityHidden(true)
        case .notFound:
            PrimaryButton("Try again") { model.startPairing() }
            LinkButton("Get help") { sheet = .help }
        }
    }
}

private enum PairingSheet: String, Identifiable {
    case noCap, help

    var id: String { rawValue }

    var message: String {
        switch self {
        case .noCap:
            "You can still set up your routine and your space. Pair your cap later from Home."
        case .help:
            "If your cap still won't connect, you can set up your routine and your space now. Pair your cap later from Home."
        }
    }
}

/// The bottle with the ring around it.
private struct PairingArt: View {
    let ring: OrbitRing.Mode
    let light: CapArt.Light

    var body: some View {
        GeometryReader { proxy in
            let diameter = min(proxy.size.width, proxy.size.height)
            ZStack {
                OrbitRing(mode: ring)
                    .frame(width: diameter, height: diameter)
                CapArt(style: .onBottle, light: light)
                    .frame(width: diameter * 0.58, height: diameter * 0.72)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.vertical, 4)
    }
}

/// Styled like Oura's "My devices": the name on one line, details in grey under it.
private struct DeviceCard: View {
    @Environment(\.palette) private var palette
    let cap: CapInfo

    var body: some View {
        HStack(spacing: 16) {
            CapArt(style: .capOnly, light: .steady)
                .frame(width: 52, height: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(cap.name)
                    .achooTypography(BrandType.action)
                Text("\(cap.pillCount) pills · Battery \(cap.batteryPercent)%")
                    .achooTypography(BrandType.body)
                    .foregroundStyle(palette.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.card, in: RoundedRectangle(cornerRadius: BrandRadius.card))
        .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(palette.hairline) }
        .accessibilityElement(children: .combine)
    }
}

/// A short message and one button, as a half-height sheet on a white background.
struct InfoSheet: View {
    let message: String
    let buttonTitle: String
    var onClose: (() -> Void)?
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let onClose {
                SheetCloseRow(action: onClose)
                    .padding(.trailing, -BrandSpace.small)
                    .padding(.bottom, -BrandSpace.medium)
            }
            ScrollView {
                Text(message)
                    .achooTypography(BrandType.section)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .scrollBounceBehavior(.basedOnSize)
            PrimaryButton(buttonTitle, action: action)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 36)
        .padding(.bottom, 12)
        .foregroundStyle(Palette.light.ink)
        .inverted(false)
        .presentationDetents([.height(280), .medium])
        .presentationCornerRadius(0)
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.light.paper)
        .preferredColorScheme(.light)
    }
}
