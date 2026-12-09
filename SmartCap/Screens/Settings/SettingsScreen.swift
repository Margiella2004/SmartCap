import AchooDesignSystem
import SwiftUI

/// Cap settings. The 3D cap stays at the top; the list under it gives way to a
/// detail page, and the camera flies to the part that page is about.
struct SettingsScreen: View {
    @Environment(OnboardingModel.self) var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Page: Hashable {
        case light, sound
        case medication, timeOfDay, lockScreenName
        case pauseLength, quietHours
        case pillsLeft, refillWarning
        case spot, routine
        case capName, firmware, serial

        /// Which part of the cap the camera goes to.
        var view: CapScene.View {
            switch self {
            case .sound: .grilleView
            case .light: .ringView
            case .capName, .firmware, .serial: .baseView
            default: .defaultView
            }
        }
    }

    private enum Confirmation: String, Identifiable {
        case newBottle, redoScan, removeCap, deleteData
        var id: String { rawValue }
    }

    @State var cap = CapScene()
    @State private var page: Page?
    @State private var confirmation: Confirmation?
    @State private var lastDragX: CGFloat = 0
    @State private var isRinging = false

    var dose: DoseStore { model.dose }
    var settings: CapSettings { dose.state.settings }
    private var isConnected: Bool { dose.state.isCapConnected }

