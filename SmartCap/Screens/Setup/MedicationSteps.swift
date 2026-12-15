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
            .sheetCloseToolbar { dismiss() }
            .onAppear { isFocused = true }
        }
        .tint(BrandColor.ink)
        .presentationDetents([.large])
        .presentationCornerRadius(0)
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
