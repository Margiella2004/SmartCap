import AchooDesignSystem
import SwiftUI

/// The Settings tab, from the Figma (node 192:308): the profile, the cap's
/// Sound, Light and Room, and the medication history export. The export
/// and Light are built; the other rows open empty pages for now.
struct SettingsHomeScreen: View {
    /// Switches the tab bar, for "Back to Home" after an export.
    var onOpenTab: (MainTab) -> Void = { _ in }
    @Environment(OnboardingModel.self) private var model
    @State private var page: Page?
    @State private var editsContact = false

    enum Page: Hashable {
        case profile, sound, light, export, refills

        var title: String {
            switch self {
            case .profile: "Personalization"
            case .sound: "Sound"
            case .light: "Light"
            case .export: "Medication history"
            case .refills: "Refills"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Settings")
                    .achooTypography(BrandType.hero)
                    .foregroundStyle(DS.Colour.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, BrandSpace.medium)

                Button { page = .profile } label: {
                    HStack(spacing: 14) {
                        ProfileAvatar(size: 58)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(SampleProfile.name).achooTypography(BrandType.fieldValue)
                            Text("Personalization")
                                .achooTypography(BrandType.metadata)
                                .foregroundStyle(DS.Colour.inkSecondary)
                        }
                        Spacer()
                        chevron
                    }
                    .padding(.horizontal, BrandSpace.medium)
                    .frame(height: 82)
                    .contentShape(Rectangle())
                }
                .buttonStyle(SettingsRowStyle())
                .settingsCard()
                .padding(.top, BrandSpace.page)
                .accessibilityIdentifier("settings.profile")

                // Only once someone has been set up; never offered from here.
                if let contact = model.setup.trustedContact {
                    SettingsToggleCard(
                        initials: contact.initials,
                        title: contact.name,
                        subtitle: contact.hasAccepted ? "Trusted contact" : "Trusted contact · Waiting for a yes",
                        isOn: Binding(get: { contact.isOn }, set: { model.setContactOn($0) }),
                        identifier: "settings.trustedContact",
                        onOpen: { editsContact = true }
                    )
                    .padding(.top, BrandSpace.small)
                    .confirmationDialog(contact.name, isPresented: $editsContact, titleVisibility: .visible) {
                        Button("Choose someone else") { model.chooseSomeoneElse() }
                        Button("Remove \(contact.firstName)", role: .destructive) { model.removeContact() }
                    } message: {
                        Text("They only hear from us if you miss two in a row and don't answer.")
                    }
                }

                groupTitle("Medication")
                row("Refills", symbol: "arrow.triangle.2.circlepath", page: .refills)
                    .settingsCard()
                    .accessibilityIdentifier("settings.refills")

                groupTitle("Device settings")
                VStack(spacing: 0) {
                    row("Sound", symbol: "speaker.wave.1", page: .sound)
                    divider
                    row("Light", symbol: "lightbulb", page: .light)
                }
                .settingsCard()

                groupTitle("Medication history")
                row("Export PDF", symbol: "doc.text", tint: DS.Colour.ink, page: .export)
                    .settingsCard()
                    .accessibilityIdentifier("settings.export")
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.bottom, BrandSpace.page)
        }
        .background(BrandColor.paper)
        .foregroundStyle(DS.Colour.ink)
        .navigationDestination(item: $page) { page in
            SettingsPageView(page: page) {
                self.page = nil
                onOpenTab(.today)
            }
        }
        .onChange(of: model.appMapTarget, initial: true) { _, target in
            guard case .settings(let page)? = target else { return }
            model.appMapTarget = nil
            self.page = page
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(DS.Colour.inkSecondary)
    }

    private var divider: some View {
        Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
    }

    private func groupTitle(_ title: String) -> some View {
        Text(title)
            .achooTypography(BrandType.section)
            .foregroundStyle(DS.Colour.ink)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, BrandSpace.page)
            .padding(.bottom, BrandSpace.small)
    }

    private func row(_ title: String, symbol: String, tint: Color = BrandColor.accentDeep, page: Page) -> some View {
        Button { self.page = page } label: {
            HStack(spacing: 18) {
                Image(systemName: symbol)
                    .font(.system(size: 17))
                    .foregroundStyle(tint)
                    .frame(width: 22)
                Text(title).achooTypography(BrandType.fieldValue)
                Spacer()
                chevron
            }
            .padding(.horizontal, BrandSpace.medium)
            .frame(height: 68)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
    }
}

/// One page of the Settings tab. Home's Nudge tile pushes these too, so
/// there is one Settings.
struct SettingsPageView: View {
    let page: SettingsHomeScreen.Page
    /// After an export: back to Home.
    var onExported: () -> Void = {}

