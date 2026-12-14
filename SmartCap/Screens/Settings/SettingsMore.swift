import AchooDesignSystem
import SwiftUI

/// Settings → Dose → Reminder (Part 5.8): the anchor time, the window's
/// length, which steps of the ladder are on, and learning.
struct ReminderSettingsView: View {
    @Environment(OnboardingModel.self) private var model
    var onQuietHours: (() -> Void)?
    @State private var isEditingTime = false

    var body: some View {
        let setup = model.setup
        let anchor = model.timeAnchor
        let schedule = model.schedule(on: model.ladderNow())

        VStack(alignment: .leading, spacing: 0) {
            AchooText("Reminder", BrandType.hero)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, BrandSpace.medium)

            if let entry = anchor?.entry, let saved = setup.scheduleAnchor {
                let expected = ScheduleEngine.expectedTime(for: saved.usualTime, relation: saved.relation).roundedToFive
                PairCard(
                    entry: entry, room: setup.roomName(entry.roomId), time: saved.usualTime.text,
                    doseTime: "around \(expected.text)", doseFirst: saved.relation == .after,
                    onTapAnchor: { isEditingTime = true }
                )
            } else {
                Text("Place your dose in your routine first.").secondaryStyle()
            }

            title("Window length")
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                StopSlider(
                    labels: ReminderSettings.Length.allCases.map(\.title),
                    systemImage: "clock",
                    selection: Binding(
                        get: { ReminderSettings.Length.allCases.firstIndex(of: model.reminder.length) ?? 1 },
                        set: { index in change { $0.length = ReminderSettings.Length.allCases[index] } }
                    )
                )
                if let schedule {
                    Text(ScheduleEngine.reminderSentence(for: schedule))
                        .secondaryStyle()
                        .contentTransition(.numericText())
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .cardSurface()

            title("Reminders")
            SettingsGroup {
                step("Cap light", schedule?.step(.capLight)?.at, \.capLight)
                step("Notification", schedule?.step(.notification)?.at, \.notification)
                step("Cap sound", schedule?.step(.capSound)?.at, \.capSound)
                step("Last call", schedule?.step(.lastCall)?.at, \.lastCall)
            }

            title("More")
            SettingsGroup {
                if let onQuietHours {
                    SettingsRow(title: "Quiet hours", value: model.dose.state.settings.quietHoursText, action: onQuietHours)
                }
                ToggleRow(
                    title: "Different on weekends",
                    detail: setup.scheduleAnchor?.weekendTime.map { "Saturday and Sunday: \($0.text)" } ?? "Use another time on Saturday and Sunday.",
                    isOn: Binding(
                        get: { setup.scheduleAnchor?.weekendTime != nil },
                        set: { isOn in
                            guard var saved = model.setup.scheduleAnchor else { return }
                            saved.weekendTime = isOn ? saved.usualTime.adding(minutes: 60) : nil
                            model.setup.scheduleAnchor = saved
                            Haptics.play(.select)
                            model.planChanged(.anchorTime)
                        }
                    )
                )
                ToggleRow(
                    title: "Learn from my cap",
                    detail: "Offers to move the reminder when you usually take it at another time.",
                    isOn: Binding(get: { model.reminder.learn }, set: { value in change { $0.learn = value } })
                )
            }
        }
        .sheet(isPresented: $isEditingTime) {
            AnchorTimeSheet().environment(model)
        }
    }

    private func title(_ text: String) -> some View {
        AchooText(text, BrandType.section)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, DS.Space.sectionGap)
            .padding(.bottom, BrandSpace.small)
    }

    private func step(_ name: String, _ time: Date?, _ keyPath: WritableKeyPath<ReminderSettings, Bool>) -> some View {
        ToggleRow(
            title: name,
            detail: time.map { ScheduleEngine.displayText($0) } ?? (model.reminder[keyPath: keyPath] ? "Skipped in quiet hours" : "Off"),
            isOn: Binding(get: { model.reminder[keyPath: keyPath] }, set: { value in change { $0[keyPath: keyPath] = value } })
        )
    }

    private func change(_ body: (inout ReminderSettings) -> Void) {
        var settings = model.reminder
        body(&settings)
        model.reminder = settings
        model.planChanged(.reminder)
    }
}

/// The small pages under Settings → Support and Your space.
struct SupportSettingsPage: View {
    enum Kind: Hashable {
        case trustedContact, prescriber, checkInReminders, reason, ageRange, homeLocation
    }

