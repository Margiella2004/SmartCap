import AchooDesignSystem
import SwiftUI

/// S1–S3 and F1–F4: screwing the cap on, and the cap checking its fit and
/// counting the pills by weight. Faked; the debug menu picks the result.
struct ScrewOnScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var showsFits = false

    var body: some View {
        let step = model.capSetup.fit

        CapFrame(isDark: false, onSkip: model.canSkipFit(step) ? { model.skipFitCheck() } : nil) {
            Group {
                switch step {
                case .screw: screw
                case .checking, .on: check(isDone: step == .on)
                case .notTight:
                    problem(
                        step, art: ArtName.capNotTight, title: "Your cap isn't on tight",
                        line: "Turn it clockwise until it clicks, then try again.",
                        primary: "Try again", next: .checking, secondary: "Get help"
                    )
                case .noFit:
                    problem(
                        step, art: ArtName.capNoFit, title: "This bottle doesn't fit",
                        line: "Use the adapter ring from the box, or move your pills into the SmartCap bottle.",
                        primary: "I've added the ring", next: .screw, secondary: "Use a different bottle"
                    )
                case .empty:
                    problem(
                        step, art: ArtName.capEmpty, title: "Your bottle looks empty",
                        line: "Add your pills, then put the cap back on.",
                        primary: "Try again", next: .screw, secondary: nil
                    )
                case .lostConnection:
                    problem(
                        step, art: ArtName.capLostConnection, title: "Lost connection to your cap",
                        line: "Keep your phone close and try again.",
                        primary: "Reconnect", next: nil, secondary: nil
                    )
                }
            }
            .transition(.opacity)
        }
        .animation(DS.Motion.fadeIn, value: step)
        .task(id: step) {
            guard step == .checking else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            if model.capSetup.fit == .checking { model.fitCheckFinished() }
        }
        .onAppear {
            if let state = model.pendingState, let match = FitStep.allCases.first(where: { state.hasPrefix($0.code) }) {
                model.pendingState = nil
                model.setFitStep(match)
            }
        }
    }

    private var screw: some View {
        CapLightStep(
            art: ArtName.capScrew,
            title: "Screw your cap onto your pill bottle",
            line: "Take off the pharmacy cap first. Turn until it clicks."
        ) { EmptyView() } extra: {
            VStack(alignment: .leading, spacing: BrandSpace.tight) {
                Button {
                    Haptics.play(.select)
                    showsFits.toggle()
                } label: {
                    HStack {
                        Text("Which bottles fit?").achooTypography(BrandType.fieldValue)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .rotationEffect(.degrees(showsFits ? 180 : 0))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(DS.Colour.ink)
                    .frame(minHeight: BrandSize.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if showsFits {
                    Text("Standard pharmacy bottles, sizes 20–60 dram. Larger bottles need the adapter ring in the box.")
                        .secondaryStyle()
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, BrandSpace.medium)
            .padding(.vertical, BrandSpace.tight)
            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder) }
            .padding(.top, BrandSpace.small)
            .animation(DS.Motion.springStandard, value: showsFits)
        } actions: {
            PrimaryButton("It's on") { model.setFitStep(.checking) }
        }
    }

    private func check(isDone: Bool) -> some View {
        let entered = model.setup.bottleCount
        let counted = model.capSetup.capCount ?? entered
        let mismatch = isDone && model.hasCountMismatch
        let word = (model.setup.medication.form ?? .tablet) == .capsule ? "capsules" : "pills"

        return CapLightStep(
            art: ArtName.capScrew,
            title: isDone ? "Your cap is on" : "Checking the fit…",
            line: !isDone ? "Keep the bottle still on a flat surface."
                : mismatch ? "You entered \(entered). Your cap counts \(counted)."
                : "We count \(counted) \(word) in the bottle.",
            isFaded: true
        ) {
            CheckCircle(symbol: "cross.vial", isDone: isDone)
        } extra: {
            if !isDone {
                ThinSpinner(size: 28, lineWidth: 2, colour: DS.Colour.ink).padding(.top, BrandSpace.small)
            } else if mismatch {
                VStack(spacing: BrandSpace.small) {
                    HStack(spacing: BrandSpace.small) {
                        Button("Use \(counted)") { model.useCapCount() }
                            .buttonStyle(CapsuleChoiceStyle(isFilled: true))
                        Button("Keep \(entered)") { model.keepEnteredCount() }
                            .buttonStyle(CapsuleChoiceStyle(isFilled: false))
                    }
                    Text("Your cap counts by weight, so it may be off by one.").captionStyle()
                }
                .padding(.top, BrandSpace.small)
            }
        } actions: {
            if isDone {
                PrimaryButton("Continue") {
                    if model.isOnboardingComplete {
                        model.finishCapSetupFromHome()
                        return
                    }
                    model.capSetup.tutorial = 0
                    model.capSetup.tutorialOpened = false
                    model.capSetup.tutorialClosed = false
                    model.capSetup.tutorial = 1
                    model.push(.capTutorial)
                }
                .disabled(mismatch)
            }
        }
    }

    private func problem(
        _ step: FitStep, art: String, title: String, line: String,
        primary: String, next: FitStep?, secondary: String?
    ) -> some View {
        CapLightStep(art: art, title: title, line: line) { EmptyView() } extra: { EmptyView() } actions: {
            PrimaryButton(primary) {
                if let next { model.setFitStep(next) } else { model.reconnectCap() }
            }
            if let secondary {
                QuietLink(title: secondary) { model.setFitStep(.screw) }
            }
        }
    }
}

/// A capsule button: filled for the suggested choice, outlined for the other.
struct CapsuleChoiceStyle: ButtonStyle {
    let isFilled: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: BrandRadius.option - 4, style: .continuous)
        configuration.label
            .achooTypography(BrandType.action)
            .foregroundStyle(isFilled ? BrandColor.onBrand : DS.Colour.ink)
            .padding(.horizontal, BrandSpace.medium)
            .frame(minHeight: BrandSize.touch)
            .background(isFilled ? BrandColor.accent : BrandColor.card, in: shape)
            .overlay { shape.strokeBorder(isFilled ? Color.clear : BrandColor.cardBorder, lineWidth: 1) }
            .contentShape(shape)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
