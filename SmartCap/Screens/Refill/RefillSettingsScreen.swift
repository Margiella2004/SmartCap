import AchooDesignSystem
import SwiftUI

/// #28. Refills in Settings: the method, the pharmacy, refills left and
/// reminders. Changing the method or pharmacy reopens the setup steps.
struct RefillSettingsScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let plan = model.refillPlan

        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                VStack(spacing: 0) {
                    row("How you refill", plan.method?.title ?? "Not set") { model.openRefillSetup() }
                    divider
                    row("Pharmacy", plan.pharmacy.map { "\($0.name), \($0.street)" } ?? "Not set") { model.openRefillSetup() }
                }
                .settingsCard()

                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        Text(RefillCopy.refillsLeftTerm).achooTypography(BrandType.fieldValue)
                        InfoTip(title: RefillCopy.refillsLeftTerm, text: RefillCopy.refillsLeftDefinition)
                        Spacer()
                        CountStepper(value: Binding(
                            get: { model.refillPlan.refillsLeft ?? 0 },
                            set: { value in
                                model.refillPlan.refillsLeft = value
                                model.saveProgress()
                            }
                        ), range: 0...11, label: "Refills left")
                    }
                    .padding(.horizontal, BrandSpace.panel)
                    .frame(minHeight: DS.Space.rowHeight)
                    divider
                    Toggle(isOn: Binding(
                        get: { model.refillPlan.remindersOff != true },
                        set: { on in
                            model.refillPlan.remindersOff = on ? nil : true
                            model.saveProgress()
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Refill reminders").achooTypography(BrandType.fieldValue)
                            Text("At a week and 3 days left").achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                        }
                    }
                    .tint(BrandColor.accent)
                    .padding(.horizontal, BrandSpace.panel)
                    .frame(minHeight: DS.Space.rowHeight)
                }
                .settingsCard()

                Text("Reminders never show your medication or pharmacy on the lock screen.")
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .padding(.horizontal, BrandSpace.tight)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, BrandSpace.small)
            .padding(.bottom, BrandSpace.page)
        }
        .safeAreaInset(edge: .top, spacing: 0) { PushedTopBar(title: "Refills").background(BrandColor.paper) }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
    }

    private var divider: some View {
        Rectangle().fill(DS.Colour.line).frame(height: 1).padding(.leading, BrandSpace.panel)
    }

    private func row(_ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
                    Text(value).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                }
                Spacer(minLength: 0)
                HL.chevronRight.view(size: 16).foregroundStyle(DS.Colour.inkTertiary)
            }
            .padding(.horizontal, BrandSpace.panel)
            .frame(minHeight: DS.Space.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
    }
}
