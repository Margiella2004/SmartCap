import Foundation

/// The 3D editor after the scan (Part 7): the suggested spot, saving,
/// "Put it there now", and "Fix your model".
extension OnboardingModel {
    /// Tapping the suggestion: the bottle goes straight onto it.
    func useSuggestedSpot() {
        guard let suggestion = spotSuggestion else { return }
        chosenSpotID = suggestion.objectId
        keptSuggestion = true
        bottleSpotSource = .editorGhost
        placementTips.hasPlacedBottle = true
        Haptics.play(.drop)
        log.record("bottle_moved", ["object": suggestion.objectId, "suggested": "true", "ghost": "true"])
    }

    /// The suggested surface's name, while no spot is saved.
    var suggestedSpotName: String? {
        guard chosenSpotID == nil, let id = spotSuggestion?.objectId else { return nil }
        return planSpace.object(id)?.displayName
    }

    /// The bottle sits on a surface that belongs to a different activity than
    /// the one next to the dose: "Take your dose after waking up instead?"
    var reorderSuggestion: RoutineEntry? {
        guard let spot = chosenSpotID, let anchor = timeAnchorEntry else { return nil }
        let here = setup.activities.filter { pins[$0.id] == spot }
        guard !here.isEmpty, !here.contains(where: { $0.id == anchor.id }) else { return nil }
        return here.first
    }

    /// "two steps before your dose"
    func routineDistanceText(for entry: RoutineEntry) -> String? {
        guard let dose = setup.routine.firstIndex(where: { $0.isDose }),
              let index = setup.routine.firstIndex(where: { $0.id == entry.id }) else { return nil }
        let steps = abs(dose - index)
        let words = ["", "one step", "two steps", "three steps", "four steps", "five steps"]
        guard steps > 0, steps < words.count else { return nil }
        return "\(words[steps]) \(index < dose ? "before" : "after") your dose"
    }

    /// The reorder link: the dose moves next to that activity, and the routine
    /// editor opens so the change can be confirmed or undone.
    func takeDoseAfter(_ entry: RoutineEntry) {
        guard let index = setup.activities.firstIndex(where: { $0.id == entry.id }) else { return }
        log.record("reorder_suggestion_taken", ["after": entry.name])
        placeDose(at: index + 1)
        isRoutineEditorPresented = true
        routineEdited()
    }

    // MARK: Put it there now

    /// "It's there" or "Later".
    func bottleIsThere(_ isThere: Bool) {
        bottlePlacedPhysically = isThere
        bottleReminderPending = !isThere
        log.record("bottle_placed_physically", ["there": String(isThere), "from": "editor"])
        planChanged(.bottle)
        if !isOnboardingComplete { finishOnboarding() }
    }

    // MARK: Fix your model

    /// Whether a bottle could sit on something of this kind.
    static func isBottleSafe(_ kind: ObjectKind) -> Bool {
        kind == .table || kind == .storage
    }

    func setObjectKind(_ kind: ObjectKind, for objectId: String) {
        ensureSpace()
        guard var space, let index = space.objects.firstIndex(where: { $0.id == objectId }) else { return }
        space.objects[index].kind = kind
        space.objects[index].isBottleSafe = Self.isBottleSafe(kind)
        log.record("model_fixed", ["object": objectId, "kind": kind.rawValue])
        applyFixedSpace(space)
    }

    func removeObject(_ objectId: String) {
        ensureSpace()
        guard var space else { return }
        space.objects.removeAll { $0.id == objectId }
        log.record("model_fixed", ["object": objectId, "kind": "removed"])
        applyFixedSpace(space)
    }

    private func applyFixedSpace(_ fixed: SpaceModel) {
        space = fixed
        // Pins follow their furniture: dropped when it is gone, moved to the
        // nearest safe surface in the room when it can't hold a bottle any more.
        for (activityId, objectId) in pins {
            guard let object = fixed.object(objectId) else {
                pins[activityId] = nil
                continue
            }
            if !object.isBottleSafe, pinSources[activityId] != nil {
                let safe = fixed.objects(in: object.roomId).filter(\.isBottleSafe)
                let nearest = safe.min {
                    hypot($0.position.x - object.position.x, $0.position.z - object.position.z)
                        < hypot($1.position.x - object.position.x, $1.position.z - object.position.z)
                }
                pins[activityId] = nearest?.id
            }
        }
        let hadSpot = chosenSpotID != nil
        if let spot = chosenSpotID, fixed.object(spot)?.isBottleSafe != true {
            chosenSpotID = nil
            bottlePlacedPhysically = false
        }
        spaceRevision += 1
        planChanged(.space)
        if hadSpot, chosenSpotID == nil { spotChangedPrompt = true }
    }
}

extension ObjectKind: CaseIterable {
    static let allCases: [ObjectKind] = [
        .table, .storage, .bed, .sofa, .chair, .sink, .toilet, .bathtub,
        .stove, .oven, .refrigerator, .dishwasher, .television,
    ]

    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

extension OnboardingModel {
    /// The skip path's words (Part 6, G), built from the spot anchor.
    var roomSuggestionCopy: (title: String, body: String)? {
        guard setup.dosePosition != nil, let suggestion = spotSuggestion,
              let object = planSpace.object(suggestion.objectId),
              let room = planSpace.room(suggestion.roomId) else { return nil }
        let time = setup.timeOfDay ?? .morning
        let roomPhrase = setup.spaceType?.choice == .dorm && room.id == "dormRoom"
            ? "your dorm room" : "the \(room.name.lowercased())"
        let title = "Keep it in \(roomPhrase), on the \(object.displayName)"
        let spotAnchor = setup.routine.first { $0.id == suggestion.spotAnchorActivityId }
        guard let anchor = timeAnchor else { return (title, "Somewhere you'll see it every \(time.noun).") }
        let side = anchor.relation == .before ? "right after" : "right before"
        if let spotAnchor, spotAnchor.id != anchor.entry.id {
            // The two anchors differ: say both.
            return (title, "On the \(object.displayName), \(side) you \(AnchorCopy.plain(for: anchor.entry.name)).")
        }
        let when = anchor.relation == .before ? "right before your dose" : "right after your dose"
        return (title, "Near where you \(AnchorCopy.plain(for: anchor.entry.name)), \(when). Somewhere you'll see it every \(time.noun).")
    }
}

extension OnboardingModel {
    /// The routine changed in the editor: save it, re-plan, and ask about the
    /// time again if the dose's anchor needs one.
    func routineEdited() {
        let needsQuestion = ScheduleEngine.needsTimeQuestion(routine: setup.routine, anchor: setup.scheduleAnchor)
        commitSetup()
        planChanged(.routine)
        // The saved spot stays, but it may no longer be near the dose.
        if isOnboardingComplete, let spot = chosenSpotID, let suggestion = spotSuggestion {
            setup.spotNeedsCheck = suggestion.objectId != spot ? true : nil
            saveProgress()
        }
        if needsQuestion, setup.dosePosition != nil {
            Task { @MainActor in
                do { try await Task.sleep(for: .seconds(0.3)) } catch { return }
                self.isAnchorQuestionPresented = true
            }
        }
    }
}
