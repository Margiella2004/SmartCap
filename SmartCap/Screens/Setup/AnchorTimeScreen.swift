import AchooDesignSystem
import SwiftUI
import UIKit

/// 7b, "When do you usually have coffee?": the one time question. Everything
/// about the reminder is computed from the answer (Part 5).
struct AnchorTimeScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        AnchorTimeForm(buttonTitle: "Set reminder") { usual, weekend, unsure in
            Haptics.play(.success)
            model.saveAnchor(usual: usual, weekend: weekend, unsure: unsure)
            model.advance()
        }
    }
}

/// The same question as a sheet, when the dose's neighbour changes later or
/// the time is edited from Settings (Part 5.8).
struct AnchorTimeSheet: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// "Not now" keeps the old time. Hidden when opened from Settings.
    var offersNotNow = false
    var source = "settings"

    var body: some View {
        NavigationStack {
            AnchorTimeForm(buttonTitle: "Save", secondaryTitle: offersNotNow ? "Not now" : nil) { usual, weekend, unsure in
                Haptics.play(.success)
                model.saveAnchor(usual: usual, weekend: weekend, unsure: unsure, source: source)
                model.planChanged(.anchorTime)
                dismiss()
            } onSecondary: {
                model.keepAnchorTimeForNow()
                dismiss()
            }
        }
        .presentationDetents([.large])
        .presentationCornerRadius(0)
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.light)
    }
}

struct AnchorTimeForm: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let buttonTitle: String
    var secondaryTitle: String?
    let onSave: (_ usual: ClockTime, _ weekend: ClockTime?, _ unsure: Bool) -> Void
    var onSecondary: () -> Void = {}

    @State private var usual = ClockTime(8)
    @State private var weekend = ClockTime(9)
    @State private var hasWeekend = false
    @State private var isUnsure = false
    /// The times in the live sentence, a beat behind the wheel so they don't flicker.
    @State private var settled = ClockTime(8)
    @State private var settledWeekend = ClockTime(9)
    @State private var showsTitle = false
    @State private var didLoad = false

    var body: some View {
        let setup = model.setup
        let anchor = model.timeAnchor
        let relation = anchor?.relation ?? .before
        let expected = ScheduleEngine.expectedTime(for: usual, relation: relation).roundedToFive

        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.medium) {
                OnboardingTitle(title: AnchorCopy.question(for: anchor?.entry.name ?? "this"))
                    .opacity(showsTitle ? 1 : 0)

                if let entry = anchor?.entry {
                    PairCard(
                        entry: entry,
                        room: setup.roomName(entry.roomId),
                        time: usual.text,
                        doseTime: "around \(expected.text)",
                        doseFirst: relation == .after
                    )
                }

                MinuteWheel(time: $usual)
                    .frame(height: 216)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Usual time")
                    .accessibilityValue(sentence)

                Text(sentence)
                    .secondaryStyle()
                    .multilineTextAlignment(.center)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                    .animation(DS.Motion.fadeQuick, value: sentence)

                VStack(spacing: 0) {
                    if isUnsure {
                        Text("No problem. We'll start with this and learn from your cap.")
                            .secondaryStyle()
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.opacity)
                    }
                    Button(isUnsure ? "Undo" : "It changes a lot") {
                        withAnimation(DS.Motion.fadeQuick) { isUnsure.toggle() }
                    }
                    .buttonStyle(LinkButtonStyle())
                }
                .frame(maxWidth: .infinity)

                GroupedCard {
                    Toggle(isOn: $hasWeekend) {
                        Text("Different on weekends").achooTypography(BrandType.fieldValue)
                    }
                    .tint(DS.Colour.ink)
                    .padding(.horizontal, DS.Space.cardPadding)
                    .frame(minHeight: DS.Space.rowHeightCompact)

                    if hasWeekend {
                        VStack(spacing: 0) {
                            Rectangle().fill(DS.Colour.line).frame(height: 1)
                            Text("Saturday and Sunday")
                                .secondaryStyle()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, DS.Space.cardPadding)
                                .padding(.top, BrandSpace.small)
                            MinuteWheel(time: $weekend)
                                .frame(height: 140)
                                .accessibilityLabel("Weekend time")
                        }
                        .transition(.opacity)
                    }
                }
                .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: hasWeekend)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton(buttonTitle) { onSave(usual, hasWeekend ? weekend : nil, isUnsure) }
                if let secondaryTitle {
                    LinkButton(secondaryTitle, action: onSecondary)
                }
            }
        }
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
        .onAppear(perform: load)
        .onChange(of: hasWeekend) { _, isOn in
            Haptics.play(.select)
            if isOn { weekend = usual.adding(minutes: 60) }
        }
        .task(id: usual) { await settle { settled = usual } }
        .task(id: weekend) { await settle { settledWeekend = weekend } }
    }

    /// "We'll remind you around 8:20 if you haven't taken it. Your window closes at 10:00."
    private var sentence: String {
        guard let draft = model.draftAnchor(usual: settled, weekend: nil, unsure: isUnsure) else { return "" }
        // A weekday, so the sentence shows the usual time.
        let day = Self.weekday
        let schedule = ScheduleEngine.doseSchedule(
            anchor: draft, settings: model.reminder, quiet: model.quietHours,
            timeOfDay: model.setup.timeOfDay ?? .morning, date: day
        )
        var text = ScheduleEngine.reminderSentence(for: schedule)
        if hasWeekend, let weekendDraft = model.draftAnchor(usual: settledWeekend, weekend: nil, unsure: isUnsure) {
            let weekendSchedule = ScheduleEngine.doseSchedule(
                anchor: weekendDraft, settings: model.reminder, quiet: model.quietHours,
                timeOfDay: model.setup.timeOfDay ?? .morning, date: day
            )
            let reminder = weekendSchedule.step(.notification)?.at ?? weekendSchedule.expected
            text += " Weekends: around \(ScheduleEngine.displayText(reminder))."
        }
        return text
    }

    /// Any Wednesday: far from a daylight-saving change in either direction.
    private static let weekday: Date = {
        var parts = DateComponents()
        parts.year = 2026
        parts.month = 1
        parts.day = 14
        return Calendar.current.date(from: parts) ?? Date()
    }()

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        usual = model.anchorPrefill
        settled = usual
        if let saved = model.setup.scheduleAnchor, saved.activityId == model.timeAnchorEntry?.id {
            isUnsure = saved.confidence == .unsure
            if let savedWeekend = saved.weekendTime {
                hasWeekend = true
                weekend = savedWeekend
            }
        }
        if !hasWeekend { weekend = usual.adding(minutes: 60) }
        settledWeekend = weekend
        withAnimation(DS.Motion.fadeIn.delay(DS.Motion.seconds(0.1))) { showsTitle = true }
    }

    private func settle(_ apply: @escaping () -> Void) async {
        do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
        withAnimation(DS.Motion.fadeQuick) { apply() }
    }
}

