import AchooDesignSystem
import SwiftUI

// The phone in the Afterlight presentation. The game says which scene it's on
// and this covers the app with the matching screen: a sleeping phone, the lock
// screen with the reminder card. Tapping the card once the pill is taken opens
// the mood log, which ends on the logged screen (SupportScreen.swift).
// Only there when the app is launched with `-gameLink`. Every word on it
// comes from the game's control panel.
//
// The card follows the approved black supply card (SupplyPeek.swift).

/// The three steps of a dose, as the lock screen card tracks them.
enum DoseStep: Int, CaseIterable {
    case reminder = 1, capOpen, taken

    var icon: HL {
        switch self {
        case .reminder: .bell
        case .capOpen: .bottle
        case .taken: .check
        }
    }
}

struct PresentationPhone: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var game: GameLink { .shared }
    /// The newest screen that covered the app. It stays up while the next part
    /// of the app opens underneath it.
    @State private var lastCover: GameLink.Scene?
    /// The part of the app that has finished opening.
    @State private var opened: GameLink.Scene.Kind?
    /// The app as it was before the missed doses were made up.
    @State private var before: (dose: DoseState, setup: SetupState)?
    /// The game's date the made-up history runs up to.
    @State private var filledFor: String?

    private var covering: GameLink.Scene? {
        guard let scene = game.scene else { return nil }
        if scene.kind.coversApp { return scene }
        guard [.find, .supply, .offer].contains(scene.kind), opened != scene.kind else { return nil }
        if scene.kind == .find, let lastCover, lastCover.kind == .reminder { return lastCover }
        return GameLink.Scene(kind: .asleep)
    }

    var body: some View {
        ZStack {
            if let scene = covering {
                // One layer, so it lifts off the app in one piece. Without the
                // order spelled out, a screen on its way out drops behind.
                ZStack {
                    Color.black.ignoresSafeArea().zIndex(0)
                    if scene.kind.isLockScreen {
                        PresentationLockScreen(scene: scene) { game.send("open") }
                            .transition(.opacity)
                            .zIndex(1)
                    }
                    if scene.kind.isChat {
                        let name = model.setup.trustedContact?.firstName ?? scene.name
                        PresentationMessages(scene: scene, name: name, invite: ContactCopy.inviteText(name)) {
                            game.send("texted")
                        }
                        .transition(.opacity)
                        .zIndex(3)
                    }
                }
                .compositingGroup()
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: covering?.kind)
        .statusBarHidden(covering.map { !$0.kind.isChat } ?? false)
        .persistentSystemOverlays(game.scene?.kind == .asleep ? .hidden : .automatic)
        .onChange(of: game.scene, initial: true) { old, new in
            if let new, !new.date.isEmpty, new.date != filledFor {
                filledFor = new.date
                model.openGameDay(new)
            }
            guard old?.kind != new?.kind || old == new else { return }
            let kind = new?.kind
            if let new, new.kind.coversApp { lastCover = new }
            // Nothing the app opened by itself stays up over the lock screen.
            if new?.kind.coversApp == true { closeContactScreens() }
            opened = nil
            if let new { model.followDose(new) }
            if kind == .find {
                model.freshHome { model in
                    model.appMapTarget = .findBottle
                    Task {
                        // The push has finished by the time the lock screen lifts.
                        try? await Task.sleep(for: .milliseconds(600))
                        opened = .find
                    }
                }
            } else if kind == .supply, let new {
                // Home is made ready behind the dark screen.
                model.hideSupplyPeek()
                model.freshHome { model in
                    model.openLowSupply(new)
                    Task {
                        try? await Task.sleep(for: .milliseconds(400))
                        opened = .supply
                    }
                }
            } else {
                // Jumped straight here: the bottle still has to be nearly empty.
                if let new, new.kind.isRefill, old?.kind.isRefill != true { model.openLowSupply(new) }
                if kind == .offer { openOffer() }
                if kind == .invited { model.finishInvite(name: new?.name ?? "") }
                if kind?.isChat == true { closeContactScreens() }
                if let old, old.kind.isContact || old.kind.isChat, kind?.isContact != true, kind?.isChat != true {
                    closeContact()
                }
                if kind == .shake { model.showSupplyPeek() }
                if kind == .ordered { model.finishOrder() }
                if old?.kind.isRefill == true, kind?.isRefill != true { closeRefill() }
                if old?.kind == .find, kind?.coversApp == true { closeFinder() }
            }
            if kind == .mood {
                // The same morning every time: today starts without a mood.
                model.forgetTodaysMood()
                // Done lands on the Journal, waiting behind the check-in.
                model.appMapTarget = .journal
                model.openCheckIn(for: model.ladderNow(), source: "presentation")
            } else if kind != nil, model.checkInRequest?.source == "presentation" {
                model.checkInRequest = nil
            }
        }
        .onChange(of: model.refillPlan.order == nil) { _, none in
            if !none, game.scene?.kind == .shake { game.send("ordered") }
        }
        .onChange(of: model.setup.trustedContact?.invite) { _, invite in
            guard game.scene?.kind.isContact == true else { return }
            if invite == .waiting { game.send("invited") }
            if invite == .accepted { game.send("accepted") }
        }
        .onChange(of: model.checkInRequest == nil) { _, closed in
            if closed, game.scene?.kind == .mood { game.send("done") }
        }
    }

    /// Puts the order away once the lock screen has covered it.
    private func closeRefill() {
        model.hideSupplyPeek()
        model.refillSheet = nil
        Task {
            try? await Task.sleep(for: .seconds(1))
            guard game.scene?.kind.isRefill != true else { return }
            model.ladderEpoch = nil
            model.freshHome { $0.resetRefill() }
            if let scene = game.scene { model.openGameDay(scene) }
        }
    }

    /// Home after a second missed dose in a row, then the app's own offer.
    private func openOffer() {
        guard let scene = game.scene else { return }
        if before == nil { before = (model.dose.state, model.setup) }
        model.missTwoDoses(scene)
        model.freshHome { model in
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                opened = .offer
                try? await Task.sleep(for: .milliseconds(900))
                guard game.scene?.kind == .offer else { return }
                model.setup.missedSheetAnsweredFor = nil
                model.checkContactSheet()
            }
        }
    }

    private func closeContactScreens() {
        model.contactSheet = nil
        model.isContactSetupPresented = false
    }

    /// Puts everything back once the dark screen has covered it.
    private func closeContact() {
        closeContactScreens()
        Task {
            try? await Task.sleep(for: .seconds(1))
            let kind = game.scene?.kind ?? .off
            guard !kind.isContact, !kind.isChat, let before else { return }
            model.ladderEpoch = nil
            model.dose.restore(before.dose)
            model.setup = before.setup
            model.saveProgress()
            self.before = nil
            if let scene = game.scene { model.openGameDay(scene) }
            if kind.coversApp || kind == .off { model.freshHome { _ in } }
        }
    }

    /// Back to a plain Home once the lock screen has covered the finder.
    private func closeFinder() {
        Task {
            try? await Task.sleep(for: .seconds(1))
            guard game.scene?.kind.coversApp == true else { return }
            model.freshHome { _ in }
        }
    }
}

