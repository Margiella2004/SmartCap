import AchooDesignSystem
import SwiftUI

/// C. Medication.
struct MedicationScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var query = ""

    var body: some View {
        Screen(title: "Which medication is in this bottle?") {
            VStack(alignment: .leading, spacing: 0) {
                SearchField(text: $query)
                    .padding(.bottom, 8)

                ForEach(results) { medication in
                    CheckRow(title: medication.label, isSelected: model.medication == medication) {
                        model.toggleMedication(medication)
                        Haptics.play(.select)
                    }
                }

                if model.medication != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Pills in the bottle")
                                .achooTypography(BrandType.searchLabel)
                            Spacer(minLength: 12)
                            CountStepper(value: pillCount, range: 1...180, label: "Pills in the bottle")
                        }
                        HelperText("Your cap counts each pill as you take it.")
                    }
                    .padding(.top, 28)
                    .transition(.opacity.combined(with: .offset(y: 8)))
                }
            }
            .animation(.cap, value: model.medication)
        } footer: {
            PrimaryButton("Continue") { model.advance() }
                .disabled(model.medication == nil)
        }
    }

    /// Matches on the generic or brand name. "Other" always stays, so there's a way forward.
    private var results: [Medication] {
        let term = query.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return Medication.all }
        return Medication.all.filter { medication in
            medication.id == "other"
                || medication.name.localizedCaseInsensitiveContains(term)
                || (medication.brand?.localizedCaseInsensitiveContains(term) ?? false)
        }
    }

    private var pillCount: Binding<Int> {
        Binding(get: { model.pillCount }, set: { model.setPillCount($0) })
    }
}
