import AchooDesignSystem
import SwiftUI

// The bottle's own screens, reached from Home's tiles: the control screen,
// finding it, the backup when it missed a dose, and the confirmation after one.
// Laid out like a car app's control screens: an orange back arrow and a small
// grey title, a large image panel, a two-line status, then the actions.

private func clock(_ date: Date) -> String {
    date.formatted(date: .omitted, time: .shortened)
}

// MARK: - Confirmation

/// After a dose, whether the bottle saw it or the person said so: "Taken",
/// the time and the count, then a choice to log how they feel or go home.
struct ConfirmationContent: View {
    @Environment(OnboardingModel.self) private var model
    let onDone: () -> Void

    var body: some View {
        let state = model.dose.state
        let entry = model.moodEntry(on: model.ladderNow())

        VStack(alignment: .leading, spacing: 0) {
            BottlePanel(look: .taken)
            StatusPair(
                title: "Taken",
                detail: "\(clock(state.takenAt ?? Date())) · \(state.pillsLeft) left"
            )
            .padding(.top, BrandSpace.page)
            .padding(.horizontal, BrandSpace.fieldGap)

            if let entry {
                HStack(spacing: BrandSpace.small) {
                    MoodFaceView(value: Double(entry.mood), size: 28)
                    Text("Saved to your timeline").secondaryStyle()
                }
                .padding(.top, BrandSpace.medium)
                .padding(.horizontal, BrandSpace.fieldGap)
                .transition(.opacity)
            }

            Spacer(minLength: BrandSpace.page)

            VStack(alignment: .leading, spacing: BrandSpace.micro) {
                if entry == nil {
                    PrimaryButton("Log how you feel") { model.openCheckIn(source: "confirmation") }
                        .accessibilityIdentifier("confirmation.checkin")
                    LinkButton("Back home", action: onDone)
                } else {
                    PrimaryButton("Back home", action: onDone)
                }
                LinkButton("That wasn't a dose") {
                    Haptics.play(.buttonPress)
                    model.dose.undoTaken()
                    onDone()
                }
                .accessibilityIdentifier("confirmation.undo")
            }
            .padding(.horizontal, BrandSpace.fieldGap)
            .padding(.bottom, BrandSpace.small)
        }
        .animation(DS.Motion.fadeIn, value: entry?.mood)
    }
}

struct ConfirmationScreen: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            PushedTopBar(title: "Today's dose")
            ConfirmationContent { dismiss() }
        }
        .background(BrandColor.paper)
        .foregroundStyle(DS.Colour.ink)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }
}

// MARK: - Not taken yet

/// The backup for when the bottle didn't see the dose: say so plainly, and let
/// the person record it with one tap. Never red, never "you forgot".
/// Retired for now (December 14, 2026): nothing opens it. Too many choices;
/// to come back as one button and one line of advice.
struct NotTakenScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsConfirmation = false
    @State private var showsMissedInfo = false
    @State private var toast: String?

    var body: some View {
        let state = model.dose.state

        VStack(spacing: 0) {
            PushedTopBar(title: "Today's dose")
            if showsConfirmation {
                ConfirmationContent { dismiss() }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.98)))
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        BottlePanel(look: .open)
                        StatusPair(
                            title: state.phase == .missed ? "Missed today" : "Not taken yet",
                            detail: "Your window is \(state.window.rangeText)"
                        )
                        .padding(.top, BrandSpace.page)
                        .padding(.horizontal, BrandSpace.fieldGap)

                        Text("If you've already taken it, your bottle may have missed it. Tell us and we'll record it.")
                            .secondaryStyle()
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, BrandSpace.small)
                            .padding(.horizontal, BrandSpace.fieldGap)

                        if showsMissedInfo {
                            Text(ClinicalCopy.missedCardBody)
                                .achooTypography(BrandType.body)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(BrandSpace.medium)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                                .padding(.top, BrandSpace.medium)
                                .padding(.horizontal, BrandSpace.fieldGap)
                                .transition(.opacity)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(alignment: .leading, spacing: BrandSpace.micro) {
                        PrimaryButton("I took it") {
                            Haptics.play(.success)
                            model.dose.markTaken(at: model.ladderNow())
                            withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) {
                                showsConfirmation = true
                            }
                        }
                        .accessibilityIdentifier("notTaken.tookIt")
                        HStack(spacing: BrandSpace.page) {
                            LinkButton("Ring bottle") {
                                model.dose.ringCap()
                                toast = "Ringing your bottle"
                            }
                            .fixedSize()
                            .disabled(!state.isCapConnected)
                            LinkButton("Not yet") { dismiss() }
                                .fixedSize()
                        }
                        LinkButton(showsMissedInfo ? "Hide missed-dose advice" : "If you miss a dose") {
                            withAnimation(DS.Motion.fadeIn) { showsMissedInfo.toggle() }
                        }
                    }
                    .padding(.horizontal, BrandSpace.fieldGap)
                    .padding(.vertical, BrandSpace.small)
                    .background(BrandColor.paper)
                }
                .transition(.opacity)
            }
        }
        .background(BrandColor.paper)
        .foregroundStyle(DS.Colour.ink)
        .toast($toast, duration: 2)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }
}
