import AchooDesignSystem
import SwiftUI

/// #11. Laid out like Hers' treatment page: the medication card with the
/// next refill and a gear, two small tiles (pills left, refills left), one
/// dark card for the thing to do now, then the pharmacy with Call and
/// Directions. Where the refill stands is a line of text, not a progress bar.
struct SupplyScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var showsRecount = false
    @State private var showsReview = false
    @State private var showsSettings = false
    @State private var toast: String?

    var body: some View {
        let status = model.supplyStatus()
        let plan = model.refillPlan
        let state = model.dose.state

        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                supplyHeader(status, pillsLeft: state.pillsLeft)

                actionCard(status, plan: plan)
                    .padding(.top, BrandSpace.tight)

                medicationCard(status, plan: plan)

                tile(symbol: "arrow.triangle.2.circlepath", label: RefillCopy.refillsLeftTerm,
                     value: plan.refillsLeft.map { "\($0) remaining" } ?? "Not known", info: true) {
                    showsSettings = true
                }

                if let pharmacy = plan.pharmacy {
                    pharmacyCard(pharmacy)
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, BrandSpace.small)
            .padding(.bottom, BrandSpace.page)
        }
        .safeAreaInset(edge: .top, spacing: 0) { PushedTopBar(title: "Supply").background(BrandColor.paper) }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .toast($toast, duration: 2)
        .navigationDestination(isPresented: $showsReview) { RefillReviewScreen() }
        .navigationDestination(isPresented: $showsSettings) { RefillSettingsScreen() }
        .sheet(isPresented: $showsRecount) {
            RefillPillCountSheet(
                initialCount: state.pillsLeft,
                onSave: { count in
                    model.updatePillCount(count)
                    showsRecount = false
                },
                onCancel: { showsRecount = false }
            )
        }
    }

    // MARK: Pills left

    /// A left-aligned page heading like the other screens, then the same
    /// segmented bar as Home, full width. When it needs you, the heading
    /// says what to do instead of the count. Tapping it recounts.
    private func supplyHeader(_ status: SupplyStatus, pillsLeft: Int) -> some View {
        Button {
            Haptics.play(.select)
            showsRecount = true
        } label: {
            SupplyHeading(pillsLeft: pillsLeft, status: status,
                          daysLeft: model.supplyDaysLeft, capacity: model.bottleCapacity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Recount pills")
        .accessibilityIdentifier("supply.count")
    }

    // MARK: Medication card

    private func medicationCard(_ status: SupplyStatus, plan: RefillPlan) -> some View {
        HStack(spacing: BrandSpace.medium) {
            ArtPanel(name: "art.supply.bottle")
                .frame(width: 92, height: 92)
                .background(BrandColor.quiet, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(model.setup.medication.nameWithStrength ?? model.dose.state.medicationName)
                    .achooTypography(BrandType.fieldValue)
                Text(title(status, plan: plan))
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
                if model.needsRenewal {
                    SmallTag(title: "Needs renewal", symbol: "exclamationmark", isWarning: true).padding(.top, 2)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: BrandSize.touch)
        }
        .padding(BrandSpace.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .settingsCard()
        .overlay(alignment: .topTrailing) {
            Button {
                Haptics.play(.buttonPress)
                showsSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(DS.Colour.ink)
                    .frame(width: BrandSize.touch, height: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Refill settings")
            .accessibilityIdentifier("supply.settings")
        }
    }

    // MARK: Small tiles

    private func tile(symbol: String, label: String, value: String, info: Bool = false,
                      action: @escaping () -> Void) -> some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            HStack(spacing: BrandSpace.small) {
                Image(systemName: symbol)
                    .font(.system(size: 16))
                    .foregroundStyle(DS.Colour.ink)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).achooTypography(BrandType.footnote).foregroundStyle(DS.Colour.inkSecondary)
                    Text(value).achooTypography(BrandType.strong).foregroundStyle(DS.Colour.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, BrandSpace.medium)
            .frame(maxWidth: .infinity, minHeight: 68)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .settingsCard()
        .overlay(alignment: .topTrailing) {
            if info {
                InfoTip(title: RefillCopy.refillsLeftTerm, text: RefillCopy.refillsLeftDefinition)
            }
        }
    }

    // MARK: Action card

    /// Hers' dark message card: what to do now, where things stand, and an
    /// arrow. Purple when it needs you.
    @ViewBuilder
    private func actionCard(_ status: SupplyStatus, plan: RefillPlan) -> some View {
        let line = RefillCopy.statusLine(status, pharmacy: plan.pharmacy?.name, order: plan.order, now: model.ladderNow())
        if let action = action(status, plan: plan) {
            Button {
                Haptics.play(.buttonPress)
                action.run()
            } label: {
                HStack(spacing: BrandSpace.small) {
                    Image(systemName: action.symbol)
                        .font(.system(size: 18))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(action.title).achooTypography(BrandType.fieldValue)
                        Text(line)
                            .achooTypography(BrandType.metadata)
                            .foregroundStyle(BrandColor.onBrandSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("supply.status")
                    }
                    Spacer(minLength: BrandSpace.tight)
                    HL.arrowRight.view(size: 18)
                }
                .foregroundStyle(BrandColor.onBrand)
                .multilineTextAlignment(.leading)
                .padding(BrandSpace.panel)
                .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
                .background(status.needsYou ? BrandColor.accent : BrandColor.accentDeep,
                            in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityIdentifier(action.identifier)
        } else {
            Text(line)
                .achooTypography(BrandType.body)
                .foregroundStyle(DS.Colour.inkSecondary)
                .padding(.horizontal, BrandSpace.tight)
                .padding(.vertical, BrandSpace.tight)
                .accessibilityIdentifier("supply.status")
        }
    }

    private struct SupplyAction {
        var title: String
        var symbol: String
        var identifier: String
        var run: () -> Void
    }

    private func action(_ status: SupplyStatus, plan: RefillPlan) -> SupplyAction? {
        switch status {
        case .good:
            return nil
        case .notSetUp:
            return SupplyAction(title: "Set up refills", symbol: "arrow.triangle.2.circlepath", identifier: "supply.setUp") {
                model.openRefillSetup()
            }
        case .orderNow, .orderToday, .out:
            if plan.pharmacy?.connects == true {
                return SupplyAction(title: "Order refill", symbol: "bag", identifier: "supply.order") { showsReview = true }
            } else if plan.pharmacy != nil {
                return SupplyAction(title: "I ordered it", symbol: "checkmark", identifier: "supply.ordered") {
                    model.markRefillOrdered()
                }
            }
            return SupplyAction(title: "Set up refills", symbol: "arrow.triangle.2.circlepath", identifier: "supply.setUp") {
                model.openRefillSetup()
            }
        case .ordered, .shouldBeReady, .pickUpBy:
            return SupplyAction(title: "I picked it up", symbol: "bag", identifier: "supply.pickedUp") {
                model.refillSheet = .pickedUp
            }
        case .delayed:
            return SupplyAction(title: "I picked it up", symbol: "bag", identifier: "supply.pickedUp") {
                model.refillSheet = .gotRefill
            }
        }
    }

    private func title(_ status: SupplyStatus, plan: RefillPlan) -> String {
        switch status {
        case .good: "Next refill around \(RefillCopy.day(orderBy()))"
        case .notSetUp: "Refills aren't set up"
        case .orderNow: "Order your refill soon"
        case .orderToday: "Order your refill today"
        case .ordered: "Refill ordered"
        case .shouldBeReady: "Should be ready"
        case .pickUpBy: "Pick up by \(RefillCopy.weekday(plan.order.map(RefillCopy.pickUpBy) ?? Date()))"
        case .delayed: "Refill delayed"
        case .out: "You're out of pills"
        }
    }

    /// The day the bottle reaches "Order now".
    private func orderBy() -> Date {
        let days = max(model.supplyDaysLeft - RefillCopy.orderNowDays, 0)
        return Calendar.current.date(byAdding: .day, value: days, to: model.ladderNow()) ?? Date()
    }

    // MARK: Pharmacy

    private func pharmacyCard(_ pharmacy: Pharmacy) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.small) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(pharmacy.name).achooTypography(BrandType.fieldValue)
                    Text(pharmacy.street).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                    OpenText(text: pharmacy.openText)
                }
                Spacer(minLength: 0)
                if pharmacy.connects { SmallTag(title: "Connected", symbol: "link") }
            }
            HStack(spacing: BrandSpace.tight) {
                AchooAction("Call", style: .quiet, leadingSymbol: "phone.fill", compact: true) {
                    if let line = model.callPharmacy() { toast = line }
                }
                AchooAction("Directions", style: .quiet, compact: true) { directions(to: pharmacy) }
            }
        }
        .padding(BrandSpace.panel)
        .frame(maxWidth: .infinity, alignment: .leading)
        .settingsCard()
    }

    private func directions(to pharmacy: Pharmacy) {
        // Opens Apple Maps with the route. No location of the person is sent.
        if let url = URL(string: "https://maps.apple.com/?daddr=\(pharmacy.latitude),\(pharmacy.longitude)") {
            UIApplicationOpener.open(url)
        }
    }

}

/// The Supply screen's heading: the count in black, then what to do in
/// purple when it needs you; the days it lasts; the segmented bar.
/// The state gallery uses it too.
struct SupplyHeading: View {
    let pillsLeft: Int
    let status: SupplyStatus
    let daysLeft: Int
    let capacity: Int

    var body: some View {
        let count = pillsLeft == 1 ? "1 pill left" : "\(pillsLeft) pills left"
        let action = RefillCopy.supplyHeading(status)
        let detail: String? = pillsLeft == 0 ? nil : (daysLeft == 1 ? "About 1 day" : "About \(daysLeft) days")
        // A state change: the count in black, then what to do in purple.
        let title: Text = if let action {
            Text(count + " ").foregroundStyle(DS.Colour.ink) + Text(action).foregroundStyle(BrandColor.accent)
        } else {
            Text(count).foregroundStyle(DS.Colour.ink)
        }

        VStack(alignment: .leading, spacing: BrandSpace.micro) {
            title
                .achooTypography(BrandType.onboardingTitle)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail)
                    .achooTypography(BrandType.body)
                    .foregroundStyle(DS.Colour.inkSecondary)
            }
            SupplyBar(pillsLeft: pillsLeft, capacity: capacity, gap: 3)
                .frame(height: 28)
                .padding(.top, BrandSpace.medium)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