    var body: some View {
        Group {
            switch page {
            case .export: ExportChoicesScreen(onFinish: onExported)
            case .light: LightColorScreen()
            case .sound: AlarmSettingsScreen()
            case .refills: RefillSettingsScreen()
            default: EmptySettingsPage(title: page.title)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }
}

/// The prototype's sample person, until the profile page is designed.
enum SampleProfile {
    static let name = "Jacob"
}

/// A purple-washed circle with the person's first initial.
struct ProfileAvatar: View {
    var size: CGFloat = 58

    var body: some View {
        Text(String(SampleProfile.name.prefix(1)))
            .font(.system(size: size * 0.38, weight: .regular))
            .foregroundStyle(BrandColor.accentDeep)
            .frame(width: size, height: size)
            .background(BrandColor.accentWash, in: Circle())
            .accessibilityHidden(true)
    }
}

/// A settings page that hasn't been designed yet.
private struct EmptySettingsPage: View {
    let title: String

    var body: some View {
        VStack(spacing: 0) {
            PushedTopBar(title: title)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(BrandColor.paper)
    }
}

// MARK: Export

/// "Confirm your export" (node 197:317): which dates and who, then a PDF
/// handed to the share sheet. Nothing leaves the phone until the person picks
/// where to send it.
struct ExportHistoryScreen: View {
    @Environment(OnboardingModel.self) private var model
    /// What the person ticked on the screen before.
    var details = ExportDetails()
    /// Closes the export and goes back to Home.
    var onFinish: () -> Void = {}
    @State private var range = ExportRange.lastYear
    @State private var custom = ExportRange.defaultCustom()
    @State private var editsRange = false
    @State private var shareURL: URL?
    @State private var showsDone = false

    private var interval: DateInterval {
        range == .custom ? custom : range.interval(now: model.ladderNow(), earliest: earliestDay)
    }

    var body: some View {
        VStack(spacing: 0) {
            PushedTopBar(title: "Medication history")
            ScrollView {
                VStack(spacing: 0) {
                    PDFBadge()
                        .padding(.top, BrandSpace.medium)
                    Text("Confirm your export")
                        .achooTypography(BrandType.hero)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, BrandSpace.medium)
                    Text("Your PDF includes your complete medication history for the selected dates.")
                        .achooTypography(BrandType.lead)
                        .foregroundStyle(DS.Colour.inkSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, BrandSpace.small)
                        .padding(.horizontal, BrandSpace.small)

                    VStack(spacing: 0) {
                        Button { editsRange = true } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 16))
                                    .frame(width: 20)
                                Text("Date range").achooTypography(BrandType.fieldValue)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(DS.Colour.inkSecondary)
                            }
                            .padding(.horizontal, BrandSpace.medium)
                            .frame(height: 60)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(SettingsRowStyle())
                        .accessibilityValue(range == .custom ? ExportRange.text(custom) : range.title)
                        .accessibilityIdentifier("export.range")
                        hairline
                        dateLine("From", interval.start)
                        hairline
                        dateLine("To", interval.end)
                    }
                    .settingsCard()
                    .padding(.top, BrandSpace.page)

                    HStack(spacing: 14) {
                        ProfileAvatar(size: 58)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(SampleProfile.name).achooTypography(BrandType.fieldValue)
                            Text("Patient profile")
                                .achooTypography(BrandType.metadata)
                                .foregroundStyle(DS.Colour.inkSecondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, BrandSpace.medium)
                    .frame(height: 76)
                    .settingsCard()
                    .accessibilityElement(children: .combine)
                    .padding(.top, BrandSpace.medium)
                }
                .padding(.horizontal, BrandSpace.page)
                .padding(.bottom, BrandSpace.page)
            }
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton("Export PDF") { export() }
                    .accessibilityIdentifier("export.pdf")
            }
        }
        .navigationDestination(isPresented: $editsRange) {
            DateRangeScreen(range: $range, custom: $custom)
                .toolbar(.hidden, for: .navigationBar)
                .navigationBarBackButtonHidden(true)
        }
        .sheet(item: $shareURL, onDismiss: { showsDone = true }) { url in
            ShareSheet(items: [url]).ignoresSafeArea()
        }
        .navigationDestination(isPresented: $showsDone) {
            ExportDoneScreen(interval: interval, details: details, onFinish: onFinish)
                .toolbar(.hidden, for: .navigationBar)
                .navigationBarBackButtonHidden(true)
        }
    }

    private var hairline: some View {
        Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
    }

    /// "From      Jan 1, 2025"
    private func dateLine(_ label: String, _ date: Date) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "calendar")
                .font(.system(size: 16))
                .frame(width: 20)
            Text(label)
                .achooTypography(BrandType.metadata)
                .foregroundStyle(DS.Colour.inkSecondary)
            Spacer()
            Text(date.formatted(.dateTime.month(.abbreviated).day().year()))
                .achooTypography(BrandType.fieldValue)
        }
        .padding(.horizontal, BrandSpace.medium)
        .frame(height: 56)
        .accessibilityElement(children: .combine)
    }

    /// Renders the chosen dates to a PDF and opens the share sheet.
    private func export() {
        let interval = interval
        let page = HistoryPDFPage(
            name: SampleProfile.name,
            medication: model.medication?.nameWithStrength ?? "Medication",
            interval: interval,
            details: details,
            records: model.dose.state.history
                .filter { interval.contains($0.date) }
                .sorted { $0.date > $1.date },
            moods: model.moodEntries
        )
        .padding(32)
        .frame(width: 612)
        .background(Color.white)
        .environment(\.colorScheme, .light)

        let renderer = ImageRenderer(content: page)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Medication history.pdf")
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
        model.log.record("history_exported", ["range": range.rawValue, "mood": details.mood ? "yes" : "no", "symptoms": details.symptoms ? "yes" : "no", "notes": details.notes ? "yes" : "no"])
        shareURL = url
    }

    private var earliestDay: Date {
        model.dose.state.history.map(\.date).min() ?? model.ladderNow()
    }
}

