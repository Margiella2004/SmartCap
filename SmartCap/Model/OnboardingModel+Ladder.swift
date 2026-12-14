import Foundation

/// The reminder ladder (Part 5.5): the dose's phase moves with the window's
/// steps. Home, the Live Activity, the notifications and the cap all follow
/// the one `DoseState`.
extension OnboardingModel {
    /// True when this is the app's own store, not a test's.
    private var isLive: Bool { dose === DoseStore.shared }

    var notificationScheduler: NotificationScheduler? {
        guard isLive else { return nil }
        let notifications = DoseNotifications.shared
        notifications.clock = { [weak self] in self?.ladderNow() ?? Date() }
        notifications.quiet = { [weak self] in self?.quietHours ?? .standard }
        notifications.speed = Double(debug.ladderSpeed)
        notifications.log = log
        return notifications
    }

    // MARK: The clock

    /// The ladder's time: real, or running ahead at the debug menu's speed.
    func ladderNow(_ real: Date = Date()) -> Date {
        guard let epoch = ladderEpoch else { return real }
        return epoch.virtual.addingTimeInterval(real.timeIntervalSince(epoch.real) * Double(debug.ladderSpeed))
    }

    /// ×1, ×10 or ×60: each minute then takes 60, 6 or 1 seconds.
    func setLadderSpeed(_ speed: Int) {
        let now = ladderNow()
        debug.ladderSpeed = max(speed, 1)
        ladderEpoch = speed > 1 ? (Date(), now) : (ladderEpoch == nil ? nil : (Date(), now))
        DoseNotifications.shared.speed = Double(debug.ladderSpeed)
        log.record("debug_ladder_speed", ["speed": String(speed)])
        planChanged(.launch)
    }

    /// Back to the real clock.
    func resetLadderClock() {
        ladderEpoch = nil
        debug.ladderSpeed = 1
        planChanged(.launch)
    }

    // MARK: Running

    private enum LadderEvent: Equatable {
        case opens
        case step(LadderStep.Kind)

        var name: String {
            switch self {
            case .opens: "opens"
            case .step(let kind): kind.rawValue
            }
        }
    }

    private func events(for schedule: DoseSchedule) -> [(event: LadderEvent, at: Date)] {
        [(.opens, schedule.opens)] + schedule.ladder.map { (.step($0.kind), $0.at) }
    }

