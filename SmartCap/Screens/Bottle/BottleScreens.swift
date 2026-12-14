import AchooDesignSystem
import SwiftUI

// The bottle's own screens, reached from Home's tiles: the control screen,
// finding it, the backup when it missed a dose, and the confirmation after one.
// Laid out like a car app's control screens: an orange back arrow and a small
// grey title, a large image panel, a two-line status, then the actions.

/// The orange back arrow and the small grey title of every pushed screen.
struct PushedTopBar: View {
    let title: String
    var onBack: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Text(title)
                .achooTypography(BrandType.medium)
                .foregroundStyle(DS.Colour.ink)
            HStack {
                BackCircle { (onBack ?? { dismiss() })() }
                    .accessibilityIdentifier("pushed.back")
                Spacer()
            }
        }
        .frame(height: BrandSize.touch)
        .padding(.horizontal, BrandSpace.tight)
    }
}

/// The bottle's picture for a state, in a grey square panel. The artwork is a
/// named image slot: `art.bottle.due`, `.taken`, `.missed`, `.open`.
struct BottlePanel: View {
    enum Look: String { case due, taken, missed, open, idle }
    let look: Look
    var height: CGFloat = 280

    var body: some View {
        ArtPanel(name: "art.bottle.\(look.rawValue)")
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder) }
            .overlay(alignment: .topTrailing) {
                if look == .taken {
                    HL.check.view(size: 22)
                        .foregroundStyle(BrandColor.ink)
                        .padding(BrandSpace.medium)
                        .transition(.opacity)
                }
            }
    }
}

/// A two-line status: the state in black, the detail in grey.
struct StatusPair: View {
    let title: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .achooTypography(BrandType.hero)
                .foregroundStyle(DS.Colour.ink)
                .contentTransition(.opacity)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail)
                    .achooTypography(BrandType.hero)
                    .foregroundStyle(DS.Colour.inkTertiary)
                    .contentTransition(.numericText(countsDown: true))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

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

// MARK: - Control

