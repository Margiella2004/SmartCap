import Foundation

/// Reschedules the local notifications for a window. The real one arrives
/// with the notifications milestone; until then nothing is scheduled.
@MainActor
protocol NotificationScheduler: AnyObject {
    func reschedule(for schedule: DoseSchedule?, plan: Plan)
}

@MainActor
final class NoNotificationScheduler: NotificationScheduler {
    func reschedule(for schedule: DoseSchedule?, plan: Plan) {}
}

/// The one place the routine, the anchor time, the pins and the bottle's spot
/// are kept in agreement (Part 8.5). Change the plan through `update`, and
/// everything that hangs off it is recomputed: both anchors, the spot
/// suggestion and the schedule. The result is written to `DoseState`, so
/// Home, the Live Activity and notifications all follow.
@MainActor
final class RoutineCoordinator {
    enum Reason: String, Sendable {
        case launch, onboarding
        case routineChanged, timeOfDayChanged
        case anchorTimeChanged, learnedTimeMoved, reminderSettingsChanged, timeZoneChanged
        case pinsChanged, bottleMoved, spaceChanged

        /// Changes that leave a window that is already open alone: only the
        /// next dose day uses the new time.
        var keepsOpenWindow: Bool {
            switch self {
            case .anchorTimeChanged, .learnedTimeMoved, .timeZoneChanged: true
            default: false
            }
        }
    }

    struct Outcome: Equatable, Sendable {
        var anchors: RoutineAnchors?
        var suggestion: SpotSuggestion?
        var schedule: DoseSchedule?
        /// The activity next to the dose changed, so the time must be asked again.
        var needsTimeQuestion = false
        /// The saved spot's surface is gone or can no longer hold a bottle.
        var spotInvalidated = false
        /// Pins dropped because their activity or furniture no longer exists.
        var removedPins = 0
    }

    private(set) var plan: Plan
    private(set) var space: SpaceModel
    private(set) var lastOutcome = Outcome()

    private let dose: DoseStore
    private let log: EventLog?
    private let scheduler: NotificationScheduler
    private let fileURL: URL?
    var calendar: Calendar

    /// `fileURL` nil keeps the plan in memory, for tests.
    init(
        plan: Plan? = nil,
        space: SpaceModel = .premade,
        dose: DoseStore,
        log: EventLog? = nil,
        scheduler: NotificationScheduler? = nil,
        fileURL: URL? = nil,
        calendar: Calendar = .current
    ) {
        self.space = space
        self.dose = dose
        self.log = log
        self.scheduler = scheduler ?? NoNotificationScheduler()
        self.fileURL = fileURL
        self.calendar = calendar
        if let plan {
            self.plan = plan
        } else if let fileURL, let data = try? Data(contentsOf: fileURL),
                  let saved = try? JSONDecoder().decode(Plan.self, from: data) {
            self.plan = saved
        } else {
            self.plan = Plan()
        }
    }

    /// `plan.json` in Application Support.
    static var defaultFileURL: URL {
        AppFiles.directory.appendingPathComponent("plan.json")
    }

    // MARK: Changing the plan

    /// Changes the plan, then recomputes everything that depends on it.
    @discardableResult
    func update(reason: Reason, now: Date = Date(), _ body: (inout Plan) -> Void) -> Outcome {
        body(&plan)
        return recompute(reason: reason, now: now)
    }

    /// Replaces the plan and the space together, then recomputes once.
    @discardableResult
    func replace(plan: Plan, space: SpaceModel, reason: Reason, now: Date = Date()) -> Outcome {
        self.plan = plan
        self.space = space
        return recompute(reason: reason, now: now)
    }

    /// Swaps the 3D space, after a scan, a rescan or "Fix your model".
    @discardableResult
    func setSpace(_ space: SpaceModel, now: Date = Date()) -> Outcome {
        self.space = space
        return recompute(reason: .spaceChanged, now: now)
    }

