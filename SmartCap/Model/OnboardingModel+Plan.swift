import Foundation

/// Keeps the routine, the anchor time, the pins and the bottle's spot in
/// agreement, through `RoutineCoordinator` (Part 8.5).
extension OnboardingModel {
    enum PlanChange: String, Sendable {
        case launch, onboarding, routine, timeOfDay, anchorTime, reminder, pins, bottle, space, timeZone

        var reason: RoutineCoordinator.Reason {
            switch self {
            case .launch: .launch
            case .onboarding: .onboarding
            case .routine: .routineChanged
            case .timeOfDay: .timeOfDayChanged
            case .anchorTime: .anchorTimeChanged
            case .reminder: .reminderSettingsChanged
            case .pins: .pinsChanged
            case .bottle: .bottleMoved
            case .space: .spaceChanged
            case .timeZone: .timeZoneChanged
            }
        }
    }

    /// The 3D space everything is placed in: the scanned one, or the premade
    /// model for the kind of place the person lives in.
    var planSpace: SpaceModel {
        space ?? (setup.spaceType ?? .apartment).model(for: setup.routine)
    }

    /// Each pin, as the new data model sees it.
    var planPins: [ActivityPin] {
        let space = planSpace
        return pins.compactMap { activityId, objectId in
            guard let object = space.object(objectId) else { return nil }
            return ActivityPin(
                activityId: activityId, roomId: object.roomId, objectId: objectId,
                source: pinSources[activityId] ?? .editor,
                stale: setup.stalePinNote != nil
            )
        }
    }

    /// The new data model's view of everything the person has set up.
    var currentPlan: Plan {
        let space = planSpace
        var plan = Plan()
        plan.timeOfDay = setup.timeOfDay ?? .morning
        plan.routine = setup.routine
        plan.scheduleAnchor = setup.scheduleAnchor
        plan.reminder = reminder
        plan.pins = planPins
        if let id = chosenSpotID, let object = space.object(id) {
            plan.bottleSpot = BottleSpot(
                objectId: id, roomId: object.roomId,
                source: bottleSpotSource ?? (keptSuggestion == true ? .editorGhost : .editorDragged),
                spotAnchorActivityId: spotSuggestion?.spotAnchorActivityId,
                flaggedOverride: bottleFlaggedOverride,
                placedPhysically: bottlePlacedPhysically
            )
        }
        return plan
    }

    /// Call after anything in the plan changes. Everything that hangs off it
    /// is recomputed, written to `DoseState`, and the notifications follow.
    @discardableResult
    func planChanged(_ change: PlanChange, now: Date? = nil) -> RoutineCoordinator.Outcome {
        let now = now ?? ladderNow()
        let coordinator = self.coordinator ?? RoutineCoordinator(
            plan: currentPlan, space: planSpace, dose: dose, log: log, scheduler: notificationScheduler
        )
        self.coordinator = coordinator
        let outcome = coordinator.replace(plan: currentPlan, space: planSpace, reason: change.reason, now: now)
        planOutcome = outcome
        if outcome.spotInvalidated { chosenSpotID = nil }
        // The coordinator names a spot from the old space model; the one
        // chosen on "Where to keep it" wins.
        if setup.bottleSpotNote != nil || suggestedRoom != nil { applyBottleSpot() }
        if isOnboardingComplete {
            stashBottleState()
            saveProgress()
        }
        restartLadder()
        return outcome
    }

    /// The suggested surface for the bottle, from the routine order and the pins.
    var spotSuggestion: SpotSuggestion? {
        SpotEngine.suggestSpot(
            routine: setup.routine, pins: planPins, space: planSpace,
            saved: nil, timeOfDay: setup.timeOfDay ?? .morning
        )
    }
}
