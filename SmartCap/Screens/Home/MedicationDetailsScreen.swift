import AchooDesignSystem
import SwiftUI

/// Name, dose, time of day, pills left and the refill warning, as a plain list.
struct MedicationDetailsScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var showsPillCount = false

    static let refillWarningAt = 5

    var body: some View {
        let state = model.dose.state
        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.section) {
                AchooPageTitle("Your medication")

                VStack(spacing: 0) {
                    row("Name", model.medication?.name ?? "Your medication")
                    divider
                    row("Dose", doseText)
                    divider
                    row("Time of day", "\(state.window.label) · \(state.window.rangeText)")
                    divider
                    Button { showsPillCount = true } label: {
                        row("Pills left", "\(state.pillsLeft)", showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Changes the pill count")
                    divider
                    row("Refill warning", "At \(Self.refillWarningAt) left")
                }
                .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card))
                .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(BrandColor.cardBorder) }

                if state.pillsLeft <= Self.refillWarningAt {
                    AchooBadge("Time to refill: \(state.pillsLeft) left", tone: .warning, icon: .important)
                }
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.top, BrandSpace.tight)
            .padding(.bottom, 40)
        }
        .background { AchooBackdrop(.workflow) }
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(BrandColor.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .sheet(isPresented: $showsPillCount) {
            RefillPillCountSheet(
                initialCount: state.pillsLeft,
                onSave: { count in
                    model.updatePillCount(count)
                    showsPillCount = false
                },
                onCancel: { showsPillCount = false }
            )
        }
    }

    private var doseText: String {
        guard let medication = model.medication else { return "Not set" }
        let strength = medication.strength ?? Medication.all.first { $0.id == medication.id }?.strength
        return strength ?? "Not set"
    }

    private var divider: some View {
        Rectangle().fill(DS.Colour.line).frame(height: 1).padding(.leading, BrandSpace.panel)
    }

    private func row(_ title: String, _ value: String, showsChevron: Bool = false) -> some View {
        HStack(spacing: BrandSpace.small) {
            VStack(alignment: .leading, spacing: 2) {
                AchooText(title, BrandType.fieldValue)
                Text(value).secondaryStyle()
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DS.Colour.inkTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, BrandSpace.panel)
        .frame(minHeight: DS.Space.rowHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct RefillPillCountSheet: View {
    @Environment(\.palette) private var palette
    @State private var count: Int
    let onSave: (Int) -> Void
    let onCancel: () -> Void

    init(initialCount: Int, onSave: @escaping (Int) -> Void, onCancel: @escaping () -> Void) {
        self._count = State(initialValue: initialCount)
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Pills in the bottle")
                .achooTypography(BrandType.hero)
                .padding(.top, 12)

            HStack {
                Text("Remaining count")
                    .achooTypography(BrandType.searchLabel)
                Spacer(minLength: 12)
                CountStepper(value: $count, range: 0...180, label: "Pills in the bottle")
            }

            HelperText("Update this when you refill your bottle or adjust your count.")

            Spacer(minLength: 0)

            VStack(spacing: 4) {
                PrimaryButton("Save") { onSave(count) }
                LinkButton("Cancel", action: onCancel)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 24)
        .padding(.bottom, 12)
        .foregroundStyle(palette.ink)
        .background(palette.paper.ignoresSafeArea())
        .presentationDetents([.height(340), .medium])
        .presentationBackground(BrandColor.paper)
        .presentationDragIndicator(.visible)
    }
}
