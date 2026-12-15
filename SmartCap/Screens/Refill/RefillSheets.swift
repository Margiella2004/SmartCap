import AchooDesignSystem
import SwiftUI

/// #13–18 and the explainer: every refill sheet, sliding up over a dimmed Home.
struct RefillSheetView: View {
    @Environment(OnboardingModel.self) private var model
    let sheet: RefillSheet
    @State private var toast: String?

    var body: some View {
        if sheet == .autoExplainer {
            AutoRefillExplainer(onDone: close)
        } else {
            content
                .fittedSheet()
                .toast($toast, duration: 2)
        }
    }

    private var pharmacyName: String { model.refillPlan.pharmacy?.name ?? "Your pharmacy" }
    private func close() { model.refillSheet = nil }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .autoExplainer:
            EmptyView()

        // #13 Snoonu: the time, a big check, one line, one button.
        case .orderConfirmed:
            VStack(spacing: BrandSpace.medium) {
                if let order = model.refillPlan.order {
                    Label(order.placedAt.formatted(date: .abbreviated, time: .shortened), systemImage: "clock")
                        .achooTypography(BrandType.footnote)
                        .foregroundStyle(DS.Colour.inkSecondary)
                }
                Image(systemName: "checkmark")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(BrandColor.onBrand)
                    .frame(width: 52, height: 52)
                    .background(BrandColor.accent, in: Circle())
                    .accessibilityHidden(true)
                VStack(spacing: BrandSpace.micro) {
                    Text(RefillCopy.confirmedTitle)
                        .achooTypography(BrandType.sheet)
                        .accessibilityAddTraits(.isHeader)
                    Text(RefillCopy.confirmedBody(pharmacyName, readyAround: model.refillPlan.order?.readyAround))
                        .achooTypography(BrandType.body)
                        .foregroundStyle(DS.Colour.inkSecondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                AchooAction("Done", style: .quiet, action: close)
                    .accessibilityIdentifier("sheet.done")
                    .padding(.top, BrandSpace.tight)
            }
            .foregroundStyle(DS.Colour.ink)
            .padding(.horizontal, BrandSpace.page)
            .padding(.top, BrandSpace.page)
            .padding(.bottom, BrandSpace.small)

        // #14 Blue Bottle and Zomato: a calm icon, a title, one line, two buttons.
        case .orderError:
            CenteredSheet(symbol: "exclamationmark", title: RefillCopy.errorTitle, message: RefillCopy.errorBody, onClose: close) {
                AchooAction("Call \(pharmacyName)", leadingSymbol: "phone.fill") {
                    if let line = model.callPharmacy() { toast = line }
                }
                AchooAction("Try again", style: .outline, action: close)
            }

        // #15 Dott: a small header, one question, plain rows.
        case .pickedUp:
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    Text("Your refill").achooTypography(BrandType.strong)
                    HStack { Spacer(); SheetCloseButton(action: close) }
                }
                .frame(height: BrandSize.touch)
                .padding(.horizontal, -BrandSpace.small)
                Text(RefillCopy.pickedUpTitle)
                    .achooTypography(BrandType.fieldValue)
                    .padding(.top, BrandSpace.medium)
                    .padding(.bottom, BrandSpace.tight)
                    .accessibilityAddTraits(.isHeader)
                ListRow(title: "Picked it up", symbol: "checkmark", identifier: "pickup.yes") {
                    model.refillSheet = .gotRefill
                }
                ListRow(title: "Not yet", symbol: "clock", identifier: "pickup.notYet") {
                    model.refillNotPickedUpYet()
                }
                ListRow(title: "It's delayed", symbol: "exclamationmark.circle", identifier: "pickup.delayed") {
                    model.refillIsDelayed()
                }
            }
            .foregroundStyle(DS.Colour.ink)
            .padding(.horizontal, BrandSpace.page)
            .padding(.top, BrandSpace.small)
            .padding(.bottom, BrandSpace.page)

        // #16
        case .gotRefill:
            GotRefillSheet(
                lastCount: model.refillPlan.lastBottleCount ?? model.setup.bottleCount,
                asksRefillsLeft: model.refillPlan.refillsLeft == nil,
                onSave: { model.receiveRefill(count: $0, refillsLeft: $1) },
                onClose: close
            )

        // #17 Careem and Keeta: a calm line, the usual causes, a call, OK.
        case .delayed:
            SheetLayout(title: RefillCopy.delayedTitle, message: RefillCopy.delayedBody, onClose: close) {
                Button {
                    if let line = model.callPharmacy() { toast = line }
                } label: {
                    Label("Call \(pharmacyName)", systemImage: "phone.fill")
                        .labelStyle(PhoneLabelStyle())
                        .achooTypography(BrandType.strong)
                        .foregroundStyle(BrandColor.accentDeep)
                        .frame(minHeight: BrandSize.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, BrandSpace.tight)
            } buttons: {
                PrimaryButton(RefillCopy.delayedCheck, action: close)
            }

        // #18
        case .lastRefill:
            CenteredSheet(symbol: "doc.text", title: RefillCopy.lastRefillTitle, message: RefillCopy.lastRefillBody, onClose: nil) {
                PrimaryButton("I've asked") { model.renewalAsked() }
                AchooAction("Remind me later", style: .outline) { model.renewalRemindLater() }
            }
        }
    }
}