    /// Waits for the window's next step and fires it. Restarted on every recompute.
    func restartLadder() {
        ladderTask?.cancel()
        ladderTask = nil
        guard isOnboardingComplete, let schedule = dose.state.schedule else { return }
        let speed = Double(max(debug.ladderSpeed, 1))
        ladderTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let now = self.ladderNow()
                guard let next = self.events(for: schedule).first(where: { $0.at > now }) else {
                    // This window is over: line up the next one.
                    self.ladderTask = nil
                    self.planChanged(.launch)
                    return
                }
                let wait = max(next.at.timeIntervalSince(now) / speed, 0.05)
                do { try await Task.sleep(for: .seconds(wait)) } catch { return }
                guard !Task.isCancelled else { return }
                self.fire(next.event, schedule: schedule)
            }
        }
    }

    private func fire(_ event: LadderEvent, schedule: DoseSchedule) {
        let state = dose.state
        let isTaken = state.phase == .taken
        log.record("ladder_step", ["step": event.name, "phase": state.phase.rawValue])
        pendingPhaseSource = "ladder"
        switch event {
        case .opens:
            dose.startNewDoseDay(at: ladderNow())
        case .step(.capLight):
            if state.phase == .upcoming { dose.setPhase(.aboutToTake, at: ladderNow()) }
        case .step(.notification):
            guard !isTaken, state.phase.step <= 1 else { return }
            if state.proximity == .outOfRange {
                goAway()
            } else {
                if state.phase == .upcoming { dose.setPhase(.aboutToTake, at: ladderNow()) }
                if isLive { DoseActivityCenter.shared.start(dose.state) }
            }
        case .step(.capSound):
            guard !isTaken, state.phase == .aboutToTake || state.phase == .upcoming else { return }
            if state.proximity == .outOfRange {
                goAway()
            } else {
                dose.setPhase(.ringing, at: ladderNow())
            }
        case .step(.lastCall):
            if !isTaken { dose.setWindowClosingSoon(true) }
        case .step(.close):
            arriveHomeTask?.cancel()
            dose.setWindowClosingSoon(false)
            guard !isTaken else { return }
            dose.setPhase(.missed, at: schedule.opens)
            dose.annotate(day: schedule.doseDay, status: .missed, source: nil, schedule: schedule)
        }
    }

    /// Away at reminder time: the cap stays silent.
    private func goAway() {
        guard dose.state.phase != .away else { return }
        dose.setPhase(.away, at: ladderNow())
        if isLive {
            DoseNotifications.shared.replaceReminderWithAway()
            DoseActivityCenter.shared.start(dose.state)
        }
    }

    // MARK: Following the dose

    /// Called after every change to today's dose.
    func doseStateChanged(_ state: DoseState) {
        let previous = lastDoseState
        lastDoseState = state

        if let previous, previous.phase != state.phase {
            log.record("dose_phase", [
                "from": previous.phase.rawValue, "to": state.phase.rawValue, "source": pendingPhaseSource ?? "app",
            ])
            pendingPhaseSource = nil
        }

        // Taken: on time, late or early, against the window it belongs to.
        if state.phase == .taken, previous?.phase != .taken, let takenAt = state.takenAt, let schedule = state.schedule {
            let at = ladderEpoch == nil ? takenAt : ladderNow()
            let status = ScheduleEngine.status(takenAt: at, schedule: schedule) ?? .late
            let source: DoseSource = previous?.phase == .pillOut || previous?.phase == .capOpen ? .cap : .manual
            dose.annotate(day: at, status: status, source: source, schedule: schedule)
            log.record("dose_taken", ["status": status.rawValue, "source": source.rawValue])
            arriveHomeTask?.cancel()
            checkMilestones()
            scheduleAutoCheckIn()
            if isLive {
                DoseNotifications.shared.cancelPending()
                // Refill reminders, as the count crosses a week and three days.
                let perDay = max(setup.medication.pillsPerDose, 1)
                if state.pillsLeft == 7 * perDay { DoseNotifications.shared.post(.refillWeek) }
                if state.pillsLeft == 3 * perDay { DoseNotifications.shared.post(.refillSoon) }
            }
        }

        if state.phase != .taken, previous?.phase == .taken { milestoneToday = nil }

        // Home again before the window closes: the ladder resumes at its second step.
        if let previous, previous.proximity == .outOfRange, state.proximity != .outOfRange,
           state.phase == .away, let schedule = state.schedule, ladderNow() < schedule.closes {
            log.record("arrived_home")
            dose.setPhase(.aboutToTake, at: ladderNow())
            if isLive { DoseNotifications.shared.post(.home) }
            arriveHomeTask?.cancel()
            let wait = 10 * 60 / Double(max(debug.ladderSpeed, 1))
            arriveHomeTask = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(wait)) } catch { return }
                guard let self, self.dose.state.phase == .aboutToTake else { return }
                self.dose.setPhase(.ringing, at: self.ladderNow())
            }
        }

        if let previous, previous.flags.capLeftOpen != state.flags.capLeftOpen, state.flags.capLeftOpen, isLive {
            DoseNotifications.shared.post(.capOpen)
        }
    }

    func capClosedOnHome() { dose.markTaken() }

    /// The check-in no longer opens by itself after a dose: the taken card
    /// offers "Log how you feel" and Home's Check-in tile turns orange.
    private func scheduleAutoCheckIn() {}

    /// A button on a notification.
    func handleNotificationAction(_ identifier: String) {
        log.record("notification_action", ["action": identifier])
        pendingPhaseSource = "notification"
        switch DoseNotifications.Action(rawValue: identifier) {
        case .ring: dose.ringCap()
        case .took: dose.markTaken()
        case .remind: DoseNotifications.shared.remindAgain()
        case .tomorrow: snoozeRefill()
        case nil: break
        }
    }

    func snoozeRefill(now: Date = Date()) {
        setup.refillSnoozedUntil = Calendar.current.date(byAdding: .day, value: 1, to: now)
        saveProgress()
    }

    // MARK: What Home says

    struct DoseHeadline: Equatable {
        /// Replaces the status line: "Next dose around 8:10".
        var title: String?
        /// Under the medication's name.
        var detail: String?
        /// True before the window opens: the card is the quiet upcoming one.
        var isUpcoming = false
    }

    /// Home's words for the schedule (Part 5.9).
    func doseHeadline(now real: Date = Date()) -> DoseHeadline {
        let state = dose.state
        guard let schedule = state.schedule else { return DoseHeadline() }
        let now = ladderNow(real)
        let expected = ScheduleEngine.displayText(schedule.expected)
        let closes = ScheduleEngine.displayText(schedule.closes)
        let after = state.anchorName.map { "After \(AnchorCopy.short(for: $0))" }

        switch state.phase {
        case .taken:
            let status = state.record(on: state.takenAt ?? now)?.status
            var text: String? = switch status {
            case .late: "Taken late"
            case .early: ClinicalCopy.tookItEarly
            case .onTime: "On time"
            default: nil
            }
            // Day 1 only, in the first phase.
            if treatmentDay(now: real) == 1, !doseRecentlyChanged { text = "Week 1 · one step at a time" }
            // A milestone takes the subtitle's place for the day.
            if let milestone = milestoneToday { text = milestone.copy }
            return DoseHeadline(detail: text)
        case .missed:
            return DoseHeadline(detail: "Next dose around \(expected)")
        case .away:
            return DoseHeadline(detail: "We'll remind you when you get back")
        case .upcoming where now < schedule.opens:
            let isFirst = state.history.isEmpty && !Calendar.current.isDate(schedule.opens, inSameDayAs: now)
            if isFirst, let anchor = state.anchorName {
                return DoseHeadline(
                    title: "Your first reminder is around \(expected) tomorrow",
                    detail: "Right after \(AnchorCopy.short(for: anchor)) · \(state.spotName)", isUpcoming: true
                )
            }
            return DoseHeadline(
                title: "Next dose around \(expected)",
                detail: [after, state.spotName].compactMap { $0 }.joined(separator: " · "), isUpcoming: true
            )
        case .upcoming:
            return DoseHeadline(title: schedule.label, detail: "Around \(expected) · closes \(closes)")
        default:
            let left = schedule.closes.timeIntervalSince(now)
            if left <= 15 * 60 { return DoseHeadline(detail: "Window closes at \(closes)") }
            let minutes = Int(left / 60)
            let text = minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
            return DoseHeadline(detail: "Closes in \(text)")
        }
    }

    // MARK: Debug

    /// "Set anchor time to now + 1 min", so the ladder starts right away.
    func debugAnchorSoon() {
        guard var anchor = setup.scheduleAnchor else { return }
        let old = anchor.usualTime
        let soon = ladderNow().addingTimeInterval(60)
        let time = ClockTime(of: soon, calendar: .current)
        if anchor.weekendTime != nil, Calendar.current.isDateInWeekend(soon) {
            anchor.weekendTime = time
        } else {
            anchor.usualTime = time
        }
        setup.scheduleAnchor = anchor
        log.record("anchor_time_set", ["old": old.text, "new": time.text, "from": "debug"])
        dose.startNewDoseDay(at: ladderNow())
        dose.annotate(day: ladderNow(), status: nil, source: nil, schedule: nil)
        planChanged(.routine)
    }

    /// "Jump to ladder step 0–5": the clock moves to just before that step.
    func debugJumpToLadderStep(_ index: Int) {
        guard let schedule = dose.state.schedule else { return }
        let all = events(for: schedule)
        guard all.indices.contains(index) else { return }
        if dose.state.phase == .taken || dose.state.phase == .missed { dose.startNewDoseDay(at: ladderNow()) }
        ladderEpoch = (Date(), all[index].at.addingTimeInterval(-1))
        log.record("debug_ladder_jump", ["step": all[index].event.name])
        // Catch the phase up with the steps that were skipped.
        if index > 1 { dose.setPhase(.aboutToTake, at: ladderNow()) }
        restartLadder()
    }

    /// "Quiet hours now".
    func debugQuietHoursNow() {
        let minute = ClockTime(of: ladderNow(), calendar: .current).minutes
        dose.updateSettings {
            $0.quietStart = ClockTime(minutes: minute - 30).minutes
            $0.quietEnd = ClockTime(minutes: minute + 180).minutes
        }
        planChanged(.reminder)
    }

    enum TakenSeed: String, CaseIterable, Identifiable {
        case onTime, late, mixed
        var id: String { rawValue }
        var label: String {
            switch self {
            case .onTime: "On time"
            case .late: "25 min late"
            case .mixed: "Mixed"
            }
        }
    }

    /// "Seed 7 days of taken times".
    func debugSeedTakenTimes(_ seed: TakenSeed) {
        guard let anchor = setup.scheduleAnchor else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: ladderNow())
        let offsets: [Int] = switch seed {
        case .onTime: [2, -3, 4, 0, -2, 5, 1]
        case .late: [22, 31, 25, 19, 28, 26, 24]
        case .mixed: [0, 34, -8, 150, 22, 3, 40]
        }
        var records: [DoseState.DayRecord] = dose.state.history.filter { calendar.isDate($0.date, inSameDayAs: today) }
        for (index, offset) in offsets.enumerated() {
            guard let day = calendar.date(byAdding: .day, value: -(offsets.count - index), to: today) else { continue }
            let schedule = ScheduleEngine.doseSchedule(
                anchor: anchor, settings: reminder, quiet: quietHours,
                timeOfDay: setup.timeOfDay ?? .morning, date: day
            )
            let takenAt = schedule.expected.addingTimeInterval(TimeInterval(offset * 60))
            var record = DoseState.DayRecord(date: day)
            record.takenAt = takenAt
            record.status = ScheduleEngine.status(takenAt: takenAt, schedule: schedule) ?? .late
            record.late = record.status == .late
            record.expected = schedule.expected
            record.opens = schedule.opens
            record.closes = schedule.closes
            record.source = .cap
            records.append(record)
        }
        dose.replaceHistory(records)
        // Old enough that learning is allowed to speak.
        setup.scheduleAnchor?.askedAt = calendar.date(byAdding: .day, value: -10, to: today) ?? today
        setup.scheduleAnchor?.lastKeptAt = nil
        if setup.setupCompletedAt != nil {
            setup.setupCompletedAt = calendar.date(byAdding: .day, value: -10, to: today)
        }
        log.record("debug_seed_taken", ["preset": seed.rawValue])
        planChanged(.launch)
    }
}
