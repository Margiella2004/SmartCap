import AchooDesignSystem
import SwiftUI

/// After today's check-in: the symptoms that have been at None for a few
/// check-ins in a row (SymptomTracker). Gone stops following them; Still
/// there asks again after another streak; the ✕ or a swipe asks next time.
struct StillNoticingSheet: View {
    let symptoms: [SymptomTracker.Tracked]
    /// Called once: the ones marked gone and the ones still there. Anything
    /// unanswered is asked about again after the next check-in.
    let onAnswer: (_ gone: [String], _ kept: [String]) -> Void
    let onClose: () -> Void

    @State private var answers: [String: Bool] = [:]

    var body: some View {
        Group {
            if let only = symptoms.first, symptoms.count == 1 {
                SheetLayout(
                    title: "Still noticing \(Self.lower(only.name))?",
                    message: "You've had none for \(only.noneStreak) check-ins in a row.",
                    onClose: onClose,
                    buttons: {
                    PrimaryButton("No, it's gone") { onAnswer([only.name], []) }
                        .accessibilityIdentifier("symptoms.gone")
                    AchooAction("Yes, still there", style: .outline) { onAnswer([], [only.name]) }
                        .accessibilityIdentifier("symptoms.kept")
                })
            } else {
                SheetLayout(
                    title: "Still noticing these?",
                    message: "Each has been None for a few check-ins in a row.",
                    onClose: onClose
                ) {
                    VStack(spacing: 0) {
                        ForEach(symptoms, id: \.name) { symptom in
                            row(symptom)
                            if symptom.name != symptoms.last?.name {
                                Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
                            }
                        }
                    }
                    .padding(.top, BrandSpace.medium)
                } buttons: {
                    PrimaryButton("Done") {
                        onAnswer(
                            symptoms.map(\.name).filter { answers[$0] == true },
                            symptoms.map(\.name).filter { answers[$0] == false }
                        )
                    }
                    .accessibilityIdentifier("symptoms.done")
                }
            }
        }
        .fittedSheet()
    }

    /// A symptom with two choices: Still there, Gone.
    private func row(_ symptom: SymptomTracker.Tracked) -> some View {
        HStack(spacing: BrandSpace.tight) {
            Text(symptom.name)
                .achooTypography(BrandType.fieldValue)
                .foregroundStyle(DS.Colour.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            choice("Still there", isOn: answers[symptom.name] == false) { answers[symptom.name] = false }
            choice("Gone", isOn: answers[symptom.name] == true) { answers[symptom.name] = true }
        }
        .padding(.vertical, BrandSpace.small)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(symptom.name)
    }

    private func choice(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            Text(title)
        }
        .buttonStyle(CapsuleChoiceStyle(isFilled: isOn))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// "nausea", "trouble sleeping": the name inside a sentence.
    static func lower(_ name: String) -> String {
        guard let first = name.first else { return name }
        return first.lowercased() + name.dropFirst()
    }
}
