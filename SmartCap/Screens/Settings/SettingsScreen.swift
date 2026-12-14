import AchooDesignSystem
import SwiftUI

/// Settings: four rows (Profile, Alarm, Light, Your space), each leading to a
/// short list and then a detail page. The 3D cap shows only on the pages that
/// are about a part of it.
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
        case reminder
        case support(SupportSettingsPage.Kind)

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

    /// The four top-level rows.
    enum Section: String, Hashable {
        case profile = "Profile", alarm = "Alarm", light = "Light", space = "Your space"
    }

    /// True when Settings is a tab: the top level then has no back arrow.
    var isTab = false
    /// Opens straight into one of the four rows, for the bottle's control screen.
    var startsAt: Section?
    @State private var didStart = false

    private enum Confirmation: String, Identifiable {
        case newBottle, removeCap, deleteData
        var id: String { rawValue }
    }

    @State var cap = CapScene()
    @State private var page: Page?
    @State private var group: Section?
    @State private var confirmation: Confirmation?
    @State private var lastDragX: CGFloat = 0
    @State private var isRinging = false
    @State var pendingTimeOfDay: DoseTimeOfDay?
    @State private var showsSummary = false

    var dose: DoseStore { model.dose }
    var settings: CapSettings { dose.state.settings }
    private var isConnected: Bool { dose.state.isCapConnected }

    static let firmware = "1.0.3"
    static let serial = "SC-0042-KT"

    var body: some View {
        VStack(spacing: 0) {
            if page != nil || group != nil || !isTab { topBar }
            if let page, page.view != .defaultView { header }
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
                } else if let group {
                    ScrollView {
                        groupList(group)
                            .padding(.horizontal, BrandSpace.fieldGap)
                            .padding(.bottom, 40)
                    }
                    .transition(pageTransition(edge: .trailing))
                    .id(group)
                } else {
                    ScrollView {
                        list
                            .padding(.horizontal, BrandSpace.fieldGap)
                            .padding(.bottom, 40)
                    }
                    .transition(pageTransition(edge: .leading))
                }
            }
        }
        .background(BrandColor.paper)
        .foregroundStyle(DS.Colour.ink)
        .tint(DS.Colour.ink)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: model.appMapTarget, initial: true) { _, target in
            guard isTab, case .settings(let section)? = target else { return }
            model.appMapTarget = nil
            page = nil
            group = section
            if section == .light { page = .light; cap.fly(to: Page.light.view) }
        }
        .onAppear {
            if let startsAt, !didStart {
                didStart = true
                if startsAt == .light { group = .light; page = .light; cap.fly(to: Page.light.view) } else { group = startsAt }
            }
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
        .navigationDestination(isPresented: $showsSummary) { PrescriberSummaryScreen() }
        .alert(item: $confirmation) { confirmation in
            alert(for: confirmation)
        }
    }

    private func pageTransition(edge: Edge) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
    }

    // MARK: Header

    /// An orange back arrow and a small grey title, as on every pushed page.
    private var topBar: some View {
        let showsBack = page != nil || group != nil || !isTab
        return ZStack {
            Text(page == nil ? "" : (group?.rawValue ?? "Settings"))
                .achooTypography(BrandType.medium)
                .foregroundStyle(DS.Colour.ink)
            HStack {
                if showsBack {
                    BackCircle(label: page == nil && group == nil ? "Back" : "Back to settings", action: back)
                }
                Spacer()
            }
        }
        .frame(height: BrandSize.touch)
        .padding(.horizontal, BrandSpace.tight)
    }

    private var header: some View {
        Cap3DView(cap: cap)
            .frame(height: 200)
            .background(BrandColor.card)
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

    private func openGroup(_ section: Section) {
        Haptics.play(.buttonPress)
        // Light is one page, so its row goes straight there.
        if section == .light {
            group = .light
            open(.light)
            return
        }
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) { group = section }
    }

    private func back() {
        guard page != nil else {
            if group != nil {
                withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) { group = nil }
            } else {
                dismiss()
            }
            return
        }
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
            page = nil
            if group == .light { group = nil }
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

    /// The top level: four rows, each with its current value.
    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            AchooText("Settings", BrandType.hero)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, BrandSpace.small)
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

            SettingsGroup {
                SettingsRow(
                    title: "Profile",
                    value: "\(dose.state.medicationName) · \(dose.state.window.rangeText)"
                ) { openGroup(.profile) }
                .accessibilityIdentifier("settings.profile")
                SettingsRow(
                    title: "Alarm",
                    value: isConnected
                        ? "\(settings.tone.title) · \(CapSettings.volumeLabels[settings.volume])"
                        : "Unavailable"
                ) { openGroup(.alarm) }
                .accessibilityIdentifier("settings.alarm")
                SettingsRow(
                    title: "Light",
                    value: isConnected
                        ? "\(settings.lightPattern.title) · \(CapSettings.brightnessLabels[settings.brightness])"
                        : "Unavailable",
                    isEnabled: isConnected
                ) { openGroup(.light) }
                .accessibilityIdentifier("settings.light")
                SettingsRow(
                    title: "Your space",
                    value: "\(dose.state.spotName) · \(model.activityCount) activities"
                ) { openGroup(.space) }
                .accessibilityIdentifier("settings.space")
            }
            .padding(.top, DS.Space.sectionGap)

            Text("SmartCap prototype · Cap firmware \(Self.firmware)")
                .captionStyle()
                .padding(.top, BrandSpace.page)
        }
    }

    /// The rows under one of the four top-level rows.
    @ViewBuilder
    private func groupList(_ group: Section) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            AchooText(group.rawValue, BrandType.hero)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, BrandSpace.small)
            switch group {
            case .profile: profileRows
            case .alarm: alarmRows
            case .space: spaceRows
            case .light: EmptyView()
            }
        }
    }

    @ViewBuilder
    private var profileRows: some View {
        section("Medication") {
            SettingsRow(title: "Medication", value: dose.state.medicationName) { open(.medication) }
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

        section("About you") {
            SettingsRow(title: "Age range", value: model.setup.ageRange ?? "Not set") {
                open(.support(.ageRange))
            }
            SettingsRow(title: "Prescriber", value: model.setup.prescriber?.name ?? "Not set") {
                open(.support(.prescriber))
            }
            SettingsRow(title: "Summary for your prescriber", value: "Your first 6 weeks") { showsSummary = true }
        }

        section("Privacy") {
            SettingsRow(
                title: "Medication name on lock screen",
                value: settings.showNameOnLockScreen ? "On" : "Off"
            ) { open(.lockScreenName) }
        }

        section("Your bottle") {
            SettingsRow(title: "Cap name", value: capName) { open(.capName) }
            SettingsRow(title: "Firmware", value: Self.firmware) { open(.firmware) }
            SettingsRow(title: "Serial number", value: Self.serial) { open(.serial) }
        }

        VStack(alignment: .leading, spacing: 0) {
            LinkButton("Remove cap") { confirmation = .removeCap }
            LinkButton("Delete my data") { confirmation = .deleteData }
        }
        .padding(.top, BrandSpace.page)
    }

    @ViewBuilder
    private var alarmRows: some View {
        section("Sound") {
            SettingsRow(
                title: "Sound",
                value: isConnected
                    ? "\(settings.tone.title) · \(CapSettings.volumeLabels[settings.volume])"
                    : "Unavailable",
                isEnabled: isConnected
            ) { open(.sound) }
            SettingsRow(
                title: "Play it now",
                value: isRinging ? "Playing…" : "Hear it on your bottle",
                showsChevron: false,
                isEnabled: isConnected
            ) { ringCap() }
        }
        section("Reminders") {
            if let schedule = dose.state.schedule {
                SettingsRow(
                    title: "Reminder",
                    value: [
                        dose.state.anchorName.map { "After \(AnchorCopy.short(for: $0))" },
                        "around \(ScheduleEngine.displayText(schedule.expected))",
                    ].compactMap { $0 }.joined(separator: " · ")
                ) { open(.reminder) }
            }
            SettingsRow(title: "Pause length", value: "\(settings.pauseMinutes) minutes") { open(.pauseLength) }
            SettingsRow(title: "Quiet hours", value: settings.quietHoursText) { open(.quietHours) }
            SettingsRow(title: "Check-ins", value: [model.autoCheckIn ? "After your dose" : "Reminder off", model.setup.lowEnergyCheckIn == true ? "low-energy" : nil].compactMap { $0 }.joined(separator: " · ")) {
                open(.support(.checkInReminders))
            }
        }
    }

    @ViewBuilder
    private var spaceRows: some View {
        section("Where things are") {
            SettingsRow(title: "Your spot", value: dose.state.spotName) {
                if model.space != nil { model.openEditorFromHome() } else { open(.spot) }
            }
            SettingsRow(
                title: "Routine",
                value: "\(model.activityCount) activities"
                    + (dose.state.anchorName.map { " · dose after \(AnchorCopy.short(for: $0))" } ?? "")
            ) {
                if model.setup.dosePosition != nil { model.isRoutineEditorPresented = true } else { open(.routine) }
            }
            SettingsRow(
                title: "Home location",
                value: model.setup.homeLocationSet == true ? "Set" : "Not set"
            ) { open(.support(.homeLocation)) }
        }
        // The room scan is retired for now: no rescans, rooms or model fixes.
    }

    private func section<Rows: View>(_ title: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.small) {
            Text(title)
                .achooTypography(BrandType.section)
                .foregroundStyle(DS.Colour.ink)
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
                primaryButton: .default(Text("Reset the count")) {
                    model.updatePillCount(30)
                    model.noteRefill()
                },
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

/// A plain group of rows with a hairline above, between and below.
struct SettingsGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        _VariadicView.Tree(DividedRows()) { content }
            .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                    .strokeBorder(BrandColor.cardBorder)
            }
    }

    private struct DividedRows: _VariadicView_MultiViewRoot {
        func body(children: _VariadicView.Children) -> some View {
            VStack(spacing: 0) {
                ForEach(children) { child in
                    child.padding(.horizontal, BrandSpace.page)
                    if child.id != children.last?.id {
                        Rectangle().fill(DS.Colour.line).frame(height: 1)
                            .padding(.horizontal, BrandSpace.page)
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
                    HL.chevronRight.view(size: 16)
                        .foregroundStyle(DS.Colour.inkTertiary)
                }
            }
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
                HL.plus.view(size: 20)
                    .foregroundStyle(BrandColor.accent)
                    .frame(width: 24, height: 24)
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
            .padding(.vertical, BrandSpace.small)
            .padding(.horizontal, BrandSpace.page)
            .frame(maxWidth: .infinity, minHeight: DS.Space.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder) }
        .padding(.top, DS.Space.cardGap)
        .accessibilityElement(children: .combine)
    }
}

/// The row's background goes to the divider colour while it is pressed.
struct SettingsRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.55 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
