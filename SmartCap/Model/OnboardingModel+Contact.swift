import Foundation

/// Missed doses and the trusted contact: Level 1 (one missed), Level 2 (two
/// in a row: the offer, or the warning) and Level 3 (one text was sent).
/// A missed notification alone never counts: the window closed, the cap
/// wasn't opened and there was no "I took it".
extension OnboardingModel {
    /// Missed days in a row, ending yesterday or today. A taken day resets it.
    func missedStreak(now: Date = Date()) -> (count: Int, start: Date?) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: ladderNow(now))
        let byDay = Dictionary(dose.state.history.map { (calendar.startOfDay(for: $0.date), $0) }, uniquingKeysWith: { $1 })
        var day = dose.state.phase == .missed ? today : (calendar.date(byAdding: .day, value: -1, to: today) ?? today)
        var count = 0
        var start: Date?
        while let record = byDay[day], record.missed || record.status == .missed, record.takenAt == nil {
            count += 1
            start = day
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return (count, start)
    }

    /// The sheet to show when Home opens, if any. No alerts while the cap is
    /// offline or the bottle is empty, and at most one per level in a missed
    /// stretch: the first miss, then the second in a row.
    func pendingContactSheet(now: Date = Date()) -> ContactSheet? {
        if let contact = setup.trustedContact, contact.invite == .waiting,
           let invited = contact.invitedAt,
           (Calendar.current.dateComponents([.day], from: invited, to: ladderNow(now)).day ?? 0) >= ContactCopy.inviteWaitDays {
            return .notAccepted
        }
        guard dose.state.isCapConnected, dose.state.pillsLeft > 0 else { return nil }
        let streak = missedStreak(now: now)
        guard streak.count > 0, let start = streak.start else { return nil }
        if setup.missedSheetAnsweredFor == start, streak.count < 2 || (setup.missedSheetAnsweredCount ?? 2) >= 2 { return nil }
        if streak.count == 1 { return .missedOnce }
        if let contact = setup.trustedContact, contact.hasAccepted, contact.isOn { return .warning }
        if setup.trustedContact == nil, setup.contactOfferNeverAgain != true { return .offer }
        return nil
    }

    /// Called as Home appears.
    func checkContactSheet(now: Date = Date()) {
        guard contactSheet == nil, refillSheet == nil, isOnboardingComplete else { return }
        // In the presentation, missed doses only come up on the day about them.
        if GameLink.shared.isOn, GameLink.shared.scene?.kind != .offer { return }
        // The deadline passed with no answer: Level 3.
        if let deadline = setup.contactDeadline, deadline <= ladderNow(now) {
            sendCheckInText()
            return
        }
        guard let sheet = pendingContactSheet(now: now) else { return }
        if sheet == .warning, setup.contactDeadline == nil {
            setup.contactDeadline = contactDeadline(from: ladderNow(now))
            dose.ringCap()
            saveProgress()
        }
        contactSheet = sheet
    }

    /// 3 hours from now; a warning late in the evening waits for the morning.
    func contactDeadline(from now: Date) -> Date {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)
        if hour >= ContactCopy.latestHour || hour < 7 {
            let base = hour < 7 ? now : (calendar.date(byAdding: .day, value: 1, to: now) ?? now)
            return calendar.date(bySettingHour: ContactCopy.morningHour, minute: 0, second: 0, of: base) ?? now
        }
        return calendar.date(byAdding: .hour, value: ContactCopy.deadlineHours, to: now) ?? now
    }

    private func markStretchAnswered() {
        let streak = missedStreak()
        setup.missedSheetAnsweredFor = streak.start
        setup.missedSheetAnsweredCount = streak.count
        saveProgress()
    }

    // MARK: Level 1

    /// "I did take it": yesterday counts as taken, late.
    func missedDoseWasTaken() {
        let calendar = Calendar.current
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: ladderNow())) {
            dose.annotate(day: yesterday, status: .late, source: .manual, schedule: nil)
        }
        log.record("missed_sheet", ["answer": "took_it"])
        setup.missedSheetAnsweredFor = nil
        contactSheet = nil
        saveProgress()
    }

    func acknowledgeMissedDose() {
        log.record("missed_sheet", ["answer": "ok"])
        markStretchAnswered()
        contactSheet = nil
    }

    // MARK: Level 2 offer

    var offersNeverAskAgain: Bool { (setup.contactOfferDeclines ?? 0) >= 2 }

    func declineContactOffer() {
        setup.contactOfferDeclines = (setup.contactOfferDeclines ?? 0) + 1
        log.record("contact_offer", ["answer": "not_now"])
        markStretchAnswered()
        contactSheet = nil
    }

    func neverOfferContact() {
        setup.contactOfferNeverAgain = true
        log.record("contact_offer", ["answer": "never"])
        markStretchAnswered()
        contactSheet = nil
    }

    func chooseSomeone() {
        log.record("contact_offer", ["answer": "choose"])
        markStretchAnswered()
        contactSheet = nil
        isContactSetupPresented = true
    }

    // MARK: Sign-up

    /// The invite went out through Messages (or test mode pretended).
    func saveInvitedContact(name: String, phone: String, now: Date = Date()) {
        setup.trustedContact = TrustedContact(name: name, phone: phone, invite: .waiting, invitedAt: ladderNow(now))
        log.record("contact_invited", ["test_mode": String(TestMode.isOn)])
        saveProgress()
    }

    /// The fake service's "they said yes".
    func contactAccepted() {
        guard setup.trustedContact?.invite == .waiting else { return }
        setup.trustedContact?.invite = .accepted
        log.record("contact_accepted")
        Haptics.play(.success)
        saveProgress()
    }

    func remindContact(now: Date = Date()) {
        setup.trustedContact?.invitedAt = ladderNow(now)
        log.record("contact_reminded", ["test_mode": String(TestMode.isOn)])
        contactSheet = nil
        saveProgress()
    }

    func chooseSomeoneElse() {
        setup.trustedContact = nil
        contactSheet = nil
        saveProgress()
        isContactSetupPresented = true
    }

    // MARK: Level 2 warning and Level 3

    /// "I took it": today's dose is marked and nothing is sent.
    func warningTookIt() {
        setup.contactDeadline = nil
        dose.markTaken(at: ladderNow())
        log.record("contact_warning", ["answer": "took_it"])
        markStretchAnswered()
        contactSheet = nil
    }

    /// "I'm OK, don't tell them".
    func warningImOK() {
        setup.contactDeadline = nil
        log.record("contact_warning", ["answer": "ok"])
        markStretchAnswered()
        contactSheet = nil
    }

    /// The deadline passed with no answer: one text, and the person is told.
    /// Test mode only records it.
    func sendCheckInText() {
        setup.contactDeadline = nil
        log.record("contact_texted", ["test_mode": String(TestMode.isOn)])
        markStretchAnswered()
        contactSheet = .sent
    }

    /// "Message Sam": opens Messages, or says so in test mode.
    func messageContact() -> String? {
        guard let contact = setup.trustedContact else { return nil }
        if TestMode.isOn { return TestMode.description(of: "text \(contact.firstName)") }
        if let url = URL(string: "sms:\(contact.phone.filter { $0.isNumber || $0 == "+" })") {
            UIApplicationOpener.open(url)
        }
        return nil
    }

    // MARK: Settings

    func setContactOn(_ isOn: Bool) {
        setup.trustedContact?.isOff = isOn ? nil : true
        log.record("contact_toggle", ["on": String(isOn)])
        saveProgress()
    }

    func removeContact() {
        setup.trustedContact = nil
        setup.contactDeadline = nil
        log.record("contact_removed")
        saveProgress()
    }

    // MARK: Debug

    func debugContactSheet(_ sheet: ContactSheet, now: Date = Date()) {
        isDebugMenuPresented = false
        ensureSampleSetup(now: now)
        refillSheet = nil
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: ladderNow(now))
        // Seed one or two missed days before today.
        let misses = sheet == .missedOnce ? 1 : 2
        var records = dose.state.history.filter { record in
            guard let days = calendar.dateComponents([.day], from: record.date, to: today).day else { return true }
            return days == 0 || days > misses
        }
        for offset in 1...misses {
            if let day = calendar.date(byAdding: .day, value: -offset, to: today) {
                var record = DoseState.DayRecord(date: day)
                record.missed = true
                record.status = .missed
                records.append(record)
            }
        }
        dose.replaceHistory(records)
        dose.setPillsLeft(max(dose.state.pillsLeft, 20))
        setup.missedSheetAnsweredFor = nil
        setup.contactDeadline = nil
        switch sheet {
        case .missedOnce: break
        case .offer: setup.trustedContact = nil
        case .notAccepted:
            setup.trustedContact = TrustedContact(
                name: "Sam Rivera", phone: "555 0100", invite: .waiting,
                invitedAt: calendar.date(byAdding: .day, value: -4, to: today)
            )
        case .warning, .sent:
            setup.trustedContact = TrustedContact(name: "Sam Rivera", phone: "555 0100", invite: .accepted)
        }
        path = [.home]
        contactSheet = nil
        if sheet == .sent {
            contactSheet = .sent
        } else {
            checkContactSheet(now: now)
        }
        saveProgress()
    }

    /// The sign-up screens, from How it works.
    func debugContactSetup() {
        isDebugMenuPresented = false
        ensureSampleSetup()
        setup.trustedContact = nil
        path = [.home]
        isContactSetupPresented = true
    }
}
