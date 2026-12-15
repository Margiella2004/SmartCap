import AchooDesignSystem
import SwiftUI

/// #12. The fake Walgreens order page, in GoodRx's confirm layout: texts,
/// the prescription, where and when to pick it up, how to pay, the fine
/// print, then Back / Confirm refill. A real build would open Walgreens' own
/// page with the Rx number filled in; nothing here is sent anywhere.
struct RefillReviewScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var textsOn = true
    @State private var toast: String?

    var body: some View {
        let plan = model.refillPlan
        let medication = model.setup.medication

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: BrandSpace.tight) {
                    SmallTag(title: "Through Walgreens", symbol: "link")
                    Text(RefillCopy.reviewTitle)
                        .achooTypography(BrandType.onboardingTitle)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, BrandSpace.page)

                section("Updates") {
                    Button {
                        Haptics.play(.select)
                        textsOn.toggle()
                    } label: {
                        HStack(alignment: .top, spacing: BrandSpace.small) {
                            Image(systemName: textsOn ? "checkmark.square.fill" : "square")
                                .font(.system(size: 22))
                                .foregroundStyle(textsOn ? BrandColor.accent : DS.Colour.inkSecondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(RefillCopy.reviewTextsTitle).achooTypography(BrandType.fieldValue)
                                Text(RefillCopy.reviewTextsDetail).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(textsOn ? .isSelected : [])
                    .accessibilityIdentifier("review.texts")
                }

                band
                section("Prescription") {
                    VStack(alignment: .leading, spacing: BrandSpace.tight) {
                        Text(medication.nameWithStrength ?? "Your medication").achooTypography(BrandType.fieldValue)
                        line("Rx", "•••• 4821")
                        line("Quantity", "\(plan.lastBottleCount ?? model.setup.bottleCount)")
                    }
                }

                if let pharmacy = plan.pharmacy {
                    band
                    section("Pick up at", onEdit: {
                        dismiss()
                        model.openRefillSetup()
                    }) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pharmacy.name).achooTypography(BrandType.fieldValue)
                            Text(pharmacy.street).achooTypography(BrandType.body)
                            Text(RefillCopy.reviewPickupDetail)
                                .achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                        }
                    }
                }

                band
                section("Payment") {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(RefillCopy.reviewPayTitle).achooTypography(BrandType.fieldValue)
                        Text(RefillCopy.reviewPayDetail)
                            .achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                    }
                }

                band
                Text(RefillCopy.reviewFinePrint)
                    .achooTypography(BrandType.footnote)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Metrics.margin)
                    .padding(.vertical, BrandSpace.panel)
            }
            .padding(.bottom, BrandSpace.page)
        }
        .safeAreaInset(edge: .top, spacing: 0) { PushedTopBar(title: "Walgreens").background(BrandColor.card) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                HStack(spacing: BrandSpace.small) {
                    AchooAction("Back", style: .outline) { dismiss() }
                    AchooAction(RefillCopy.reviewConfirm) {
                        model.confirmRefillOrder(textsOn: textsOn)
                        if model.refillSheet == .orderConfirmed { dismiss() }
                    }
                    .accessibilityIdentifier("review.confirm")
                }
                .padding(.horizontal, Metrics.margin)
                .padding(.vertical, BrandSpace.small)
                .background(BrandColor.card)

                Button {
                    if let line = model.callPharmacy() { toast = line }
                } label: {
                    (Text(Image(systemName: "phone.fill")) + Text("  Need help? Call ") + Text(plan.pharmacy?.phone ?? "Walgreens").underline())
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(DS.Colour.ink)
                        .frame(maxWidth: .infinity, minHeight: BrandSize.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(BrandColor.accentWash)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.card)
        .toast($toast, duration: 2)
        .onAppear { textsOn = model.refillPlan.textsOff != true }
    }

    /// GoodRx's thick grey band between sections.
    private var band: some View {
        Rectangle().fill(BrandColor.paper).frame(height: 12)
    }

    private func section<Content: View>(_ title: String, onEdit: (() -> Void)? = nil,
                                        @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.small) {
            HStack {
                Text(title).achooTypography(BrandType.section)
                Spacer()
                if let onEdit {
                    Button("Edit", action: onEdit)
                        .achooTypography(BrandType.strong)
                        .foregroundStyle(BrandColor.accentDeep)
                        .frame(minWidth: BrandSize.touch, minHeight: BrandSize.touch)
                        .accessibilityLabel("Edit \(title.lowercased())")
                }
            }
            .frame(minHeight: BrandSize.touch)
            content()
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, BrandSpace.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func line(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).achooTypography(BrandType.body).foregroundStyle(DS.Colour.inkSecondary)
            Spacer()
            Text(value).achooTypography(BrandType.body)
        }
        .accessibilityElement(children: .combine)
    }
}
