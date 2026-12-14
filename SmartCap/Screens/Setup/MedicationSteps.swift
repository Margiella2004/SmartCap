import AchooDesignSystem
import SwiftUI
import UIKit

/// M3. Only the forms that exist for this medication and that the cap can count.
struct MedicationTypeScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let draft = model.setup.medication
        let forms = draft.catalog?.forms ?? MedicationForm.allCases

        StepScreen(art: ArtName.type, title: "Choose the medication type") {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                GroupLabel("Common forms")
                GroupedCard {
                    ForEach(forms, id: \.self) { form in
                        ChoiceRow(
                            title: form.title, isSelected: draft.form == form,
                            showsDivider: form != forms.last
                        ) { model.selectForm(form) }
                    }
                }
                if model.setup.labelFields.contains(.form) { FromLabelCaption() }

                GroupedCard {
                    ChoiceRow(title: "Liquid", isSelected: false, isDisabled: true, showsDivider: false) {}
                }
                .padding(.top, BrandSpace.small)
                HelperText("Your cap counts pills by weight, so it can't track liquid doses.")
            }
        } footer: {
            PrimaryButton("Next") { model.advance() }
                .disabled(draft.form == nil)
        }
        .medicationHeader(draft)
    }
}

/// M4. The common strengths, or a custom one.
struct MedicationStrengthScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var showsCustom = false

    var body: some View {
        let draft = model.setup.medication
        let common = draft.form.flatMap { draft.catalog?.strengths[$0] } ?? []
        let custom = draft.strengthMg.flatMap { common.contains($0) ? nil : $0 }
        let strengths = common + (custom.map { [$0] } ?? [])

        StepScreen(art: nil, title: "Choose the strength") {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                GroupedCard {
                    ForEach(strengths, id: \.self) { mg in
                        ChoiceRow(
                            title: MedicationCatalog.strengthText(mg),
                            isSelected: draft.strengthMg == mg,
                            showsDivider: mg != strengths.last
                        ) { model.selectStrength(mg) }
                    }
                }
                if model.setup.labelFields.contains(.strength) { FromLabelCaption() }

                HStack(alignment: .firstTextBaseline, spacing: BrandSpace.micro) {
                    Text("Don't see your strength?").captionStyle()
                    Button { showsCustom = true } label: {
                        Text("Add a custom one").captionStyle().underline()
                            .frame(minHeight: BrandSize.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        } footer: {
            PrimaryButton("Next") { model.advance() }
                .disabled(draft.strengthMg == nil)
        }
        .medicationHeader(draft)
        .sheet(isPresented: $showsCustom) {
            CustomStrengthSheet(initial: custom) { model.selectStrength($0) }
        }
    }
}

/// A number and a unit. Only mg can be chosen in this version.
private struct CustomStrengthSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @FocusState private var isFocused: Bool
    let onSave: (Double) -> Void

    init(initial: Double?, onSave: @escaping (Double) -> Void) {
        _text = State(initialValue: initial.map { $0 == $0.rounded() ? String(Int($0)) : String($0) } ?? "")
        self.onSave = onSave
    }

    private var value: Double? {
        guard let number = Double(text.replacingOccurrences(of: ",", with: ".")), number > 0, number <= 1000 else {
            return nil
        }
        return number
    }

    var body: some View {
        NavigationStack {
            Screen(title: "Add a custom strength") {
                VStack(alignment: .leading, spacing: BrandSpace.small) {
                    GroupedCard {
                        GroupedRow(title: "Strength", showsDivider: false) {
                            TextField("0", text: $text)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .achooTypography(BrandType.fieldValue)
                                .focused($isFocused)
                                .frame(maxWidth: 120)
                                .accessibilityLabel("Strength")
                        }
                    }
                    GroupLabel("Unit").padding(.top, BrandSpace.small)
                    GroupedCard {
                        ChoiceRow(title: "mg", isSelected: true) {}
                        ChoiceRow(title: "mcg", isSelected: false, isDisabled: true) {}
                        ChoiceRow(title: "g", isSelected: false, isDisabled: true, showsDivider: false) {}
                    }
                }
            } footer: {
                PrimaryButton("Save") {
                    if let value { onSave(value) }
                    dismiss()
                }
                .disabled(value == nil)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .onAppear { isFocused = true }
        }
        .tint(BrandColor.ink)
        .presentationDetents([.large])
        .presentationCornerRadius(0)
    }
}

/// M5. Morning or night. No clock time: the reminder follows the routine.
/// The dose is every day, one each time; Settings can change the count.
struct MedicationScheduleScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let draft = model.setup.medication

        StepScreen(art: nil, title: "Set a schedule") {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                GroupLabel("Morning or night?")
                TimeOfDayCard(time: .morning, isSelected: model.setup.timeOfDay == .morning) {
                    model.selectTimeOfDay(.morning)
                }
                TimeOfDayCard(time: .night, isSelected: model.setup.timeOfDay == .night) {
                    model.selectTimeOfDay(.night)
                }
            }
        } footer: {
            PrimaryButton("Next") { model.advance() }
                .disabled(model.setup.timeOfDay == nil)
        }
        .medicationHeader(draft)
    }
}