    static let firmware = "1.0.3"
    static let serial = "SC-0042-KT"

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                if let page {
                    ScrollView {
                        detail(page)
                            .padding(.horizontal, BrandSpace.page)
                            .padding(.top, BrandSpace.small)
                            .padding(.bottom, 40)
                    }
                    .transition(pageTransition(edge: .trailing))
                    .id(page)
                } else {
                    ScrollView {
                        list
                            .padding(.horizontal, BrandSpace.page)
                            .padding(.bottom, 40)
                    }
                    .transition(pageTransition(edge: .leading))
                }
            }
            .background(BrandColor.brandBase)
        }
        .background { AchooBackdrop(.brand) }
        .foregroundStyle(DS.Colour.ink)
        .tint(DS.Colour.ink)
        .navigationBarBackButtonHidden(true)
        .toolbar(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: back) {
                    Image(systemName: "chevron.left").fontWeight(.semibold)
                        .foregroundStyle(BrandColor.onBrand)
                }
                .accessibilityLabel(page == nil ? "Back" : "Back to settings")
            }
        }
        .onAppear {
            cap.setReduceMotion(reduceMotion)
            applySettingsToCap()
            cap.resume()
        }
        .onDisappear { cap.pause() }
        .onChange(of: reduceMotion) { _, value in cap.setReduceMotion(value) }
        .onChange(of: settings) { _, _ in applySettingsToCap() }
        .onChange(of: isConnected) { _, connected in
            if !connected, page == .light || page == .sound { back() }
        }
        .alert(item: $confirmation) { confirmation in
            alert(for: confirmation)
        }
    }

    private func pageTransition(edge: Edge) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
    }

    // MARK: Header

    private var header: some View {
        Cap3DView(cap: cap)
            .frame(height: page == nil ? 260 : 220)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        guard page == nil else { return }
                        cap.turn(by: Float(value.translation.width - lastDragX) * 0.012)
                        lastDragX = value.translation.width
                    }
                    .onEnded { _ in
                        lastDragX = 0
                        if page == nil { cap.endTurn() }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel("Your cap, in 3D")
            .accessibilityHint(page == nil ? "Drag left or right to turn it" : "")
            .accessibilityAddTraits(.isImage)
    }

    // MARK: Moving between the list and a page

    func open(_ page: Page) {
        Haptics.play(.buttonPress)
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
            self.page = page
        }
        cap.fly(to: page.view)
        cap.setWaving(page == .sound)
    }

    private func back() {
        guard page != nil else {
            dismiss()
            return
        }
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
            page = nil
        }
        cap.setWaving(false)
        cap.fly(to: .defaultView)
    }

    func applySettingsToCap() {
        cap.setBrightness([0.3, 0.65, 1][min(max(settings.brightness, 0), 2)])
        cap.setLightPattern(isConnected ? settings.lightPattern : .off)
        cap.setWaveScale([0.6, 1, 1.4][min(max(settings.volume, 0), 2)])
    }

    // MARK: Main list

    private var statusLine: String {
        guard isConnected else { return "Not connected" }
        return "Connected · \(model.cap?.batteryPercent ?? 82)% battery"
    }

    var capName: String {
        settings.capName ?? "\(dose.state.roomName) cap"
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            AchooText("Your cap", BrandType.hero)
                .accessibilityAddTraits(.isHeader)
            Text(statusLine).secondaryStyle()
                .padding(.top, BrandSpace.micro)

            if !isConnected {
                SettingsGroup {
                    SettingsRow(title: "Reconnect", value: "Look for your cap again") {
                        Haptics.play(.buttonPress)
                        dose.setCapConnected(true)
                    }
                }
                .padding(.top, BrandSpace.panel)
            }

            section("Appearance") {
                SettingsRow(
                    title: "Light",
                    value: isConnected
                        ? "\(settings.lightPattern.title) · \(CapSettings.brightnessLabels[settings.brightness])"
                        : "Unavailable",
                    isEnabled: isConnected
                ) { open(.light) }
                SettingsRow(
                    title: "Sound",
                    value: isConnected
                        ? "\(settings.tone.title) · \(CapSettings.volumeLabels[settings.volume])"
                        : "Unavailable",
                    isEnabled: isConnected
                ) { open(.sound) }
            }

            section("Dose") {
                SettingsRow(title: "Medication", value: dose.state.medicationName) { open(.medication) }
                SettingsRow(
                    title: "Time of day",
                    value: "\(dose.state.window.label) · \(dose.state.window.rangeText)"
                ) { open(.timeOfDay) }
                SettingsRow(
                    title: "Medication name on lock screen",
                    value: settings.showNameOnLockScreen ? "On" : "Off"
                ) { open(.lockScreenName) }
            }

            section("Alerts") {
                SettingsRow(title: "Pause length", value: "\(settings.pauseMinutes) minutes") { open(.pauseLength) }
                SettingsRow(title: "Quiet hours", value: settings.quietHoursText) { open(.quietHours) }
            }

            section("Bottle") {
                SettingsRow(title: "Pills left", value: "\(dose.state.pillsLeft)") { open(.pillsLeft) }
                SettingsRow(
                    title: "Refill warning",
                    value: "At \(MedicationDetailsScreen.refillWarningAt) left"
                ) { open(.refillWarning) }
            }
            SettingsPlusRow(
                title: "New bottle",
                detail: "Move your cap to a new bottle and reset the count"
            ) { confirmation = .newBottle }

            section("Your space") {
                SettingsRow(title: "Your spot", value: dose.state.spotName) { open(.spot) }
                SettingsRow(title: "Routine", value: "\(model.activityCount) activities") { open(.routine) }
            }
            SettingsPlusRow(
                title: "Redo the scan",
                detail: "Map your space again if you've moved things"
            ) { confirmation = .redoScan }

            section("Find my bottle") {
                SettingsRow(
                    title: "Ring cap",
                    value: isRinging ? "Ringing…" : "Plays a sound until you find it",
                    showsChevron: false,
                    isEnabled: isConnected
                ) { ringCap() }
            }

            section("Device") {
                SettingsRow(title: "Cap name", value: capName) { open(.capName) }
                SettingsRow(title: "Firmware", value: Self.firmware) { open(.firmware) }
                SettingsRow(title: "Serial number", value: Self.serial) { open(.serial) }
            }

            VStack(spacing: 0) {
                LinkButton("Remove cap") { confirmation = .removeCap }
                LinkButton("Delete my data") { confirmation = .deleteData }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
        }
    }

    private func section<Rows: View>(_ title: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.small) {
            AchooText(title, BrandType.section)
                .accessibilityAddTraits(.isHeader)
            SettingsGroup(content: rows)
        }
        .padding(.top, DS.Space.sectionGap)
    }

    private func ringCap() {
        Haptics.play(.buttonPress)
        dose.ringCap()
        TonePlayer.shared.play(settings.tone, volume: settings.volume)
        isRinging = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            isRinging = false
        }
    }

    // MARK: Confirmations

    private func alert(for confirmation: Confirmation) -> Alert {
        switch confirmation {
        case .newBottle:
            Alert(
                title: Text("Start a new bottle?"),
                message: Text("Move your cap to the new bottle. The count goes back to 30 pills."),
                primaryButton: .default(Text("Reset the count")) { model.updatePillCount(30) },
                secondaryButton: .cancel()
            )
        case .redoScan:
            Alert(
                title: Text("Redo the scan?"),
                message: Text("You'll map your space again and pick a spot for your bottle."),
                primaryButton: .default(Text("Start the scan")) { model.jump(to: .scanReady) },
                secondaryButton: .cancel()
            )
        case .removeCap:
            Alert(
                title: Text("Remove this cap?"),
                message: Text("Your history stays. You can pair a cap again from Home."),
                primaryButton: .destructive(Text("Remove cap")) {
                    model.cap = nil
                    model.savePairedCapFromHome()
                    dismiss()
                },
                secondaryButton: .cancel()
            )
        case .deleteData:
            Alert(
                title: Text("Delete your data?"),
                message: Text("This removes your routine, your space, your history and your settings from this phone. It can't be undone."),
                primaryButton: .destructive(Text("Delete my data")) { model.reset() },
                secondaryButton: .cancel()
            )
        }
    }
}

