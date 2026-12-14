import AchooDesignSystem
import SwiftUI

/// The detail pages under the 3D cap.
extension SettingsScreen {
    @ViewBuilder
    func detail(_ page: Page) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            switch page {
            case .sound: soundPage
            case .light: lightPage
            case .pauseLength: pauseLengthPage
            case .quietHours: quietHoursPage
            case .lockScreenName: lockScreenNamePage
            case .pillsLeft: pillsLeftPage
            case .capName: capNamePage
            case .routine: routinePage
            case .medication:
                infoPage("Medication", rows: [
                    ("Name", model.medication?.name ?? "Your medication"),
                    ("Dose", model.medication?.nameWithStrength
                        .replacingOccurrences(of: (model.medication?.name ?? "") + " ", with: "") ?? "Not set"),
                ], note: "Chosen when you set up your cap.")
            case .timeOfDay:
                if model.setup.dosePosition != nil {
                    timeOfDayPage
                } else {
                    infoPage("Time of day", rows: [
                        ("Window", dose.state.window.label),
                        ("Closes", dose.state.window.closesText),
                    ], note: "Your cap reminds you when the window opens, and counts the dose as missed when it closes.")
                }
            case .refillWarning:
                infoPage("Refill warning", rows: [
                    ("Warn me", "At \(MedicationDetailsScreen.refillWarningAt) left"),
                ], note: "You'll see a reminder to refill once the count gets this low.")
            case .spot:
                infoPage("Your spot", rows: [
                    ("Surface", dose.state.spotName),
                    ("Room", dose.state.roomName),
                ], note: "To move your bottle somewhere else, redo the scan from Settings.")
            case .reminder:
                ReminderSettingsView(onQuietHours: { open(.quietHours) })
            case .support(let kind):
                SupportSettingsPage(kind: kind)
            case .firmware:
                infoPage("Firmware", rows: [("Version", Self.firmware)], note: "Your cap is up to date.")
            case .serial:
                infoPage("Serial number", rows: [("Serial number", Self.serial)],
                         note: "Printed inside your cap, next to the sensor window.")
            }
        }
    }

    // MARK: Sound

    private var soundPage: some View {
        Group {
            pageTitle("Sound")
            card("Volume") {
                StopSlider(
                    labels: CapSettings.volumeLabels,
                    systemImage: "speaker.wave.2.fill",
                    selection: setting(\.volume),
                    onDrag: { cap.setWaveScale(0.6 + 0.8 * $0) },
                    onSnap: { level in preview(settings.tone, volume: level) }
                )
            }
            sectionTitle("Alarm sound")
            SettingsGroup {
                ForEach(CapSettings.Tone.allCases, id: \.self) { tone in
                    CheckmarkRow(title: tone.title, isSelected: settings.tone == tone) {
                        dose.updateSettings { $0.tone = tone }
                        preview(tone, volume: settings.volume)
                    }
                }
            }
            sectionTitle("Advanced")
            SettingsGroup {
                ToggleRow(
                    title: "Get louder if not taken",
                    detail: "Raises the volume after 5 minutes if your cap hasn't been opened.",
                    isOn: setting(\.getLouderIfNotTaken)
                )
                ToggleRow(
                    title: "Ring phone too",
                    detail: "Your phone plays the same sound when your cap rings.",
                    isOn: setting(\.ringPhoneToo)
                )
            }
        }
    }

    private func preview(_ tone: CapSettings.Tone, volume: Int) {
        TonePlayer.shared.play(tone, volume: volume)
        cap.pulseWaves(TonePlayer.beats(for: tone), length: TonePlayer.length(of: tone))
    }

    // MARK: Light

    private var lightPage: some View {
        Group {
            pageTitle("Light")
            card("Brightness") {
                StopSlider(
                    labels: CapSettings.brightnessLabels,
                    systemImage: "light.max",
                    selection: setting(\.brightness),
                    onDrag: { cap.setBrightness(0.3 + 0.7 * $0) }
                )
            }
            sectionTitle("Light pattern")
            SettingsGroup {
                ForEach(CapSettings.LightPattern.allCases, id: \.self) { pattern in
                    CheckmarkRow(title: pattern.title, isSelected: settings.lightPattern == pattern) {
                        dose.updateSettings { $0.lightPattern = pattern }
                    }
                }
            }
            sectionTitle("Advanced")
            SettingsGroup {
                ToggleRow(
                    title: "Light only during quiet hours",
                    detail: "Your cap stays silent from \(CapSettings.clock(settings.quietStart)) to \(CapSettings.clock(settings.quietEnd)) and uses the light instead.",
                    isOn: setting(\.lightOnlyInQuietHours)
                )
            }
        }
    }

    // MARK: Simple pages

    private var pauseLengthPage: some View {
        Group {
            pageTitle("Pause length")
            SettingsGroup {
                ForEach(CapSettings.pauseChoices, id: \.self) { minutes in
                    CheckmarkRow(title: "\(minutes) minutes", isSelected: settings.pauseMinutes == minutes) {
                        dose.updateSettings { $0.pauseMinutes = minutes }
                    }
                }
            }
            note("How long \"Pause alert\" keeps your cap quiet. You can pause twice for each dose.")
        }
    }

    private var quietHoursPage: some View {
        Group {
            pageTitle("Quiet hours")
            SettingsGroup {
                timeRow("From", minutes: setting(\.quietStart))
                timeRow("To", minutes: setting(\.quietEnd))
            }
            note("During quiet hours your cap doesn't make a sound.")
        }
    }

    private func timeRow(_ title: String, minutes: Binding<Int>) -> some View {
        let date = Binding<Date>(
            get: {
                Calendar.current.date(
                    bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: Date()
                ) ?? Date()
            },
            set: { value in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: value)
                minutes.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
        return DatePicker(selection: date, displayedComponents: .hourAndMinute) {
            Text(title).achooTypography(BrandType.fieldValue)
        }
        .padding(.horizontal, BrandSpace.panel)
        .frame(minHeight: DS.Space.rowHeight)
    }

    private var lockScreenNamePage: some View {
        Group {
            pageTitle("Medication name on lock screen")
            SettingsGroup {
                ToggleRow(
                    title: "Show the name",
                    detail: "Shows your medication's name on the lock screen and in the Dynamic Island.",
                    isOn: setting(\.showNameOnLockScreen)
                )
            }
        }
    }

    private var pillsLeftPage: some View {
        Group {
            pageTitle("Pills left")
            SettingsGroup {
                HStack {
                    Text("In the bottle").achooTypography(BrandType.fieldValue)
                    Spacer(minLength: BrandSpace.small)
                    CountStepper(
                        value: Binding(get: { dose.state.pillsLeft }, set: { model.updatePillCount($0) }),
                        range: 0...180,
                        label: "Pills in the bottle"
                    )
                }
                .padding(.horizontal, BrandSpace.panel)
                .frame(minHeight: DS.Space.rowHeight)
            }
            note("Your cap counts each pill as you take it. Change this if the count is off.")
        }
    }

    /// Morning or night. Changing it restarts the routine and the reminder.
    private var timeOfDayPage: some View {
        Group {
            pageTitle("Time of day")
            SettingsGroup {
                ForEach(DoseTimeOfDay.allCases, id: \.self) { time in
                    CheckmarkRow(
                        title: time == .morning ? "Morning" : "Night",
                        isSelected: (model.setup.timeOfDay ?? .morning) == time
                    ) {
                        if model.setup.timeOfDay != time { pendingTimeOfDay = time }
                    }
                }
            }
            note("Your reminder follows your routine, not a clock time.")
        }
        .alert("Change to \(pendingTimeOfDay == .night ? "night" : "morning")?", isPresented: Binding(
            get: { pendingTimeOfDay != nil }, set: { if !$0 { pendingTimeOfDay = nil } }
        )) {
            Button("Change") {
                if let time = pendingTimeOfDay { model.changeTimeOfDay(to: time) }
                pendingTimeOfDay = nil
            }
            Button("Cancel", role: .cancel) { pendingTimeOfDay = nil }
        } message: {
            Text("This changes your routine and reminder. Your bottle's spot stays.")
        }
    }

    private var capNamePage: some View {
        Group {
            pageTitle("Cap name")
            SettingsGroup {
                TextField(
                    "Cap name",
                    text: Binding(
                        get: { settings.capName ?? "\(dose.state.roomName) cap" },
                        set: { name in dose.updateSettings { $0.capName = name.isEmpty ? nil : name } }
                    )
                )
                .achooTypography(BrandType.fieldValue)
                .submitLabel(.done)
                .padding(.horizontal, BrandSpace.panel)
                .frame(minHeight: DS.Space.rowHeight)
            }
            note("This is the name you'll see on Home.")
        }
    }

    private var routinePage: some View {
        Group {
            pageTitle("Routine")
            SettingsGroup {
                ForEach(model.routine) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.isDose ? "Your dose" : item.name)
                                .achooTypography(BrandType.fieldValue)
                            Text(item.room.groupTitle).secondaryStyle()
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, BrandSpace.panel)
                    .frame(minHeight: DS.Space.rowHeight)
                    .accessibilityElement(children: .combine)
                }
            }
            note("To change your routine, redo the scan from Settings.")
        }
    }

    private func infoPage(_ title: String, rows: [(String, String)], note text: String) -> some View {
        Group {
            pageTitle(title)
            SettingsGroup {
                ForEach(rows, id: \.0) { row in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.0).achooTypography(BrandType.fieldValue)
                            Text(row.1).secondaryStyle()
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, BrandSpace.panel)
                    .frame(minHeight: DS.Space.rowHeight)
                    .accessibilityElement(children: .combine)
                }
            }
            note(text)
        }
    }

    // MARK: Page pieces

    private func pageTitle(_ title: String) -> some View {
        AchooText(title, BrandType.hero)
            .accessibilityAddTraits(.isHeader)
            .padding(.bottom, BrandSpace.medium)
    }

    private func sectionTitle(_ title: String) -> some View {
        AchooText(title, BrandType.section)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, DS.Space.sectionGap)
            .padding(.bottom, BrandSpace.small)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .secondaryStyle()
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, BrandSpace.small)
            .padding(.horizontal, BrandSpace.micro)
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.medium) {
            Text(title).achooTypography(BrandType.fieldValue)
            content()
        }
        .padding(DS.Space.cardPadding)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card))
        .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(BrandColor.cardBorder) }
    }

    private func setting<Value>(_ keyPath: WritableKeyPath<CapSettings, Value>) -> Binding<Value> {
        Binding(
            get: { dose.state.settings[keyPath: keyPath] },
            set: { value in dose.updateSettings { $0[keyPath: keyPath] = value } }
        )
    }
}

/// A 52pt choice row. The selected one shows a checkmark.
struct CheckmarkRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            HStack {
                Text(title).achooTypography(BrandType.fieldValue)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(DS.Colour.ink)
            .padding(.horizontal, BrandSpace.panel)
            .frame(maxWidth: .infinity, minHeight: DS.Space.rowHeightCompact)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A 72pt row: a title, one line of explanation, and a toggle.
struct ToggleRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
                Text(detail)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(DS.Colour.ink)
        .padding(.horizontal, BrandSpace.panel)
        .padding(.vertical, BrandSpace.small)
        .frame(minHeight: 72)
    }
}