/// A sun or moon card with a radio. Selecting it turns the symbol a little and lets it settle.
struct TimeOfDayCard: View {
    let time: DoseTimeOfDay
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turn = 0.0

    var body: some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            HStack(spacing: BrandSpace.small) {
                Image(systemName: time == .morning ? "sun.max" : "moon")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(DS.Colour.ink)
                    .rotationEffect(.degrees(turn))
                    .frame(width: 53, height: 53)
                    .background(BrandColor.quiet, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(DS.Colour.line) }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(time == .morning ? "Morning" : "Night")
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(DS.Colour.ink)
                    Text(time == .morning ? "Before noon" : "After 6 pm").secondaryStyle()
                }
                Spacer(minLength: BrandSpace.tight)
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 24))
                    .foregroundStyle(isSelected ? DS.Colour.ink : DS.Colour.inkTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.leading, 13)
            .padding(.trailing, BrandSpace.medium)
            .frame(minHeight: 78)
            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous)
                    .strokeBorder(isSelected ? DS.Colour.ink : DS.Colour.line, lineWidth: isSelected ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .animation(DS.Motion.fadeQuick, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .onChange(of: isSelected) { _, selected in
            guard selected, !reduceMotion else { return }
            // The sun's rays turn 15°, the moon tilts 10°, then settle.
            turn = time == .morning ? 15 : -10
            withAnimation(DS.Motion.springSnappy.delay(DS.Motion.seconds(0.05))) { turn = 0 }
        }
    }
}

/// M6. The start date drives the treatment phase everywhere.
struct MedicationStartScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var showsCalendar = false

    private var date: Binding<Date> {
        Binding(
            get: { model.setup.treatmentStartDate ?? Date() },
            set: { model.setStartDate($0) }
        )
    }

    private func isChosen(_ chip: SetupState.StartChip) -> Bool {
        guard let start = model.setup.treatmentStartDate,
              let target = Calendar.current.date(byAdding: .day, value: -chip.daysAgo, to: Date()) else { return false }
        return Calendar.current.isDate(start, inSameDayAs: target)
    }

    var body: some View {
        StepScreen(art: ArtName.start, title: "When did you start taking it?") {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                Button {
                    Haptics.play(.buttonPress)
                    withAnimation(DS.Motion.springStandard) { showsCalendar.toggle() }
                } label: {
                    HStack {
                        Text("Start date")
                            .achooTypography(BrandType.fieldValue)
                            .foregroundStyle(DS.Colour.ink)
                        Spacer(minLength: BrandSpace.tight)
                        Text(date.wrappedValue.formatted(.dateTime.month(.abbreviated).day().year()))
                            .achooTypography(BrandType.body)
                            .foregroundStyle(DS.Colour.ink)
                            .contentTransition(.numericText())
                    }
                    .padding(.leading, DS.Space.cardPadding)
                    .padding(.trailing, 29)
                    .frame(minHeight: 50)
                    .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Start date")
                .accessibilityValue(date.wrappedValue.formatted(date: .long, time: .omitted))
                .accessibilityHint(showsCalendar ? "Hides the calendar" : "Shows the calendar")

                if showsCalendar {
                    DatePicker("Start date", selection: date, in: ...Date(), displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .tint(BrandColor.navy)
                        .padding(.horizontal, BrandSpace.tight)
                        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous)
                                .strokeBorder(BrandColor.cardBorder)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
                }
                FlowLayout(spacing: BrandSpace.tight) {
                    ForEach(SetupState.StartChip.allCases) { chip in
                        ChoiceChip(title: chip.title, isSelected: isChosen(chip)) {
                            let day = Calendar.current.date(byAdding: .day, value: -chip.daysAgo, to: Date()) ?? Date()
                            withAnimation(DS.Motion.fadeQuick) { model.setStartDate(day) }
                        }
                    }
                }
                .padding(.top, BrandSpace.tight)
                HelperText("This helps us tailor tips to where you are in treatment.")
                    .padding(.top, BrandSpace.tight)
            }
        } footer: {
            PrimaryButton("Next") { model.advance() }
        }
        .medicationHeader(model.setup.medication)
        .onAppear {
            // Defaults to today.
            if model.setup.treatmentStartDate == nil { model.setStartDate(Date()) }
        }
    }
}

