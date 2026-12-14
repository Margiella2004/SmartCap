import Foundation

/// Home in its new and used states (Part 9, section 12): which one card sits
/// above the dose, and what its buttons do.
extension OnboardingModel {
    enum HomeCard: Equatable {
        case putBottle(surface: String)
        case finishCapSetup
        case exactSpot
        case pairCap
        case learning(LearnedSuggestion)
        case bottleMoved(surface: String)
        case routineChanged
        case removedAnchor(activity: String, surface: String)
        case refill(daysLeft: Int)
        case trustedContact

        var id: String {
            switch self {
            case .putBottle: "putBottle"
            case .finishCapSetup: "finishCapSetup"
            case .exactSpot: "exactSpot"
            case .pairCap: "pairCap"
            case .learning: "learning"
            case .bottleMoved: "bottleMoved"
            case .routineChanged: "routineChanged"
            case .removedAnchor: "removedAnchor"
            case .refill: "refill"
            case .trustedContact: "trustedContact"
            }
        }
    }

    /// From the end of onboarding until three dose days have passed.
    func isNewHome(now: Date = Date()) -> Bool {
        guard let finished = setup.setupCompletedAt else { return false }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: finished), to: calendar.startOfDay(for: ladderNow(now))
        ).day ?? 0
        return days < 3
    }

    /// How many days of the treatment have passed, starting at 1.
    func treatmentDay(now: Date = Date()) -> Int? {
        guard let start = setup.treatmentStartDate else { return nil }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: ladderNow(now))
        ).day ?? 0
        return max(days, 0) + 1
    }

    /// The offer to move the reminder, when the cap's times say so.
    func learnedSuggestion(now: Date = Date()) -> LearnedSuggestion? {
        guard let anchor = setup.scheduleAnchor else { return nil }
        return ScheduleEngine.learnedTime(
            history: dose.state.history, anchor: anchor, settings: reminder, now: ladderNow(now)
        )
    }

    /// Whole days since onboarding finished.
    func daysSinceSetup(now: Date = Date()) -> Int {
        guard let finished = setup.setupCompletedAt else { return 0 }
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: finished), to: calendar.startOfDay(for: ladderNow(now))
        ).day ?? 0
    }

    /// The parts onboarding left out come back here, one at a time: the cap.
    /// The room scan is
    /// retired for now, so nothing offers it.
    private var setupCard: HomeCard? {
        if bottleReminderPending, let spot = chosenSpot { return .putBottle(surface: spot.displayName) }
        if setup.capSetupUnfinished == true, cap != nil { return .finishCapSetup }
        if cap == nil { return .pairCap }
        // Someone for hard days is offered only at the second missed dose
        // in a row now (see OnboardingModel+Contact), never as a card.
        return nil
    }

    /// "Not now" on the trusted-contact card.
    func dismissTrustedContactCard() {
        setup.trustedContactCardDismissed = true
        log.record("trusted_contact_card", ["choice": "not_now"])
        saveProgress()
    }

    /// At most one card between the week strip and the dose.
    func homeCard(now: Date = Date()) -> HomeCard? {
        if isNewHome(now: now) { return setupCard }
        let state = dose.state
        let inWindow = state.schedule.map { $0.contains(ladderNow(now)) && state.phase != .taken } ?? false
        if !inWindow, let suggestion = learnedSuggestion(now: now) { return .learning(suggestion) }
        if bottleMovedDetected, let spot = chosenSpot { return .bottleMoved(surface: spot.displayName) }
        if let activity = setup.removedSpotAnchor, let spot = chosenSpot {
            return .removedAnchor(activity: activity, surface: spot.displayName)
        }
        if setup.spotNeedsCheck == true, chosenSpot != nil { return .routineChanged }
        // Running low shows on the Supply tile, not as a card.
        return setupCard
    }

    /// Days 1 to 3 only.
    func showsCoachLine(now: Date = Date()) -> Bool {
        isNewHome(now: now) && dose.state.phase != .taken
    }

    // MARK: Card actions

    /// "Move it": only the anchor time changes.
    func moveReminder(to suggestion: LearnedSuggestion) {
        guard var anchor = setup.scheduleAnchor else { return }
        let old = anchor.usualTime
        switch suggestion.days {
        case .everyDay, .weekdays: anchor.usualTime = suggestion.suggestedUsualTime
        case .weekends: anchor.weekendTime = suggestion.suggestedUsualTime
        }
        anchor.confidence = .learned
        anchor.lastSuggestionAt = ladderNow()
        setup.scheduleAnchor = anchor
        log.record("learning_moved", ["old": old.text, "new": suggestion.suggestedUsualTime.text])
        Haptics.play(.success)
        planChanged(.learned)
    }

    /// "Keep 8:00": no suggestion again for two weeks.
    func keepReminder() {
        setup.scheduleAnchor?.lastSuggestionAt = ladderNow()
        setup.scheduleAnchor?.lastKeptAt = ladderNow()
        log.record("learning_kept")
        Haptics.play(.select)
        saveProgress()
    }

    func dismissSpotCheck() {
        setup.spotNeedsCheck = nil
        setup.removedSpotAnchor = nil
        bottleMovedDetected = false
        saveProgress()
    }

    /// Home's cards that open the 3D editor.
    func openEditorFromHome() {
        dismissSpotCheck()
        ensureSpace()
        focusedRoomID = nil
        path = [.home, .space]
    }

    /// "Finish cap setup" and "Pair your cap", after onboarding.
    func openCapSetupFromHome(pairing: Bool) {
        capSetup = CapSetupState()
        if pairing {
            path = [.home, .addCap]
        } else {
            capSetup.step = .paired
            path = [.home, .screwOn]
        }
    }

    /// The cap flow reached its end after onboarding: back to Home.
    func finishCapSetupFromHome() {
        setup.capSetupUnfinished = nil
        if cap == nil { cap = CapInfo(pillCount: setup.bottleCount, batteryPercent: 100) }
        saveProgress()
        path = [.home]
    }

    // MARK: Debug: Home states (Part 9, 12.3)

    enum HomeState: String, CaseIterable, Identifiable {
        case newBeforeWindow, newWindowOpen, newScanSkipped
        case usedUpcoming, usedRingingClose, usedTakenMood, usedMissedYesterday, usedLearning, usedRefillLow

        var id: String { rawValue }

        var label: String {
            switch self {
            case .newBeforeWindow: "Home: new (before first window)"
            case .newWindowOpen: "Home: new (window open)"
            case .newScanSkipped: "Home: new (scan skipped)"
            case .usedUpcoming: "Home: used (morning, upcoming)"
            case .usedRingingClose: "Home: used (ringing, close)"
            case .usedTakenMood: "Home: used (taken + mood)"
            case .usedMissedYesterday: "Home: used (missed yesterday)"
            case .usedLearning: "Home: used (learning card)"
            case .usedRefillLow: "Home: used (refill low)"
            }
        }
    }

    /// The sample person, set up and on Home, for states that need a finished setup.
    func ensureSampleSetup(now: Date = Date()) {
        if setup.dosePosition == nil || setup.scheduleAnchor == nil {
            prefillSetup(dorm: false, now: now)
            placeDose(at: 3)
            saveAnchor(usual: ClockTime(8), weekend: nil, unsure: false, source: "debug")
        }
        commitSetup()
        if cap == nil { cap = CapInfo(pillCount: setup.bottleCount, batteryPercent: 82) }
        ensureSpace()
        // The seed's pins: each activity on its usual surface, as if placed in AR.
        if pins.isEmpty, let space {
            for entry in setup.activities {
                if let object = SpotDefaults.object(for: entry, in: space) {
                    pins[entry.id] = object.id
                    pinSources[entry.id] = .ar
                }
            }
        }
        if setup.trustedContact == nil { setup.trustedContact = TrustedContact(name: "Alex", phone: "555 0100") }
        if setup.prescriber == nil { setup.prescriber = PrescriberContact(name: "Dr. Lee", contact: "555 0142") }
        if chosenSpotID == nil, !scanSkipped {
            chosenSpotID = spotSuggestion?.objectId
            bottleSpotSource = .arGhostAccepted
            bottlePlacedPhysically = true
        }
        if setup.setupCompletedAt == nil { setup.setupCompletedAt = now }
        isOnboardingComplete = true
    }

    func debugHome(_ state: HomeState, now: Date = Date()) {
        let calendar = Calendar.current
        isDebugMenuPresented = false
        ladderEpoch = nil
        debug.ladderSpeed = 1
        scanSkipped = false
        bottleReminderPending = false
        bottleMovedDetected = false
        setup.refillSnoozedUntil = nil
        setup.spotNeedsCheck = nil
        setup.removedSpotAnchor = nil
        ensureSampleSetup(now: now)
        dose.setProximity(.sameHome)
        dose.setPillsLeft(25)
        let longAgo = calendar.date(byAdding: .day, value: -18, to: now)
        setup.scheduleAnchor?.lastKeptAt = nil
        // Back to the sample person's time, whatever an earlier test set.
        if setup.timeOfDay != .night { setup.scheduleAnchor?.usualTime = ClockTime(8) }

        switch state {
        case .newBeforeWindow, .newWindowOpen, .newScanSkipped:
            setup.setupCompletedAt = now
            setup.treatmentStartDate = now
            setup.scheduleAnchor?.askedAt = now
            dose.replaceHistory([])
            dose.setPillsLeft(setup.bottleCount)
            dose.startNewDoseDay(at: now)
            if state == .newScanSkipped {
                scanSkipped = true
                chosenSpotID = nil
            }
        default:
            setup.setupCompletedAt = longAgo
            setup.treatmentStartDate = longAgo
            setup.scheduleAnchor?.askedAt = longAgo ?? now
            dose.replaceHistory([])
            dose.seedHistory(at: now)
            dose.startNewDoseDay(at: now)
        }
        syncDose()

        switch state {
        case .newWindowOpen:
            debugJumpToLadderStep(1)
        case .usedRingingClose:
            debugJumpToLadderStep(3)
            dose.setPhase(.ringing, at: ladderNow())
            dose.setProximity(.near)
        case .usedTakenMood:
            debugJumpToLadderStep(2)
            dose.setPhase(.aboutToTake, at: ladderNow())
            dose.markTaken(at: ladderNow())
        case .usedMissedYesterday:
            if let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)) {
                var records = dose.state.history.filter { !calendar.isDate($0.date, inSameDayAs: yesterday) }
                var record = DoseState.DayRecord(date: yesterday)
                record.missed = true
                record.status = .missed
                records.append(record)
                dose.replaceHistory(records)
            }
        case .usedLearning:
            debugSeedTakenTimes(.late)
        case .usedRefillLow:
            dose.setPillsLeft(6)
        default:
            break
        }
        log.record("debug_home_state", ["state": state.rawValue])
        saveProgress()
        path = [.home]
    }
}
