import AchooDesignSystem
import SwiftUI

/// The scan read the name but not everything else. After Turo's licence
/// check: a title and one line, a "Scan again" button, then one row per
/// detail with what was read on the right, or "Add" where nothing was, and
/// "Save and continue" at the bottom. The missing details are asked next.
struct ScanCheckScreen: View {
    @Environment(OnboardingModel.self) private var model

    private var match: LabelMatch? {
        model.partialLabel ?? LabelParser.parse("SERTRALINE HCL TABLET")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: BrandSpace.tight) {
                        Text("Check your label")
                            .achooTypography(BrandType.onboardingTitle)
                            .accessibilityAddTraits(.isHeader)
                        Text("We couldn't read everything. Add what's missing.")
                            .achooTypography(BrandType.body)
                            .foregroundStyle(DS.Colour.inkSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, BrandSpace.small)

                    AchooAction("Scan again", style: .outline) {
                        model.path.removeAll { $0 == .scanCheck }
                        model.push(.labelScan)
                    }
                    .accessibilityIdentifier("scanCheck.rescan")
                    .padding(.top, BrandSpace.page)

                    Rectangle().fill(DS.Colour.line).frame(height: 1)
                        .padding(.top, BrandSpace.page)

                    if let match {
                        VStack(spacing: 0) {
                            row("Medication", match.medication.name)
                            row("Form", match.form?.title)
                            row("Strength", match.strengthMg.map(MedicationCatalog.strengthText))
                            row("Pills in the bottle", match.quantity.map(String.init))
                        }
                    }
                }
                .padding(.horizontal, Metrics.margin)
            }
            .scrollBounceBehavior(.basedOnSize)

            PrimaryButton("Save and continue") { save() }
                .accessibilityIdentifier("scanCheck.continue")
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, BrandSpace.tight)
        }
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
    }

    /// A detail: its name on the left, what was read on the right, or "Add".
    private func row(_ label: String, _ value: String?) -> some View {
        HStack {
            Text(label).achooTypography(BrandType.body).foregroundStyle(DS.Colour.ink)
            Spacer(minLength: BrandSpace.small)
            if let value {
                Text(value).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
            } else {
                Button("Add") { save() }
                    .achooTypography(BrandType.action)
                    .foregroundStyle(BrandColor.accent)
                    .frame(minHeight: BrandSize.touch)
                    .accessibilityLabel("Add \(label.lowercased())")
            }
        }
        .frame(minHeight: 56)
        .accessibilityElement(children: value == nil ? .contain : .combine)
    }

    /// Keeps what was read; the next steps ask for what's missing.
    private func save() {
        guard let match else { return }
        model.partialLabel = nil
        model.useLabel(match)
    }
}