extension OnboardingModel {
    /// Logs the game's pill in the app too, at the game's time, so the mood
    /// log and the Journal agree with what just happened.
    func followDose(_ scene: GameLink.Scene) {
        let now = ladderNow()
        let at = Calendar.current.date(
            bySettingHour: scene.minute / 60, minute: scene.minute % 60, second: 0, of: now
        ) ?? now
        switch scene.kind {
        case .reminder:
            dose.resetToday(at: at)
            dose.setPillsLeft(scene.pills)
        case .capOpen: dose.setPhase(.capOpen, at: at)
        case .taken, .mood:
            dose.markTaken(at: at)
            // On time by the game's clock, whatever the Mac's says.
            dose.annotate(day: at, status: .onTime, source: .cap, schedule: nil)
        case .off, .asleep, .find, .supply, .shake, .ordered, .missed, .offer, .invited, .texts, .outside: break
        }
    }

    /// Home on the game's day: a few pills left, nothing ordered, and this
    /// morning's dose not taken.
    func openLowSupply(_ scene: GameLink.Scene) {
        if let day = scene.day(after: Date()) { ladderEpoch = (Date(), day) }
        debugSupply(.orderToday)
        // In this order: taking back today's dose puts its pill back.
        dose.resetToday(at: ladderNow())
        dose.setPillsLeft(scene.pills)
    }

