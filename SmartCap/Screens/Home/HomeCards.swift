import AchooDesignSystem
import SwiftUI

/// The one card between the week strip and the dose (Part 9, section 12).
struct HomeCardView: View {
    @Environment(OnboardingModel.self) private var model
    let card: OnboardingModel.HomeCard
    let onToast: (String) -> Void

    var body: some View {
        switch card {
        case .putBottle(let surface):
            simple(
                title: "Put your bottle on the \(surface)",
                body: "So it's ready for your next dose.",
                primary: ("It's there", { model.bottleIsThere(true) })
            )
        case .finishCapSetup:
            simple(
                title: "Finish cap setup",
                body: "Check that your cap is on tight, so it can count your pills.",
                primary: ("Finish", { model.openCapSetupFromHome(pairing: false) })
            )
        case .exactSpot:
            simple(
                title: "Find a better spot for your bottle",
                body: "Scan your space once and we'll show you where it's easiest to remember.",
                primary: ("Scan my space", { model.chooseScan() })
            )
        case .pairCap:
            simple(
                title: "Pair your cap",
                body: "Your cap logs each dose for you.",
                primary: ("Pair", { model.openCapSetupFromHome(pairing: true) })
            )
        case .learning(let suggestion):
            LearningCard(suggestion: suggestion, onToast: onToast)
        case .bottleMoved(let surface):
            simple(
                title: "Did your bottle move?",
                body: "Your cap noticed it was picked up for a while.",
                primary: ("Update the spot", { model.openEditorFromHome() }),
                secondary: ("It's still on the \(surface)", { model.dismissSpotCheck() })
            )
        case .routineChanged:
            simple(
                title: "Your routine changed",
                body: "Check your bottle's spot?",
                primary: ("Check the spot", { model.openEditorFromHome() }),
                secondary: ("Keep it", { model.dismissSpotCheck() })
            )
        case .removedAnchor(let activity, let surface):
            simple(
                title: "You removed \(activity)",
                body: "Your bottle is still on the \(surface). Keep it there?",
                primary: ("Keep", { model.dismissSpotCheck() }),
                secondary: ("See a new spot", { model.openEditorFromHome() })
            )
        case .refill(let daysLeft):
            simple(
                title: daysLeft <= 3 ? "\(max(daysLeft, 0)) days of pills left" : "About a week of pills left",
                body: daysLeft <= 3 ? "Ask your pharmacy for a refill today." : "Time to ask for a refill.",
                primary: ("Remind me tomorrow", { model.snoozeRefill() })
            )
        case .trustedContact:
            simple(
                title: "Someone for hard days?",
                body: "Pick a person you could reach out to. We'll never contact them for you.",
                primary: ("Choose someone", { model.push(.trustedContact) }),
                secondary: ("Not now", { model.dismissTrustedContactCard() })
            )
        }
    }

    private func simple(
        title: String, body: String,
        primary: (String, () -> Void), secondary: (String, () -> Void)? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.tight) {
            Text(title)
                .achooTypography(BrandType.fieldValue)
                .foregroundStyle(DS.Colour.ink)
                .accessibilityAddTraits(.isHeader)
            Text(body).secondaryStyle().fixedSize(horizontal: false, vertical: true)
            HStack(spacing: BrandSpace.tight) {
                Button(primary.0, action: primary.1).buttonStyle(CapsuleChoiceStyle(isFilled: true))
                if let secondary {
                    Button(secondary.0, action: secondary.1).buttonStyle(CapsuleChoiceStyle(isFilled: false))
                }
            }
            .padding(.top, BrandSpace.micro)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Space.cardPadding)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous).strokeBorder(BrandColor.cardBorder)
        }
    }
}

/// "You usually take it around 8:35": the offer to move the reminder, with
/// the week's taken times as the reason (Part 5.7).
struct LearningCard: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let suggestion: LearnedSuggestion
    let onToast: (String) -> Void

    @State private var shownDots = 0
    @State private var isMoved = false

    var body: some View {
        let anchor = model.timeAnchorEntry.map { AnchorCopy.short(for: $0.name) } ?? "your routine"
        let relation = model.timeAnchor?.relation == .after ? "before" : "after"

        VStack(alignment: .leading, spacing: BrandSpace.small) {
            HStack(alignment: .top, spacing: BrandSpace.small) {
                Image(systemName: "clock")
                    .font(.system(size: 20, weight: .light))
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("You usually take it around \(suggestion.usuallyTakenAt.text)")
                        .achooTypography(BrandType.fieldValue)
                        .accessibilityAddTraits(.isHeader)
                    Text("Your reminder is set for \(relation) \(anchor) at \(suggestion.currentUsualTime.text). Move it to match?")
                        .secondaryStyle()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: BrandSpace.tight) {
                Button("Move it") { move() }.buttonStyle(CapsuleChoiceStyle(isFilled: true))
                Button("Keep \(suggestion.currentUsualTime.text)") { model.keepReminder() }
                    .buttonStyle(CapsuleChoiceStyle(isFilled: false))
            }

            dotPlot
        }
        .foregroundStyle(DS.Colour.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Space.cardPadding)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous).strokeBorder(BrandColor.cardBorder)
        }
        .task {
            model.log.record("learning_shown", ["median": suggestion.usuallyTakenAt.text])
            // The dots drop in one by one, left to right.
            for count in 1...max(suggestion.samples.count, 1) {
                if !reduceMotion {
                    do { try await Task.sleep(for: .milliseconds(40)) } catch { return }
                }
                withAnimation(DS.Motion.springSnappy) { shownDots = count }
            }
        }
    }

    /// Seven dots on a two-hour line, with a tick at the expected time.
    private var dotPlot: some View {
        let centre = suggestion.currentExpected.minutes + 30
        let start = centre - 60
        let tick = isMoved ? suggestion.suggestedExpected.minutes : suggestion.currentExpected.minutes
        func position(_ minutes: Int) -> CGFloat {
            var delta = minutes - start
            if delta < -720 { delta += 1440 }
            if delta > 720 { delta -= 1440 }
            return min(max(CGFloat(delta) / 120, 0), 1)
        }

        return VStack(spacing: 4) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle().fill(DS.Colour.line).frame(height: 1)
                    Rectangle()
                        .fill(DS.Colour.ink)
                        .frame(width: 1.5, height: 16)
                        .offset(x: position(tick) * proxy.size.width)
                    ForEach(Array(suggestion.samples.enumerated()), id: \.offset) { index, sample in
                        Circle()
                            .fill(DS.Colour.ink)
                            .frame(width: 7, height: 7)
                            .scaleEffect(index < shownDots ? 1 : 0.6)
                            .opacity(index < shownDots ? 1 : 0)
                            .offset(x: position(sample) * proxy.size.width - 3.5)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 18)
            HStack {
                Text(ClockTime(minutes: start).text).captionStyle()
                Spacer()
                Text(ClockTime(minutes: start + 120).text).captionStyle()
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Your last \(suggestion.samples.count) doses, around \(suggestion.usuallyTakenAt.text)")
    }

    private func move() {
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.easeInOut(0.4)) { isMoved = true }
        let text = "Reminder moved to around \(suggestion.suggestedExpected.text)"
        Task { @MainActor in
            do { try await Task.sleep(for: .seconds(DS.Motion.seconds(0.6))) } catch { return }
            model.moveReminder(to: suggestion)
            onToast(text)
        }
    }
}