/// M7. The number the screw-on step's count is checked against.
struct MedicationPillsScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let count = model.setup.bottleCount

        StepScreen(art: ArtName.bottle, title: "How many pills are in the bottle?") {
            VStack(spacing: BrandSpace.small) {
                HStack(spacing: BrandSpace.panel) {
                    stepButton("minus", label: "One fewer") { model.setBottleCount(count - 1) }
                        .disabled(count <= 1)
                    Text("\(count)")
                        .font(DS.Typo.count)
                        .foregroundStyle(DS.Colour.ink)
                        .contentTransition(.numericText(value: Double(count)))
                        .frame(minWidth: 96)
                        .accessibilityHidden(true)
                    stepButton("plus", label: "One more") { model.setBottleCount(count + 1) }
                        .disabled(count >= 180)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, BrandSpace.medium)
                .animation(DS.Motion.springSnappy, value: count)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Pills in the bottle")
                .accessibilityValue("\(count)")
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: model.setBottleCount(count + 1)
                    case .decrement: model.setBottleCount(count - 1)
                    @unknown default: break
                    }
                }

                if model.setup.labelFields.contains(.quantity) { FromLabelCaption() }
                HelperText("Check your label for 'Qty'. Your cap counts each pill as you take it.")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } footer: {
            PrimaryButton("Next") { model.advance() }
        }
        .medicationHeader(model.setup.medication)
    }

    private func stepButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(DS.Colour.ink)
                .frame(width: 56, height: 56)
                .background(DS.Colour.card, in: Circle())
                .overlay { Circle().strokeBorder(DS.Colour.line) }
        }
        .buttonStyle(PressScaleButtonStyle())
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}

/// M8. Everything so far, with a way back to each part.
struct MedicationReviewScreen: View {
    @Environment(OnboardingModel.self) private var model

    private var displayName: Binding<String> {
        Binding(get: { model.setup.medication.displayName ?? "" }, set: { model.setup.medication.displayName = $0 })
    }

    private var notes: Binding<String> {
        Binding(get: { model.setup.medication.notes ?? "" }, set: { model.setup.medication.notes = $0 })
    }

    var body: some View {
        let setup = model.setup
        let draft = setup.medication
        let form = draft.form ?? .tablet

        ScrollView {
            VStack(spacing: 0) {
                medicationTile(form)
                AchooText(draft.name ?? "Your medication", BrandType.hero, color: DS.Colour.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, BrandSpace.small)
                if let strength = draft.strengthText {
                    Text("\(strength) · \(form.title)")
                        .captionStyle()
                        .foregroundStyle(DS.Colour.ink)
                }

                HStack {
                    Text("Schedule")
                        .achooTypography(AchooTypeToken(.inter, 20, 28, relativeTo: .title3))
                        .foregroundStyle(DS.Colour.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: BrandSpace.tight)
                }
                .padding(.leading, 17)
                .padding(.top, BrandSpace.small)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Every day").achooTypography(BrandType.fieldValue)
                    Text(setup.scheduleText).achooTypography(BrandType.searchLabel)
                    Rectangle().fill(DS.Colour.line).frame(height: 1)
                    Text(setup.startedText())
                        .achooTypography(BrandType.body)
                        .foregroundStyle(DS.Colour.inkTertiary)
                        .padding(.top, 4)
                }
                .foregroundStyle(DS.Colour.ink)
                .padding(.horizontal, 17)
                .padding(.top, 18)
                .padding(.bottom, 26)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .accessibilityElement(children: .combine)

            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar { PrimaryButton("Next") { model.advance() } }
        }
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
    }

