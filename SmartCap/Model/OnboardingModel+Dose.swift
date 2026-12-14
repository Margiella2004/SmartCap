import Foundation

/// "Place your dose" and the anchor-time question (Part 4 step 7, Part 5.3).
extension OnboardingModel {
    /// Puts the dose after `position` activities: 0 makes it first.
    func placeDose(at position: Int) {
        var activities = setup.activities
        let dose = setup.routine.first { $0.isDose } ?? .dose()
        let index = min(max(position, 0), activities.count)
        activities.insert(dose, at: index)
        guard activities != setup.routine else { return }
        setup.routine = activities
        // A different neighbour means the time question is asked again.
        if ScheduleEngine.needsTimeQuestion(routine: setup.routine, anchor: setup.scheduleAnchor) {
            setup.scheduleAnchor = nil
        }
        log.record("dose_placed", ["position": String(index), "after": timeAnchorEntry?.name ?? ""])
    }

    /// The activity the time question is about, and which side of the dose it is on.
    var timeAnchor: (entry: RoutineEntry, relation: ScheduleAnchor.Relation)? {
        guard let anchor = ScheduleEngine.timeAnchor(setup.routine),
              let entry = setup.routine.first(where: { $0.id == anchor.activityId }) else { return nil }
        return (entry, anchor.relation)
    }

    var timeAnchorEntry: RoutineEntry? { timeAnchor?.entry }

    /// "You'll take it after brushing your teeth, in the bathroom."
    var dosePlacementSentence: String? {
        guard let anchor = timeAnchor else { return nil }
        let word = anchor.relation == .before ? "after" : "before"
        let room = setup.roomName(anchor.entry.roomId).lowercased()
        return "You'll take it \(word) \(AnchorCopy.gerund(for: anchor.entry.name)), in the \(room)."
    }

    /// True when the dose's neighbour is in a bathroom.
    var isDoseAnchorInBathroom: Bool {
        timeAnchorEntry?.roomId == "bathroom"
    }

    /// The time the wheel starts on: the saved answer, or the preset's usual time.
    var anchorPrefill: ClockTime {
        if let saved = setup.scheduleAnchor {
            if saved.activityId == timeAnchorEntry?.id { return saved.usualTime }
            // The dose only moved one step: the new neighbour sits at the same moment.
            if let old = setup.routine.firstIndex(where: { $0.id == saved.activityId }),
               let dose = setup.routine.firstIndex(where: { $0.isDose }), abs(old - dose) <= 2 {
                return saved.usualTime
            }
        }
        return AnchorCopy.prefill(for: timeAnchorEntry?.name ?? "", timeOfDay: setup.timeOfDay ?? .morning)
    }

    /// The anchor as it would be saved, for the live sentence.
    func draftAnchor(usual: ClockTime, weekend: ClockTime?, unsure: Bool, now: Date = Date()) -> ScheduleAnchor? {
        guard let anchor = timeAnchor else { return nil }
        return ScheduleAnchor(
            activityId: anchor.entry.id, relation: anchor.relation, usualTime: usual,
            weekendTime: weekend, confidence: unsure ? .unsure : .set, askedAt: now
        )
    }

    /// "Set reminder".
    func saveAnchor(usual: ClockTime, weekend: ClockTime?, unsure: Bool, source: String = "onboarding") {
        guard let anchor = draftAnchor(usual: usual, weekend: weekend, unsure: unsure) else { return }
        let old = setup.scheduleAnchor?.usualTime.text ?? "none"
        setup.scheduleAnchor = anchor
        log.record("anchor_time_set", [
            "old": old, "new": usual.text, "from": source,
            "weekend": weekend?.text ?? "off", "confidence": anchor.confidence.rawValue,
        ])
        commitSetup()
    }

    var reminder: ReminderSettings {
        get { setup.reminderSettings ?? ReminderSettings() }
        set { setup.reminderSettings = newValue }
    }

    var quietHours: QuietHours {
        QuietHours(start: dose.state.settings.quietStart, end: dose.state.settings.quietEnd)
    }

    /// Today's window from the saved anchor, for copy that names times.
    func schedule(on date: Date = Date()) -> DoseSchedule? {
        guard let anchor = setup.scheduleAnchor else { return nil }
        return ScheduleEngine.doseSchedule(
            anchor: anchor, settings: reminder, quiet: quietHours,
            timeOfDay: setup.timeOfDay ?? .morning, date: date
        )
    }
}

extension OnboardingModel {
    /// "Not now" on the time question after a routine change: the old time
    /// stands for the new neighbour, marked as unsure.
    func keepAnchorTimeForNow() {
        guard let anchor = timeAnchor, var saved = setup.scheduleAnchor else { return }
        saved.activityId = anchor.entry.id
        saved.relation = anchor.relation
        saved.confidence = .unsure
        setup.scheduleAnchor = saved
        log.record("anchor_time_kept", ["for": anchor.entry.name])
        planChanged(.anchorTime)
    }
}
