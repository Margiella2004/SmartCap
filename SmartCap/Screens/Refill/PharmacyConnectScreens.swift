import AchooDesignSystem
import SwiftUI

/// Connecting a pharmacy that works with SmartCap (Walgreens), straight after
/// "This is my pharmacy". Two steps:
///
/// 1. Connect: Discord's authorize header (✕, "Authorize", two round logos
///    with dots between, the name, one line) over Linktree's body (a card of
///    ✓ uses, a "you can turn this off" line, a grey 🔒 note, a black
///    "Connect ↗" button).
/// 2. Connected: Commons' "Account linked!" band, Lifesum's "What you get"
///    ✓ rows, Commons' "Next up" card, and Done.
///
/// Only what the Walgreens link can really do is promised: it opens
/// Walgreens' own refill page with the Rx number filled in and says whether
/// an order was placed. It can't report a ready time or turn on auto refill,
/// so pickup times stay estimates and Walgreens sends its own texts. The
/// prototype fakes Walgreens' page.
struct PharmacyConnectFlow: View {
    @Environment(OnboardingModel.self) private var model
    let pharmacy: Pharmacy
    /// Opens on "is connected" (the app map).
    var startsDone = false
    /// Connected or not, on with setup.
    let onFinish: () -> Void

    @State private var step = Step.ask

    enum Step { case ask, opening, connected }

    var body: some View {
        Group {
            switch step {
            case .ask, .opening: connect
            case .connected: connected
            }
        }
        .animation(DS.Motion.fadeIn, value: step)
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .onAppear { if startsDone { step = .connected } }
    }

    // MARK: 1. Connect