    @Environment(OnboardingModel.self) private var model
    let kind: Kind
    @State private var isPicking = false
    @State private var isEditingPrescriber = false
    @State private var reason = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch kind {
            case .trustedContact:
                heading("Trusted contact")
                SettingsGroup {
                    SettingsRow(
                        title: model.setup.trustedContact?.name ?? "Not set",
                        value: model.setup.trustedContact?.phone ?? "Choose someone you could reach out to"
                    ) { isPicking = true }
                }
                if model.setup.trustedContact != nil {
                    LinkButton("Remove") { model.setTrustedContact(nil) }
                }
                note("We only suggest messaging them if you want support. They're never contacted automatically.")
            case .prescriber:
                heading("Prescriber")
                SettingsGroup {
                    SettingsRow(
                        title: model.setup.prescriber?.name ?? "Not set",
                        value: model.setup.prescriber?.contact ?? "Add a phone number or a link"
                    ) { isEditingPrescriber = true }
                }
                note("Kept on this phone only.")
            case .checkInReminders:
                heading("Check-in reminders")
                SettingsGroup {
                    ToggleRow(
                        title: "After your dose",
                        detail: "The Check-in tile on Home turns orange after your bottle logs a dose.",
                        isOn: Binding(
                            get: { model.autoCheckIn },
                            set: {
                                model.setup.checkInRemindersOff = $0 ? nil : true
                                model.saveProgress()
                            }
                        )
                    )
                }
                SettingsGroup {
                    ToggleRow(
                        title: "Low-energy check-in",
                        detail: "Just the mood slider. Symptoms and a note stay one tap away.",
                        isOn: Binding(
                            get: { model.setup.lowEnergyCheckIn == true },
                            set: {
                                model.setup.lowEnergyCheckIn = $0 ? true : nil
                                model.saveProgress()
                            }
                        )
                    )
                }
                .padding(.top, BrandSpace.small)
                note("You can always check in from Home, with or without a dose.")
            case .reason:
                heading("Your reason")
                TextField("What's one reason you're taking this?", text: $reason, axis: .vertical)
                    .achooTypography(BrandType.body)
                    .lineLimit(3...5)
                    .padding(BrandSpace.medium)
                    .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder) }
                    .onChange(of: reason) { _, text in
                        if text.count > SetupState.reasonLimit { reason = String(text.prefix(SetupState.reasonLimit)) }
                        model.setReason(reason)
                        model.saveProgress()
                    }
                Text("\(reason.count)/\(SetupState.reasonLimit)").captionStyle()
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, 4)
                note("Just for you. We show it on hard days. It never appears in notifications.")
            case .ageRange:
                heading("Age range")
                SettingsGroup {
                    ForEach(["Under 25", "25 or over", "Prefer not to say"], id: \.self) { option in
                        CheckmarkRow(title: option, isSelected: (model.setup.ageRange ?? "Prefer not to say") == option) {
                            model.setup.ageRange = option == "Prefer not to say" ? nil : option
                            model.saveProgress()
                        }
                    }
                }
                note("Optional. It only changes which safety information we show in the first weeks.")
            case .homeLocation:
                heading("Home location")
                SettingsGroup {
                    ToggleRow(
                        title: "Remind me when I get home",
                        detail: "If you're away at reminder time, we wait and remind you when you're back.",
                        isOn: Binding(
                            get: { model.setup.homeLocationSet == true },
                            set: {
                                model.setup.homeLocationSet = $0 ? true : nil
                                model.saveProgress()
                            }
                        )
                    )
                }
                note("In this prototype your location is never read. Near, home and away are set from the test controls.")
            }
        }
        .sheet(isPresented: $isPicking) {
            ContactPicker { model.setTrustedContact($0) }.ignoresSafeArea()
        }
        .sheet(isPresented: $isEditingPrescriber) {
            PrescriberForm().environment(model)
        }
        .onAppear { reason = model.setup.reason ?? "" }
    }

    private func heading(_ text: String) -> some View {
        AchooText(text, BrandType.hero)
            .accessibilityAddTraits(.isHeader)
            .padding(.bottom, BrandSpace.medium)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .secondaryStyle()
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, BrandSpace.small)
            .padding(.horizontal, BrandSpace.micro)
    }
}

/// A Settings page shown by itself, for the debug menu's jump list.
struct StandaloneSettingsPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, 32)
        }
        .background { AchooBackdrop(.workflow) }
        .foregroundStyle(DS.Colour.ink)
    }
}

/// Every "This week" card in order, for checking the copy.
struct WeekCardsList: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        StandaloneSettingsPage {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                AchooText("This week", BrandType.hero).accessibilityAddTraits(.isHeader)
                ForEach(0..<11, id: \.self) { week in
                    let card = EducationCopy.card(week: week, watchesAlcohol: true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Week \(week)").captionStyle()
                        Text(card.title).achooTypography(BrandType.fieldValue)
                        Text(card.body).secondaryStyle().fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardSurface(padding: 16)
                }
            }
        }
    }
}

/// Shows a sheet by itself over a plain page, for the debug menu's jump list.
struct SheetHost<Content: View>: View {
    @Environment(OnboardingModel.self) private var model
    @ViewBuilder var content: Content
    @State private var isPresented = true

    var body: some View {
        BrandColor.paper.ignoresSafeArea()
            .sheet(isPresented: $isPresented, onDismiss: {
                if model.path.count > 1 { model.path.removeLast() }
            }) {
                content.environment(model)
            }
    }
}