/// The export's date choices.
enum ExportRange: String, CaseIterable, Identifiable {
    case thisWeek, lastWeek, lastMonth, last3Months, last6Months, lastYear, last3Years, allTime, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .thisWeek: "This week"
        case .lastWeek: "Last week"
        case .lastMonth: "Last month"
        case .last3Months: "Last 3 months"
        case .last6Months: "Last 6 months"
        case .lastYear: "Last year"
        case .last3Years: "Last 3 years"
        case .allTime: "All time"
        case .custom: "Custom"
        }
    }

    func interval(now: Date, earliest: Date) -> DateInterval {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: now).addingTimeInterval(86_399)
        func back(_ component: Calendar.Component, _ value: Int) -> Date {
            calendar.startOfDay(for: calendar.date(byAdding: component, value: -value, to: now) ?? now)
        }
        switch self {
        case .thisWeek:
            let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? back(.day, 6)
            return DateInterval(start: start, end: end)
        case .lastWeek:
            let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? back(.day, 6)
            let start = calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeek) ?? thisWeek
            return DateInterval(start: start, end: thisWeek.addingTimeInterval(-1))
        case .lastMonth: return DateInterval(start: back(.month, 1), end: end)
        case .last3Months: return DateInterval(start: back(.month, 3), end: end)
        case .last6Months: return DateInterval(start: back(.month, 6), end: end)
        case .lastYear, .custom: return DateInterval(start: back(.year, 1), end: end)
        case .last3Years: return DateInterval(start: back(.year, 3), end: end)
        case .allTime: return DateInterval(start: min(calendar.startOfDay(for: earliest), end), end: end)
        }
    }

    static func defaultCustom(now: Date = Date()) -> DateInterval {
        ExportRange.lastYear.interval(now: now, earliest: now)
    }

    /// "Mar 22, 2025 – Mar 22, 2026"
    static func text(_ interval: DateInterval) -> String {
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day().year()
        return "\(interval.start.formatted(style)) – \(interval.end.formatted(style))"
    }
}

/// "Date range" (node 190:319): one list of choices, the custom dates under
/// the last row, saved with the button.
private struct DateRangeScreen: View {
    @Binding var range: ExportRange
    @Binding var custom: DateInterval

    @Environment(\.dismiss) private var dismiss
    @State private var draft: ExportRange = .lastYear
    @State private var draftCustom = ExportRange.defaultCustom()
    @State private var editsDates = false

    var body: some View {
        VStack(spacing: 0) {
            PushedTopBar(title: "Date range")
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(ExportRange.allCases) { option in
                        if option != ExportRange.allCases.first {
                            Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
                        }
                        choice(option)
                    }
                    Button { editsDates = true } label: {
                        Text("Edit dates")
                            .achooTypography(BrandType.metadata)
                            .foregroundStyle(draft == .custom ? BrandColor.accentDeep : DS.Colour.inkTertiary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(draft == .custom ? BrandColor.accentWash : BrandColor.quiet,
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(draft != .custom)
                    .padding(.horizontal, BrandSpace.medium)
                    .padding(.bottom, BrandSpace.medium)
                    .accessibilityIdentifier("range.editDates")
                }
                .settingsCard()
                .padding(.horizontal, BrandSpace.page)
                .padding(.top, BrandSpace.medium)
            }
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                AchooAction("Save date range") {
                    range = draft
                    custom = draftCustom
                    dismiss()
                }
                .accessibilityIdentifier("range.save")
            }
        }
        .onAppear {
            draft = range
            draftCustom = custom
        }
        .sheet(isPresented: $editsDates) {
            CustomDatesSheet(interval: $draftCustom)
                .presentationDetents([.medium])
        }
    }