    /// "Move it" on the learning card: only the anchor time changes.
    @discardableResult
    func moveReminder(to suggestion: LearnedSuggestion, now: Date = Date()) -> Outcome {
        update(reason: .learnedTimeMoved, now: now) { plan in
            guard var anchor = plan.scheduleAnchor else { return }
            switch suggestion.days {
            case .everyDay, .weekdays: anchor.usualTime = suggestion.suggestedUsualTime
            case .weekends: anchor.weekendTime = suggestion.suggestedUsualTime
            }
            anchor.confidence = .learned
            anchor.lastSuggestionAt = now
            plan.scheduleAnchor = anchor
        }
    }

    /// "Keep 8:00" on the learning card: no suggestion again for two weeks.
    func keepReminder(now: Date = Date()) {
        plan.scheduleAnchor?.lastSuggestionAt = now
        plan.scheduleAnchor?.lastKeptAt = now
        save()
        log?.record("learning_kept")
    }

    // MARK: Recompute

    /// Recomputes both anchors, the spot suggestion and the schedule; writes
    /// `DoseState`; reschedules notifications; and logs the reason.
    @discardableResult
    func recompute(reason: Reason, now: Date = Date()) -> Outcome {
        var outcome = Outcome()

        // Pins follow their activity and their furniture.
        let before = plan.pins.count
        let activities = Set(plan.routine.map(\.id))
        let furniture = Set(space.objects.map(\.id))
        plan.pins.removeAll { !activities.contains($0.activityId) || !furniture.contains($0.objectId) }
        outcome.removedPins = before - plan.pins.count

        // A saved spot stays unless its surface is gone or can't hold a bottle.
        if let spot = plan.bottleSpot {
            let object = space.object(spot.objectId)
            if object == nil || object?.isBottleSafe == false {
                plan.bottleSpot = nil
                outcome.spotInvalidated = true
            }
        }

        // Where.
        outcome.suggestion = SpotEngine.suggestSpot(
            routine: plan.routine, pins: plan.pins, space: space,
            saved: plan.bottleSpot, timeOfDay: plan.timeOfDay
        )

        // When.
        let timeAnchor = ScheduleEngine.timeAnchor(plan.routine)
        if let timeAnchor {
            outcome.anchors = RoutineAnchors(
                timeAnchorId: timeAnchor.activityId, relation: timeAnchor.relation,
                spotAnchorId: outcome.suggestion?.spotAnchorActivityId
            )
        }
        outcome.needsTimeQuestion = ScheduleEngine.needsTimeQuestion(
            routine: plan.routine, anchor: plan.scheduleAnchor
        )

        // Until the time question is answered again, the old time stands.
        if let anchor = plan.scheduleAnchor {
            if reason.keepsOpenWindow, let open = dose.state.schedule, open.contains(now) {
                outcome.schedule = open
            } else {
                let quiet = QuietHours(dose.state.settings)
                var next = ScheduleEngine.nextWindow(
                    now: now, anchor: anchor, settings: plan.reminder,
                    quiet: quiet, timeOfDay: plan.timeOfDay, calendar: calendar
                )
                // One window per dose day: when today's has already closed, a
                // later anchor time doesn't open a second one the same day.
                if let previous = dose.state.schedule, previous.closes <= now,
                   previous.doseDay == next.doseDay, previous != next {
                    next = ScheduleEngine.window(
                        after: next, anchor: anchor, settings: plan.reminder,
                        quiet: quiet, timeOfDay: plan.timeOfDay, calendar: calendar
                    )
                }
                outcome.schedule = next
            }
        }

        // Home, the Live Activity and notifications read all of this from DoseState.
        let object = outcome.suggestion.flatMap { space.object($0.objectId) }
        dose.applyPlan(
            schedule: outcome.schedule,
            anchorName: plan.entry(timeAnchor?.activityId)?.name,
            spotName: object?.titleName,
            roomName: object.flatMap { space.room($0.roomId)?.name }
        )
        scheduler.reschedule(for: outcome.schedule, plan: plan)
        save()

        log?.record("recompute", [
            "reason": reason.rawValue,
            "needsTimeQuestion": String(outcome.needsTimeQuestion),
            "spotInvalidated": String(outcome.spotInvalidated),
            "spot": outcome.suggestion?.objectId ?? "none",
        ])
        lastOutcome = outcome
        return outcome
    }

    private func save() {
        guard let fileURL, let data = try? JSONEncoder().encode(plan) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