/// The bottle's control screen: what state it's in, three big round controls
/// (Find, Light, Sound), then rows for where it is and the device.
struct ControlScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var toast: String?
    @State private var destination: Destination?

    enum Destination: Hashable {
        case find, light, alarm, profile, tablets
    }

    var body: some View {
        let state = model.dose.state
        let settings = state.settings
        let connected = state.isCapConnected

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BottlePanel(look: look(state))

                StatusPair(title: statusTitle(state), detail: statusDetail(state))
                    .padding(.top, BrandSpace.page)

                HStack(spacing: BrandSpace.page) {
                    RoundControl(
                        title: "Find", icon: .volume, isOn: false, isEnabled: connected,
                        onTap: {
                            model.dose.ringCap()
                            TonePlayer.shared.play(settings.tone, volume: settings.volume)
                            toast = "Ringing and flashing your bottle"
                        }
                    )
                    RoundControl(
                        title: "Light", icon: .lightbulb, isOn: settings.lightPattern != .off, isEnabled: connected,
                        holdHint: "Hold for colour and pattern",
                        onTap: {
                            model.dose.updateSettings { $0.lightPattern = $0.lightPattern == .off ? .pulse : .off }
                        },
                        onHold: { destination = .light }
                    )
                    RoundControl(
                        title: "Sound", icon: settings.smartNudge ? .bell : .mute, isOn: settings.smartNudge,
                        isEnabled: connected, holdHint: "Hold for alarm settings",
                        onTap: {
                            model.dose.updateSettings { $0.smartNudge.toggle() }
                            toast = model.dose.state.settings.smartNudge ? "Smart nudge on" : "Smart nudge off"
                        },
                        onHold: { destination = .alarm }
                    )
                }
                .frame(maxWidth: .infinity)
                .padding(.top, BrandSpace.page)

                SettingsGroup {
                    SettingsRow(title: "Where is it", value: state.spotName) { destination = .find }
                        .accessibilityIdentifier("control.where")
                    Toggle(isOn: Binding(
                        get: { settings.isQuiet() },
                        set: { quiet in
                            model.dose.updateSettings {
                                $0.quietUntil = quiet
                                    ? Calendar.current.startOfDay(for: Date()).addingTimeInterval(24 * 3600)
                                    : nil
                            }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Quiet for today").achooTypography(BrandType.fieldValue)
                            Text("No light or sound until tomorrow").secondaryStyle()
                        }
                    }
                    .tint(BrandColor.accent)
                    .padding(.vertical, BrandSpace.small)
                    .frame(minHeight: DS.Space.rowHeight)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Battery").achooTypography(BrandType.fieldValue)
                            Text(connected ? "Connected · \(model.cap?.batteryPercent ?? 82)%" : "Not connected")
                                .secondaryStyle()
                        }
                        Spacer()
                    }
                    .frame(minHeight: DS.Space.rowHeight)
                    .accessibilityElement(children: .combine)
                    SettingsRow(title: "Tablets", value: "\(state.pillsLeft) left · recount or refill") {
                        destination = .tablets
                    }
                    SettingsRow(title: "Device", value: "Name, firmware, remove bottle") { destination = .profile }
                }
                .padding(.top, BrandSpace.page)
            }
            .padding(.horizontal, BrandSpace.fieldGap)
            .padding(.bottom, BrandSpace.page)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            PushedTopBar(title: "Your bottle").background(BrandColor.paper)
        }
        .background(BrandColor.paper)
        .foregroundStyle(DS.Colour.ink)
        .toast($toast, duration: 2)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .navigationDestination(item: $destination) { destination in
            switch destination {
            case .find: FindBottleScreen()
            case .light: SettingsScreen(startsAt: .light)
            case .alarm: SettingsScreen(startsAt: .alarm)
            case .profile: SettingsScreen(startsAt: .profile)
            case .tablets: MedicationDetailsScreen()
            }
        }
    }

    private func look(_ state: DoseState) -> BottlePanel.Look {
        switch state.phase {
        case .taken: .taken
        case .missed: .missed
        case .capOpen, .pillOut: .open
        case .aboutToTake, .ringing, .paused, .away: .due
        case .upcoming: .idle
        }
    }

    private func statusTitle(_ state: DoseState) -> String {
        guard state.isCapConnected else { return "Not connected" }
        switch state.phase {
        case .taken: return "Taken"
        case .missed: return "Missed"
        case .capOpen, .pillOut: return "Opened"
        case .aboutToTake, .ringing, .paused, .away: return "Due"
        case .upcoming: return "Not due yet"
        }
    }

    private func statusDetail(_ state: DoseState) -> String {
        let taken = state.takenAt.map { " · taken \(clock($0))" } ?? ""
        return "\(state.pillsLeft) left\(taken)"
    }
}

/// A big round control: tap does the quick thing, hold opens its settings.
/// Round because it stands for a physical button.
struct RoundControl: View {
    let title: String
    let icon: HL
    let isOn: Bool
    var isEnabled = true
    var holdHint: String?
    let onTap: () -> Void
    var onHold: (() -> Void)?

    @GestureState private var isPressed = false

    var body: some View {
        VStack(spacing: BrandSpace.tight) {
            icon.view(size: 28)
                .foregroundStyle(isOn ? BrandColor.onBrand : DS.Colour.ink)
                .frame(width: 76, height: 76)
                .background(isOn ? BrandColor.accent : BrandColor.card, in: Circle())
                .overlay { Circle().strokeBorder(isOn ? Color.clear : BrandColor.cardBorder) }
                .scaleEffect(isPressed ? 0.95 : 1)
                .animation(.easeOut(duration: 0.12), value: isPressed)
                .animation(DS.Motion.fadeQuick, value: isOn)
            Text(title).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
        }
        .opacity(isEnabled ? 1 : 0.4)
        .contentShape(Rectangle())
        .gesture(
            LongPressGesture(minimumDuration: 0.45)
                .updating($isPressed) { value, state, _ in state = value }
                .onEnded { _ in
                    guard isEnabled, let onHold else { return }
                    Haptics.play(.select)
                    onHold()
                }
                .exclusively(before: TapGesture().onEnded {
                    guard isEnabled else { return }
                    Haptics.play(.buttonPress)
                    onTap()
                })
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "")
        .accessibilityHint(holdHint ?? "")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if isEnabled { onTap() } }
        .accessibilityAction(named: holdHint ?? "Settings") { if isEnabled { onHold?() } }
        .accessibilityIdentifier("control.\(title.lowercased())")
    }
}