    /// The medication's picture: the supplied image, or a tablet mark on the accent tint.
    private func medicationTile(_ form: MedicationForm) -> some View {
        let art = form == .capsule ? ArtName.capsule : ArtName.tablet
        return Group {
            if UIImage(named: art) != nil {
                Image(art).resizable().scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                    .fill(BrandColor.accent.opacity(0.4))
                    .overlay {
                        RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                            .strokeBorder(BrandColor.accent, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    }
                    .overlay {
                        Image(systemName: form == .capsule ? "capsule.lefthalf.filled" : "circle.and.line.horizontal")
                            .font(.system(size: 30, weight: .regular))
                            .foregroundStyle(Color(red: 0.72, green: 0.33, blue: 0.05))
                    }
            }
        }
        .frame(width: 70, height: 70)
        .accessibilityHidden(true)
    }

    private func editLink(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("Edit")
                .achooTypography(BrandType.medium)
                .foregroundStyle(DS.Colour.ink)
                .frame(minWidth: BrandSize.touch, minHeight: BrandSize.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func reviewCard<Lines: View>(
        _ title: String, edit route: Route, @ViewBuilder lines: () -> Lines
    ) -> some View {
        HStack(alignment: .center, spacing: BrandSpace.small) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .achooTypography(BrandType.fieldValue)
                    .accessibilityAddTraits(.isHeader)
                lines()
                    .foregroundStyle(DS.Colour.inkSecondary)
            }
            Spacer(minLength: BrandSpace.tight)
            editLink("Edit \(title.lowercased())") { model.editFromReview(route) }
        }
        .padding(.leading, DS.Space.cardPadding)
        .padding(.trailing, BrandSpace.tight)
        .padding(.vertical, BrandSpace.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous).strokeBorder(BrandColor.cardBorder)
        }
    }

    private func field(_ title: String, text: Binding<String>, lines: Int) -> some View {
        TextField(title, text: text, axis: .vertical)
            .lineLimit(lines...max(lines, 5))
            .achooTypography(BrandType.body)
            .tint(DS.Colour.ink)
            .padding(.horizontal, BrandSpace.medium)
            .padding(.vertical, BrandSpace.small)
            .frame(minHeight: BrandSize.touch)
            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder) }
            .accessibilityLabel(title)
    }
}

/// M9. Reminders about things that may not mix well. Not an interaction check.
struct MedicationWatchScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        StepScreen(art: ArtName.watch, title: InteractionCopy.title, message: InteractionCopy.body) {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                GroupedCard {
                    ForEach(MedicationDraft.WatchItem.allCases, id: \.self) { item in
                        let isOn = model.setup.medication.watchFor.contains(item)
                        VStack(alignment: .leading, spacing: 4) {
                            Toggle(isOn: Binding(
                                get: { isOn },
                                set: { value in
                                    Haptics.play(.select)
                                    withAnimation(DS.Motion.springStandard) { model.setWatch(item, value) }
                                }
                            )) {
                                Text(InteractionCopy.title(item))
                                    .achooTypography(BrandType.fieldValue)
                                    .foregroundStyle(DS.Colour.ink)
                            }
                            .tint(DS.Colour.ink)
                            if let helper = InteractionCopy.helper(item) {
                                Text(helper).captionStyle().fixedSize(horizontal: false, vertical: true)
                            }
                            if isOn {
                                Text(InteractionCopy.whenOn(item))
                                    .captionStyle()
                                    .fixedSize(horizontal: false, vertical: true)
                                    .transition(.opacity)
                            }
                        }
                        .padding(.horizontal, DS.Space.cardPadding)
                        .padding(.vertical, BrandSpace.small)
                        .frame(minHeight: DS.Space.rowHeightCompact)
                        .overlay(alignment: .bottom) {
                            if item != MedicationDraft.WatchItem.allCases.last {
                                Rectangle().fill(DS.Colour.line).frame(height: 1)
                                    .padding(.leading, DS.Space.cardPadding)
                            }
                        }
                    }
                }
                HelperText(InteractionCopy.footer)
            }
        } footer: {
            PrimaryButton("Done") {
                Haptics.play(.success)
                model.advance()
            }
        }
        .medicationHeader(model.setup.medication)
    }
}
