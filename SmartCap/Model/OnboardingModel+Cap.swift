import Foundation

/// Pairing, the fit check and the cap tutorial. All faked: the timings and
/// the outcomes come from the debug menu.
extension OnboardingModel {
    static let capSearchTime: Double = 2.5
    static let capTimeout: Double = 15

    // MARK: Pairing

    func setCapStep(_ step: CapStep) {
        guard capSetup.step != step else { return }
        capSetup.step = step
        log.record("cap_step", ["step": step.code])
    }

    /// "Add cap", "Search again", and coming back from Settings.
    func searchForCap() {
        if debug.capFlow.bluetoothOff {
            setCapStep(.bluetoothOff)
        } else if debug.capFlow.bluetoothDenied {
            setCapStep(.bluetoothDenied)
        } else {
            setCapStep(.searching)
        }
    }

    /// P2 ran its course.
    func capSearchFinished() {
        switch debug.capFlow.search {
        case .neverFound:
            setCapStep(.cantFind)
        case .found:
            capSetup.found = [FoundCap(serial: "SC-0042-KT", signal: 0.9)]
            setCapStep(.available)
        case .several:
            capSetup.found = [
                FoundCap(serial: "SC-0042-KT", signal: 0.9),
                FoundCap(serial: "SC-0117-BX", signal: 0.6),
                FoundCap(serial: "SC-0308-RM", signal: 0.3),
            ]
            setCapStep(.available)
        }
    }

    /// P6 finished.
    func capPairingFinished() {
        if debug.capFlow.pairingFails {
            setCapStep(.failed)
            log.record("pairing_result", ["result": "failed"])
            return
        }
        cap = CapInfo(pillCount: setup.bottleCount, batteryPercent: 100)
        setup.capSetupUnfinished = nil
        capSetup.isRepairing = false
        Haptics.play(.success)
        log.record("pairing_result", ["result": "connected"])
        setCapStep(.paired)
    }

    /// Back from the Settings app after "Open Settings".
    func returnedFromSettings() {
        guard capSetup.step == .bluetoothOff || capSetup.step == .bluetoothDenied else { return }
        debug.capFlow.bluetoothOff = false
        debug.capFlow.bluetoothDenied = false
        searchForCap()
    }

    /// "Set up later": carry on with no cap. Home offers to pair it.
    func setUpCapLater() {
        cap = nil
        setup.capSetupUnfinished = true
        log.record("pairing_result", ["result": "skipped"])
        path.removeAll { $0 == .addCap || $0 == .screwOn || $0 == .capTutorial }
        finishSetup()
    }

    // MARK: Fit check

    func setFitStep(_ step: FitStep) {
        capSetup.fit = step
        if step.isError { capSetup.fitFailures[step, default: 0] += 1 }
        log.record("fit_step", ["step": step.code])
    }

    /// S2 finished measuring.
    func fitCheckFinished() {
        let result = debug.capFlow.fit.step
        if result == .on {
            capSetup.capCount = debug.capFlow.countMismatch ? max(setup.bottleCount - 3, 0) : setup.bottleCount
            setup.capCount = capSetup.capCount
            Haptics.play(.success)
        }
        setFitStep(result)
    }

    var hasCountMismatch: Bool {
        guard let count = capSetup.capCount else { return false }
        return count != setup.bottleCount
    }

    /// "Use 27": trust the cap's count.
    func useCapCount() {
        guard let count = capSetup.capCount else { return }
        setBottleCount(count)
        cap?.pillCount = count
        log.record("count_resolved", ["choice": "cap", "count": String(count)])
    }

    /// "Keep 30": trust what was typed.
    func keepEnteredCount() {
        capSetup.capCount = setup.bottleCount
        log.record("count_resolved", ["choice": "entered", "count": String(setup.bottleCount)])
    }

    /// F4 "Reconnect": straight to pairing, no search.
    func reconnectCap() {
        capSetup.isRepairing = true
        capSetup.fit = .screw
        setCapStep(.pairing)
        if path.last == .screwOn { path.removeLast() }
    }

    /// "Skip for now" after two failed tries: Home shows "Finish cap setup".
    func skipFitCheck() {
        setup.capSetupUnfinished = true
        log.record("fit_skipped")
        push(.capTutorial)
    }

    func canSkipFit(_ step: FitStep) -> Bool {
        capSetup.fitFailures[step, default: 0] >= 2
    }

    // MARK: Tutorial

    /// The cap was opened. In the tutorial this never counts as a dose.
    func fireCapOpened() {
        log.record("cap_opened", ["context": currentRoute == .capTutorial ? "tutorial" : "home"])
        if currentRoute == .capTutorial {
            guard capSetup.tutorial == 1 else { return }
            capSetup.tutorialOpened = true
            capSetup.tutorial = 2
            Haptics.play(.success)
        } else if dose.state.phase.step <= 1 {
            pendingPhaseSource = "cap"
            dose.setPhase(.capOpen)
        }
    }

    func fireCapClosed() {
        log.record("cap_closed", ["context": currentRoute == .capTutorial ? "tutorial" : "home"])
        if currentRoute == .capTutorial {
            guard capSetup.tutorial == 2 else { return }
            capSetup.tutorialClosed = true
        } else if dose.state.phase == .capOpen || dose.state.phase == .pillOut {
            pendingPhaseSource = "cap"
            capClosedOnHome()
        }
    }

    func skipTutorial() {
        log.record("tutorial_skipped", ["at": String(capSetup.tutorial)])
        finishSetup()
    }

    // MARK: Trusted contact

    func setTrustedContact(_ contact: TrustedContact?) {
        setup.trustedContact = contact
        log.record("trusted_contact", ["set": String(contact != nil)])
    }

    // MARK: Debug

    /// Opens a pairing or fit state directly.
    func jump(toCapStep step: CapStep) {
        isDebugMenuPresented = false
        capSetup = CapSetupState()
        if [.available, .hold, .pairing, .failed].contains(step) {
            capSearchFinished()
            capSetup.chosen = capSetup.found.first?.serial
        }
        capSetup.step = step
        path = Route.trail(to: .addCap)
    }

    func jump(toFitStep step: FitStep) {
        isDebugMenuPresented = false
        capSetup = CapSetupState()
        capSetup.step = .paired
        capSetup.fit = step
        if step == .on {
            capSetup.capCount = debug.capFlow.countMismatch ? max(setup.bottleCount - 3, 0) : setup.bottleCount
        }
        if cap == nil { cap = CapInfo(pillCount: setup.bottleCount, batteryPercent: 100) }
        path = Route.trail(to: .screwOn)
    }

    func jump(toTutorialStep step: Int) {
        isDebugMenuPresented = false
        capSetup.tutorial = min(max(step, 0), 3)
        capSetup.tutorialOpened = step >= 2
        capSetup.tutorialClosed = step >= 3
        path = Route.trail(to: .capTutorial)
    }
}