/// The anchor and the dose, joined: the question is about the step right
/// next to the dose.
struct PairCard: View {
    let entry: RoutineEntry
    let room: String
    let time: String
    let doseTime: String
    var doseFirst = false
    var onTapAnchor: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            if doseFirst {
                dose
                connector
                anchor
            } else {
                anchor
                connector
                dose
            }
        }
        .padding(20)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous).strokeBorder(BrandColor.cardBorder)
        }
    }

    @ViewBuilder
    private var anchor: some View {
        let row = RoutineEntryRow(entry: entry, room: room, showsHandle: false, trailing: time)
        if let onTapAnchor {
            Button(action: onTapAnchor) { row }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityHint("Changes the time")
        } else {
            row
        }
    }

    private var dose: some View {
        MedicationChip(name: "Your dose", trailing: doseTime)
            .accessibilityElement(children: .combine)
    }

    private var connector: some View {
        Rectangle()
            .fill(DS.Colour.ink)
            .frame(width: 2, height: 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, BrandSpace.medium + 15)
            .accessibilityHidden(true)
    }
}

/// The system time wheel, hour and minute, in 5-minute steps.
struct MinuteWheel: UIViewRepresentable {
    @Binding var time: ClockTime

    func makeUIView(context: Context) -> UIDatePicker {
        let picker = UIDatePicker()
        picker.datePickerMode = .time
        picker.preferredDatePickerStyle = .wheels
        picker.minuteInterval = 5
        picker.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        picker.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return picker
    }

    func updateUIView(_ picker: UIDatePicker, context: Context) {
        context.coordinator.parent = self
        let date = time.date(on: Date(), calendar: .current)
        if ClockTime(of: picker.date, calendar: .current) != time { picker.setDate(date, animated: false) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    @MainActor
    final class Coordinator: NSObject {
        var parent: MinuteWheel
        init(_ parent: MinuteWheel) { self.parent = parent }

        @objc func changed(_ picker: UIDatePicker) {
            parent.time = ClockTime(of: picker.date, calendar: .current)
        }
    }
}