    private var connect: some View {
        VStack(spacing: 0) {
            ZStack {
                Text("Authorize")
                    .achooTypography(BrandType.fieldValue)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    SheetCloseButton { skip() }
                    Spacer()
                }
            }
            .frame(height: BrandSize.touch)
            .padding(.horizontal, BrandSpace.small)

            ScrollView {
                VStack(spacing: 0) {
                    HStack(spacing: BrandSpace.small) {
                        LogoSlot(name: "art.logo.smartcap")
                        HStack(spacing: 5) {
                            ForEach(0..<3, id: \.self) { _ in
                                Circle().fill(DS.Colour.inkTertiary).frame(width: 5, height: 5)
                            }
                        }
                        .accessibilityHidden(true)
                        LogoSlot(name: "art.logo.\(pharmacy.name.lowercased())")
                    }
                    .padding(.top, BrandSpace.medium)

                    Text(pharmacy.name)
                        .achooTypography(BrandType.sheet)
                        .padding(.top, BrandSpace.medium)
                    Text("Connect your account to SmartCap")
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(DS.Colour.inkSecondary)
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: BrandSpace.small) {
                        Text("SmartCap will use \(pharmacy.name) to:")
                            .achooTypography(BrandType.body)
                            .fixedSize(horizontal: false, vertical: true)
                        VStack(alignment: .leading, spacing: BrandSpace.tight) {
                            tick("doc.text.fill", .sky, "Open your refill with your Rx number filled in")
                            tick("bag.fill", .coral, "Know when you've placed an order")
                            tick("clock.fill", .teal, "Show your store's hours and phone number")
                        }
                        Text("You can disconnect any time in Settings.")
                            .achooTypography(BrandType.footnote)
                            .foregroundStyle(DS.Colour.inkSecondary)
                    }
                    .padding(BrandSpace.medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                    .padding(.top, BrandSpace.page)

                    HStack(alignment: .top, spacing: BrandSpace.small) {
                        Image(systemName: "lock")
                            .font(.system(size: 14))
                            .accessibilityHidden(true)
                        Text("\(pharmacy.name) never sees your doses or check-ins.")
                            .achooTypography(BrandType.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .padding(BrandSpace.medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BrandColor.quiet, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                    .padding(.top, BrandSpace.tight)

                    connectButton
                        .padding(.top, BrandSpace.page)
                }
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, BrandSpace.page)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// Linktree's black "Connect ↗": it leaves for the pharmacy's own page.
    private var connectButton: some View {
        Button(action: open) {
            HStack(spacing: BrandSpace.tight) {
                if step == .opening {
                    ThinSpinner(size: 18, lineWidth: 2, colour: .white)
                    Text("Opening \(pharmacy.name)…")
                } else {
                    Text("Connect")
                    Image(systemName: "arrow.up.right.square").font(.system(size: 16))
                }
            }
            .achooTypography(BrandType.action)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight)
            .background(BrandColor.ink, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(step == .opening)
        .accessibilityIdentifier("pharmacyConnect.connect")
    }

    // MARK: 2. Connected

    /// Commons' "Account linked!" on top (a coloured band, a big white tick
    /// in a circle, a short heading), Lifesum's "What it does" ticks under it,
    /// then Commons' "Next up" card and Done.
    private var connected: some View {
        VStack(spacing: 0) {
            VStack(spacing: BrandSpace.small) {
                HStack {
                    SheetCloseButton { finish() }
                    Spacer()
                }
                .frame(height: BrandSize.touch)

                Image(systemName: "checkmark")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(BrandColor.accent)
                    .frame(width: 104, height: 104)
                    .background(.white, in: Circle())
                    .accessibilityHidden(true)

                Text("\(pharmacy.name) is connected")
                    .achooTypography(BrandType.sheet)
                    .foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, BrandSpace.small)
                Text("You can order refills from SmartCap now.")
                    .achooTypography(BrandType.body)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, BrandSpace.small)
            .padding(.bottom, BrandSpace.page)
            .frame(maxWidth: .infinity)
            .background(BrandColor.accent.ignoresSafeArea(edges: .top))

            ScrollView {
                VStack(spacing: 0) {
                    Text("What you get")
                        .achooTypography(BrandType.fieldValue)
                        .padding(.top, BrandSpace.page)

                    VStack(alignment: .leading, spacing: BrandSpace.medium) {
                        greenTick("hand.tap.fill", .indigo, "Refill in one tap, with your Rx number filled in")
                        greenTick("calendar", .coral, "A pickup estimate after every order")
                        greenTick("message.fill", .teal, "\(pharmacy.name) texts you when it's ready")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, BrandSpace.medium)

                    VStack(spacing: BrandSpace.small) {
                        Text("Next up")
                            .achooTypography(BrandType.footnote)
                            .foregroundStyle(DS.Colour.inkSecondary)
                            .padding(.horizontal, BrandSpace.small)
                            .frame(height: 26)
                            .background(BrandColor.quiet, in: Capsule())
                        Text("We'll remind you to order when you're down to \(RefillCopy.orderNowDays) days of pills.")
                            .achooTypography(BrandType.body)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(BrandSpace.medium)
                    .frame(maxWidth: .infinity)
                    .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder) }
                    .padding(.top, BrandSpace.page)
                }
                .padding(.horizontal, Metrics.margin)
            }
            .scrollBounceBehavior(.basedOnSize)

            PrimaryButton("Done") { finish() }
                .accessibilityIdentifier("pharmacyConnect.done")
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, BrandSpace.tight)
        }
    }

    // MARK: Parts

    private func tick(_ symbol: String, _ tint: IconTint, _ text: String) -> some View {
        HStack(spacing: BrandSpace.small) {
            IconBadge(symbol: symbol, tint: tint, size: 30)
            Text(text)
                .achooTypography(BrandType.metadata)
                .foregroundStyle(DS.Colour.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func greenTick(_ symbol: String, _ tint: IconTint, _ text: String) -> some View {
        HStack(spacing: BrandSpace.small) {
            IconBadge(symbol: symbol, tint: tint)
            Text(text)
                .achooTypography(BrandType.body)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Actions

    /// The real build opens the pharmacy's sign-in page; the prototype waits a moment instead.
    private func open() {
        Haptics.play(.buttonPress)
        step = .opening
        Task {
            try? await Task.sleep(for: .seconds(DS.Motion.seconds(1.2)))
            model.connectPharmacy()
            Haptics.play(.success)
            step = .connected
        }
    }

    private func skip() {
        model.log.record("pharmacy_connect", ["result": "skipped"])
        onFinish()
    }

    private func finish() {
        onFinish()
    }
}

/// A logo the user supplies: an image set by name, or a dashed placeholder.
private struct LogoSlot: View {
    let name: String
    var isRound = true

    var body: some View {
        let size: CGFloat = isRound ? 72 : 64
        Group {
            if UIImage(named: name) != nil {
                Image(name).resizable().scaledToFill()
            } else {
                Color.clear.overlay {
                    shape.stroke(DS.Colour.inkTertiary.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .padding(1)
                }
            }
        }
        .frame(width: size, height: size)
        .background(BrandColor.quiet, in: shape)
        .clipShape(shape)
        .accessibilityHidden(true)
    }

    private var shape: AnyShape {
        isRound ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