    private func choice(_ option: ExportRange) -> some View {
        let selected = draft == option
        let detail: String? = switch option {
        case .allTime: "Includes all recorded activity"
        case .custom: ExportRange.text(draftCustom)
        default: nil
        }
        return Button {
            Haptics.play(.select)
            draft = option
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(option.title)
                        .achooTypography(selected ? BrandType.action : BrandType.lead)
                        .foregroundStyle(selected ? BrandColor.accentDeep : DS.Colour.ink)
                    if let detail {
                        Text(detail)
                            .achooTypography(BrandType.footnote)
                            .foregroundStyle(DS.Colour.inkSecondary)
                    }
                }
                Spacer()
                Circle()
                    .strokeBorder(selected ? BrandColor.accentDeep : DS.Colour.inkSecondary, lineWidth: 1.5)
                    .frame(width: 20, height: 20)
                    .overlay {
                        Circle().fill(BrandColor.accentDeep).frame(width: 10, height: 10).opacity(selected ? 1 : 0)
                    }
            }
            .padding(.horizontal, BrandSpace.medium)
            .frame(minHeight: 51)
            .padding(.vertical, detail == nil ? 0 : 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background { Rectangle().fill(selected ? BrandColor.accentWash : Color.clear) }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Two date pickers for a custom range.
private struct CustomDatesSheet: View {
    @Binding var interval: DateInterval
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: BrandSpace.medium) {
            SheetCloseRow { dismiss() }
                .padding(.trailing, -BrandSpace.small)
                .padding(.bottom, -BrandSpace.medium)
            Text("Custom dates").achooTypography(BrandType.section)
            DatePicker("From", selection: Binding(
                get: { interval.start },
                set: { interval = DateInterval(start: min($0, interval.end), end: interval.end) }
            ), in: ...interval.end, displayedComponents: .date)
            DatePicker("To", selection: Binding(
                get: { interval.end },
                set: { interval = DateInterval(start: interval.start, end: max($0, interval.start)) }
            ), in: interval.start...Date(), displayedComponents: .date)
            Spacer()
            AchooAction("Done") { dismiss() }
        }
        .achooTypography(BrandType.lead)
        .tint(BrandColor.accent)
        .padding(BrandSpace.page)
        .background(BrandColor.paper)
    }
}

/// The exported page: who, which medication, which dates, then one line per
/// day with the dose time and the mood word.
private struct HistoryPDFPage: View {
    let name: String
    let medication: String
    let interval: DateInterval
    let details: ExportDetails
    let records: [DoseState.DayRecord]
    let moods: [MoodEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Medication history").font(.system(size: 24, weight: .semibold))
            Text("\(name) · \(medication)").font(.system(size: 14))
            Text(ExportRange.text(interval)).font(.system(size: 12)).foregroundStyle(.secondary)
            Divider()
            if records.isEmpty {
                Text("No doses recorded in these dates.").font(.system(size: 13))
            }
            ForEach(records) { record in
                let entry = entry(on: record.date)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(record.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year()))
                            .frame(width: 180, alignment: .leading)
                        Text(DoseFormat.summary(record))
                            .frame(width: 160, alignment: .leading)
                        if details.mood, let entry { Text(MoodWords.mood[entry.mood - 1]) }
                        Spacer()
                    }
                    if details.symptoms, let entry, !entry.sideEffects.isEmpty {
                        Text("Symptoms: " + entry.sideEffects.sorted { $0.key < $1.key }
                            .map { $0.value == .mild ? $0.key : "\($0.key) (\($0.value.rawValue))" }
                            .joined(separator: ", "))
                            .foregroundStyle(.secondary)
                    }
                    if details.notes, let note = entry?.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
                        Text("Note: " + note).foregroundStyle(.secondary)
                    }
                }
                .font(.system(size: 12))
            }
        }
        .foregroundStyle(.black)
    }

    private func entry(on day: Date) -> MoodEntry? {
        moods.first { Calendar.current.isDate($0.date, inSameDayAs: day) }
    }
}

extension View {
    /// A white card with a hairline, radius 20.
    func settingsCard() -> some View {
        background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder)
            }
    }
}