    /// The game's day with yesterday's dose and this morning's both missed, and
    /// nobody to check in yet. Counts as answered until Home is in view, so the
    /// offer doesn't come up in the dark.
    func missTwoDoses(_ scene: GameLink.Scene) {
        if let day = scene.day(after: Date()) { ladderEpoch = (Date(), day) }
        ensureSampleSetup()
        contactSheet = nil
        refillSheet = nil
        isContactSetupPresented = false
        setup.trustedContact = nil
        setup.contactOfferNeverAgain = nil
        setup.contactDeadline = nil
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: ladderNow())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let dayBefore = calendar.date(byAdding: .day, value: -2, to: today) ?? today
        var records = dose.state.history.filter { $0.date < dayBefore }
        for (day, missed) in [(dayBefore, false), (yesterday, true)] {
            var record = DoseState.DayRecord(date: day)
            record.missed = missed
            record.mood = moodEntry(on: day)?.mood
            record.status = missed ? .missed : .onTime
            if !missed { record.takenAt = calendar.date(bySettingHour: 8, minute: 58, second: 0, of: day) }
            records.append(record)
        }
        dose.resetToday(at: ladderNow())
        dose.replaceHistory(records)
        dose.setPhase(.missed, at: ladderNow())
        dose.setPillsLeft(scene.pills)
        setup.missedSheetAnsweredFor = yesterday
        setup.missedSheetAnsweredCount = 2
    }

    /// The game moved on before anyone sent the invite: send it now.
    func finishInvite(name: String) {
        guard setup.trustedContact == nil else { return }
        contactSheet = nil
        isContactSetupPresented = false
        saveInvitedContact(name: name, phone: "555 0100")
        contactAccepted()
    }

    /// The game moved on before anyone confirmed the refill: confirm it now.
    func finishOrder() {
        hideSupplyPeek()
        guard refillPlan.order == nil else { return }
        if path.last != .home { path = [.home] }
        confirmRefillOrder(textsOn: true)
    }

    /// Leaves no order behind for the next time the day is played.
    func resetRefill() {
        refillPlan.order = nil
        saveProgress()
    }

    func forgetTodaysMood() {
        let today = ladderNow()
        moodEntries.removeAll { Calendar.current.isDate($0.date, inSameDayAs: today) }
    }
}

extension GameLink.Scene {
    /// The game's date ("Mon Jan 11") at its time: the one nearest `now` that
    /// falls on that weekday, or the next one if the weekday never fits.
    func day(after now: Date) -> Date? {
        let reader = DateFormatter()
        reader.locale = Locale(identifier: "en_US_POSIX")
        reader.dateFormat = "MMM d"
        let words = date.split(separator: " ")
        guard let read = reader.date(from: words.suffix(2).joined(separator: " ")) else { return nil }
        let calendar = Calendar.current
        var parts = calendar.dateComponents([.month, .day], from: read)
        parts.hour = minute / 60
        parts.minute = minute % 60
        let year = calendar.component(.year, from: now)
        let fits = (year - 1...year + 1).compactMap { year -> Date? in
            var parts = parts
            parts.year = year
            return calendar.date(from: parts)
        }.filter { day in
            words.count > 2 && calendar.shortWeekdaySymbols[calendar.component(.weekday, from: day) - 1] == words[0]
        }
        if let nearest = fits.min(by: { abs($0.timeIntervalSince(now)) < abs($1.timeIntervalSince(now)) }) { return nearest }
        let start = calendar.startOfDay(for: now).addingTimeInterval(-1)
        return calendar.nextDate(after: start, matching: parts, matchingPolicy: .nextTime)
    }
}

