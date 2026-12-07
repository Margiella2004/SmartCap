import SwiftUI

/// D. When you take it.
struct TimingScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        Screen(title: "When do you usually take it?") {
            VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
                ForEach(DoseTime.allCases) { time in
                    SelectableRow(
                        title: time.name,
                        isSelected: !model.isDoseTimeUnsure && model.doseTime == time
                    ) {
                        model.selectDoseTime(time)
                        Haptics.play(.select)
                    }
                }

                SelectableRow(title: "Not sure", isSelected: model.isDoseTimeUnsure) {
                    model.selectDoseTimeUnsure()
                    Haptics.play(.select)
                }

                if model.isDoseTimeUnsure {
                    HelperText("That's okay. Check with your prescriber, and you can change this later.")
                        .padding(.top, 4)
                        .transition(.opacity)
                }
            }
            .animation(.cap, value: model.isDoseTimeUnsure)
        } footer: {
            PrimaryButton("Continue") { model.advance() }
        }
    }
}