// MARK: List pieces

/// A white rounded group of rows, with dividers between them.
struct SettingsGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        _VariadicView.Tree(DividedRows()) { content }
            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card))
            .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card))
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(BrandColor.cardBorder) }
    }

    private struct DividedRows: _VariadicView_MultiViewRoot {
        func body(children: _VariadicView.Children) -> some View {
            VStack(spacing: 0) {
                ForEach(children) { child in
                    child
                    if child.id != children.last?.id {
                        Rectangle().fill(DS.Colour.line).frame(height: 1)
                            .padding(.leading, BrandSpace.panel)
                    }
                }
            }
        }
    }
}

/// A 64pt row: a title, its current value under it, and a chevron.
struct SettingsRow: View {
    let title: String
    var value: String?
    var showsChevron = true
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(isEnabled ? DS.Colour.ink : DS.Colour.inkTertiary)
                    if let value {
                        Text(value)
                            .achooTypography(BrandType.lead)
                            .foregroundStyle(isEnabled ? DS.Colour.inkSecondary : DS.Colour.inkTertiary)
                            .lineLimit(2)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(DS.Colour.inkTertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, BrandSpace.panel)
            .padding(.vertical, BrandSpace.tight)
            .frame(maxWidth: .infinity, minHeight: value == nil ? DS.Space.rowHeightCompact : DS.Space.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .disabled(!isEnabled)
        .accessibilityElement(children: .combine)
    }
}

/// A row on its own card that starts something: a plus, a title and one line.
struct SettingsPlusRow: View {
    let title: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BrandSpace.small) {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .medium))
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).achooTypography(BrandType.fieldValue)
                    Text(detail)
                        .achooTypography(BrandType.lead)
                        .foregroundStyle(DS.Colour.inkSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(DS.Colour.ink)
            .padding(.horizontal, BrandSpace.panel)
            .padding(.vertical, BrandSpace.small)
            .frame(maxWidth: .infinity, minHeight: DS.Space.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card))
        .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card))
        .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(BrandColor.cardBorder) }
        .padding(.top, DS.Space.cardGap)
        .accessibilityElement(children: .combine)
    }
}

/// The row's background goes to the divider colour while it is pressed.
struct SettingsRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? DS.Colour.line : Color.clear)
    }
}