/// A lock screen that keeps the game's time. The wallpaper is a picture called
/// "LockWallpaper" in the asset catalogue; until there is one, a plain fade.
struct PresentationLockScreen: View {
    let scene: GameLink.Scene
    let onTap: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text(scene.date)
                .font(.system(size: 21, weight: .semibold))
                .padding(.top, 30)
            Text(scene.time)
                .font(.system(size: 98, weight: .semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Spacer(minLength: 0)
            DoseLockCard(scene: scene)
                .contentShape(Rectangle())
                .onTapGesture { if scene.kind == .taken { onTap() } }
                .padding(.horizontal, 12)
                .padding(.bottom, 96)
                .accessibilityIdentifier("presentation.card")
        }
        .foregroundStyle(.white.opacity(0.92))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { wallpaper.ignoresSafeArea() }
    }

    @ViewBuilder private var wallpaper: some View {
        if let picture = UIImage(named: "LockWallpaper") {
            Image(uiImage: picture).resizable().scaledToFill()
        } else {
            LinearGradient(
                colors: [
                    BrandColor.accentDeep.mix(with: .black, by: 0.55),
                    BrandColor.accentDeep.mix(with: .black, by: 0.15),
                    BrandColor.accent.mix(with: .white, by: 0.25),
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
    }
}

/// The reminder on the lock screen: the dose over the count, the three steps
/// top right, then what's happening now.
struct DoseLockCard: View {
    let scene: GameLink.Scene

    private var step: DoseStep {
        switch scene.kind {
        case .capOpen: .capOpen
        case .taken: .taken
        default: .reminder
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: BrandSpace.medium) {
            HStack(spacing: 10) {
                let square = RoundedRectangle(cornerRadius: 10, style: .continuous)
                HL.pill.view(size: 18)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(BrandColor.accent, in: square)
                    .background { square.fill(BrandColor.accentDeep).offset(y: 3) }
                    .padding(.bottom, 3)
                VStack(alignment: .leading, spacing: 1) {
                    Text(scene.label)
                        .achooTypography(BrandType.badge)
                        .foregroundStyle(.white.opacity(0.6))
                    Text(scene.figure)
                        .achooTypography(BrandType.section)
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                // A missed dose has no steps left to show.
                if scene.kind != .missed { DoseTracker(step: step) }
            }
            VStack(alignment: .leading, spacing: 2) {
                // Purple only while there is something to do.
                Text(scene.title)
                    .achooTypography(BrandType.sheet)
                    .foregroundStyle(scene.kind == .reminder ? BrandColor.accent : .white)
                Text(scene.line)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(.white.opacity(0.6))
            }
            .contentTransition(.opacity)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(.black, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .animation(DS.Motion.springStandard, value: scene)
        .accessibilityElement(children: .combine)
    }
}

private struct DoseTracker: View {
    let step: DoseStep

    var body: some View {
        HStack(spacing: 0) {
            ForEach(DoseStep.allCases, id: \.self) { item in
                let reached = item.rawValue <= step.rawValue
                if item != .reminder {
                    Capsule()
                        .fill(.white.opacity(reached ? 1 : 0.16))
                        .frame(width: 12, height: 3)
                }
                Circle()
                    .fill(.white.opacity(reached ? 1 : 0.16))
                    .frame(width: 30, height: 30)
                    .overlay {
                        item.icon.view(size: 15)
                            .foregroundStyle(reached ? Color.black : .white.opacity(0.5))
                    }
            }
        }
        .accessibilityHidden(true)
    }
}