/// Blue Bottle's calm sheet: ✕, an icon in the middle, a title, one line,
/// then the buttons.
struct CenteredSheet<Buttons: View>: View {
    let symbol: String
    let title: String
    let message: String
    var onClose: (() -> Void)?
    @ViewBuilder var buttons: Buttons

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if let onClose { SheetCloseButton(action: onClose) }
            }
            .frame(height: BrandSize.touch)
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(BrandColor.accentDeep)
                .frame(width: 60, height: 60)
                .background(BrandColor.accentWash, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .achooTypography(BrandType.sheet)
                .padding(.top, BrandSpace.medium)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .achooTypography(BrandType.body)
                .foregroundStyle(DS.Colour.inkSecondary)
                .padding(.top, BrandSpace.tight)
            VStack(spacing: BrandSpace.small) { buttons }
                .padding(.top, BrandSpace.page)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(DS.Colour.ink)
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, BrandSpace.small)
        .padding(.bottom, BrandSpace.small)
    }
}

/// Dott's answer rows: a line icon, the answer, a chevron and a hairline.
struct ListRow: View {
    let title: String
    let symbol: String
    var identifier: String?
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: BrandSpace.small) {
                    Image(systemName: symbol)
                        .font(.system(size: 16))
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    Text(title).achooTypography(BrandType.body)
                    Spacer()
                    HL.chevronRight.view(size: 16)
                }
                .frame(minHeight: 56)
                Rectangle().fill(DS.Colour.line).frame(height: 1)
            }
            .foregroundStyle(DS.Colour.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .accessibilityIdentifier(identifier ?? "row.\(title)")
    }
}

/// #16. eBay's quantity sheet: a big number between − and +, the last
/// count as the hint, then Done. The first time, GetYourGuide's stepper row
/// for refills left sits under it.
struct GotRefillSheet: View {
    let lastCount: Int
    let asksRefillsLeft: Bool
    let onSave: (Int, Int?) -> Void
    let onClose: () -> Void
    @State private var count: Int
    @State private var refillsLeft = 2

    init(lastCount: Int, asksRefillsLeft: Bool, onSave: @escaping (Int, Int?) -> Void, onClose: @escaping () -> Void) {
        self.lastCount = lastCount
        self.asksRefillsLeft = asksRefillsLeft
        self.onSave = onSave
        self.onClose = onClose
        _count = State(initialValue: lastCount)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(RefillCopy.gotRefillTitle)
                    .achooTypography(BrandType.section)
                    .accessibilityAddTraits(.isHeader)
                HStack { Spacer(); SheetCloseButton(action: onClose) }
            }
            .frame(height: BrandSize.touch)
            .padding(.top, BrandSpace.tight)

            HStack(spacing: BrandSpace.page) {
                roundButton("minus", disabled: count <= 1) { count -= 1 }
                Text("\(count)")
                    .achooTypography(BrandType.hero)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(count)))
                    .frame(minWidth: 80)
                roundButton("plus", disabled: count >= 180) { count += 1 }
            }
            .animation(.cap, value: count)
            .padding(.top, BrandSpace.page)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Pills in the new bottle")
            .accessibilityValue("\(count)")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: count = min(180, count + 1)
                case .decrement: count = max(1, count - 1)
                @unknown default: break
                }
            }

            Text("Last time: \(lastCount) · \(RefillCopy.gotRefillDetail)")
                .achooTypography(BrandType.metadata)
                .foregroundStyle(DS.Colour.inkSecondary)
                .padding(.top, BrandSpace.small)

            if asksRefillsLeft {
                VStack(spacing: 0) {
                    Rectangle().fill(DS.Colour.line).frame(height: 1)
                    HStack(spacing: 0) {
                        Text(RefillCopy.refillsLeftQuestion).achooTypography(BrandType.fieldValue)
                        InfoTip(title: RefillCopy.refillsLeftTerm, text: RefillCopy.refillsLeftDefinition)
                        Spacer()
                        CountStepper(value: $refillsLeft, range: 0...11, label: "Refills left")
                    }
                    .frame(minHeight: DS.Space.rowHeight)
                    Rectangle().fill(DS.Colour.line).frame(height: 1)
                }
                .padding(.top, BrandSpace.page)
            }

            PrimaryButton("Done") { onSave(count, asksRefillsLeft ? refillsLeft : nil) }
                .accessibilityIdentifier("gotRefill.save")
                .padding(.top, BrandSpace.page)
        }
        .foregroundStyle(DS.Colour.ink)
        .padding(.horizontal, BrandSpace.page)
        .padding(.bottom, BrandSpace.small)
    }

    private func roundButton(_ symbol: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 48, height: 48)
                .overlay { Circle().strokeBorder(disabled ? BrandColor.cardBorder : DS.Colour.ink, lineWidth: 1.5) }
                .foregroundStyle(disabled ? BrandColor.cardBorder : DS.Colour.ink)
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .buttonRepeatBehavior(.enabled)
        .disabled(disabled)
        .accessibilityHidden(true)
    }
}

/// A small phone before "Call …" links.
struct PhoneLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: 14, weight: .semibold))
            configuration.title
        }
    }
}
