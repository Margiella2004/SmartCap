import Foundation

/// The stages after a room's scan: confirm, pin the routine in AR, place the
/// dose (Part 6, H3b–H3e). The 3D lives in `ARSceneController`; the rules live here.
extension OnboardingModel {
    // MARK: Room scanned (H3b)

    /// A room's script ran to the end.
    func roomScriptFinished(_ room: RoomKind) {
        scanStage = .confirm(room)
    }

    /// "Looks right".
    func confirmRoom() {
        guard case .confirm(let room) = scanStage else { return }
        if !confirmedRooms.contains(room) { confirmedRooms.append(room) }
        log.record("scan_room_confirmed", ["room": room.rawValue])
        if !arActivities(in: room.rawValue).isEmpty {
            beginARRoutine(in: room)
        } else if shouldShowDoseGhost(in: room.rawValue) {
            beginARDose(in: room)
        } else {
            completeRoomStages()
        }
    }

    /// Every stage of the room is done: on to the next room, or finish.
    func completeRoomStages() {
        scanStage = .scanning
        ar = ARPlacementState()
        if scan.isFinished {
            finishScan()
        }
    }

    // MARK: Place your routine (H3c)

    func arActivities(in roomId: String) -> [RoutineEntry] {
        setup.routine.filter { !$0.isDose && $0.roomId == roomId }
    }

    func beginARRoutine(in room: RoomKind) {
        let activities = arActivities(in: room.rawValue)
        var state = ARPlacementState()
        state.roomId = room.rawValue
        state.activityIds = activities.map(\.id)
        // Fake AR has no surfaces to find: the reticle is always on one.
        state.surfaceFound = usesFakeAR
        ar = state
        scanStage = .arRoutine(room)
        log.record("ar_routine_started", ["room": room.rawValue, "activities": String(activities.count)])
    }

    /// The Simulator, or the debug toggle: no ARKit, a still backdrop instead.
    var usesFakeAR: Bool {
        debug.fakeAR || !ARSupport.isAvailable
    }

    func arEntry(_ id: UUID?) -> RoutineEntry? {
        guard let id else { return nil }
        return setup.routine.first { $0.id == id }
    }

    /// Swiping the carousel.
    func arSelect(_ index: Int) {
        guard ar.activityIds.indices.contains(index), index != ar.index, ar.strip == nil else { return }
        ar.index = index
        Haptics.play(.snap)
    }

    /// The bottle-safe surfaces of a room, the activity's default first.
    func furnitureOptions(in roomId: String, for activity: RoutineEntry?) -> (options: [String], preferred: String?) {
        let space = planSpace
        let objects = space.objects(in: roomId).filter(\.isBottleSafe)
        let preferred = activity.flatMap { SpotDefaults.object(for: $0, in: space) }
            .flatMap { object in objects.contains(object) ? object.id : nil }
        return (objects.map(\.id), debug.noFurnitureDetected ? nil : preferred ?? objects.first?.id)
    }

    /// The ✓ button: a pin drops at the reticle, then the furniture strip asks which surface it is.
    func arConfirmPin() {
        guard case .arRoutine = scanStage, ar.strip == nil, ar.surfaceFound,
              let activity = arEntry(ar.currentActivityId) else { return }
        Haptics.play(.drop)
        ar.pinTick += 1
        let furniture = furnitureOptions(in: ar.roomId, for: activity)
        guard let preferred = furniture.preferred ?? furniture.options.first else {
            // Nowhere in this room could hold a bottle: the pin stands alone.
            log.record("ar_pin", ["activity": activity.name, "object": "none"])
            advanceAfterPin(activity.id)
            return
        }
        if debug.askWhichFurniture == .never || furniture.options.count == 1 {
            savePin(activity.id, objectId: preferred, source: .arAutoAccepted)
            advanceAfterPin(activity.id)
        } else {
            ar.strip = FurnitureStrip(
                activityId: activity.id, options: furniture.options, selected: preferred,
                autoAccepts: debug.askWhichFurniture == .autoAccept && furniture.preferred != nil
            )
        }
    }

    /// A capsule in the furniture strip.
    func arChooseFurniture(_ objectId: String) {
        guard var strip = ar.strip, strip.options.contains(objectId) else { return }
        strip.selected = objectId
        strip.touched = true
        ar.strip = strip
        Haptics.play(.snap)
    }

    /// The strip closes: by itself after 2.5 seconds, or with "Done".
    func arAcceptFurniture(automatically: Bool) {
        guard let strip = ar.strip else { return }
        ar.strip = nil
        if let activityId = strip.activityId {
            savePin(activityId, objectId: strip.selected, source: automatically && !strip.touched ? .arAutoAccepted : .ar)
            advanceAfterPin(activityId)
        } else {
            // The bottle was moved and set down: this is the surface it is on.
            ar.doseMoved = ar.doseObjectId != strip.selected
            ar.doseObjectId = strip.selected
            ar.dose = .ghost
        }
    }

    private func savePin(_ activityId: UUID, objectId: String, source: ActivityPin.Source) {
        pins[activityId] = objectId
        pinSources[activityId] = source
        log.record("ar_pin", [
            "activity": arEntry(activityId)?.name ?? "", "object": objectId, "source": source.rawValue,
        ])
        planChanged(.pins)
    }

    private func advanceAfterPin(_ activityId: UUID) {
        if !ar.placed.contains(activityId) { ar.placed.append(activityId) }
        if let next = ar.activityIds.firstIndex(where: { !ar.placed.contains($0) }) {
            ar.index = next
        } else {
            arRoomFinished()
        }
    }

    /// The last activity of the room is pinned.
    private func arRoomFinished() {
        guard let room = scanStage.room else { return }
        log.record("ar_routine_done", ["room": room.rawValue, "pins": String(ar.placed.count)])
        if shouldShowDoseGhost(in: room.rawValue) {
            beginARDose(in: room)
        } else {
            completeRoomStages()
        }
    }

    /// The X: "Skip placing your routine here?" Skips the ghost too.
    func arCancelRoom() {
        log.record("ar_routine_skipped", ["room": ar.roomId])
        completeRoomStages()
    }

    // MARK: Editing while placing

    /// Fixes the current activity's name or room.
    func arEditCurrent(name: String, roomId: String) {
        guard let id = ar.currentActivityId else { return }
        saveActivity(name: name, roomId: roomId, editing: id)
        if roomId != ar.roomId {
            // It belongs to another room now: it leaves this one's list.
            ar.activityIds.removeAll { $0 == id }
            ar.index = min(ar.index, max(ar.activityIds.count - 1, 0))
            if ar.activityIds.allSatisfy(ar.placed.contains) { arRoomFinished() }
        }
        routineEdited()
    }

    /// Puts another activity in the current one's place in this room.
    func arSwapIn(_ id: UUID) {
        guard let index = setup.routine.firstIndex(where: { $0.id == id }) else { return }
        setup.routine[index].roomId = ar.roomId
        if ar.activityIds.indices.contains(ar.index) {
            ar.activityIds[ar.index] = id
        } else {
            ar.activityIds.append(id)
        }
        log.record("ar_swap", ["activity": setup.routine[index].name])
        routineEdited()
    }

    /// Adds an activity to this room as an extra one to place.
    func arAdd(_ id: UUID) {
        guard let index = setup.routine.firstIndex(where: { $0.id == id }), !ar.activityIds.contains(id) else { return }
        setup.routine[index].roomId = ar.roomId
        ar.activityIds.append(id)
        log.record("ar_add", ["activity": setup.routine[index].name])
        routineEdited()
    }

    /// Adds a preset that isn't in the routine yet, in this room.
    func arAddPreset(_ name: String, swapping: Bool) {
        if swapping, let id = ar.currentActivityId {
            saveActivity(name: name, roomId: ar.roomId, editing: id)
        } else if saveActivity(name: name, roomId: ar.roomId), let added = setup.routine.last(where: { $0.name == name }) {
            ar.activityIds.append(added.id)
        }
        routineEdited()
    }

    // MARK: Your dose in AR (H3e)

    /// Only in the spot anchor's room, and only once.
    func shouldShowDoseGhost(in roomId: String) -> Bool {
        guard debug.arDoseGhost, chosenSpotID == nil, let suggestion = spotSuggestion else { return false }
        return suggestion.roomId == roomId
    }

    func beginARDose(in room: RoomKind) {
        var state = ar
        state.roomId = room.rawValue
        state.strip = nil
        state.dose = .intro
        state.doseObjectId = spotSuggestion?.objectId
        state.doseMoved = false
        state.surfaceFound = usesFakeAR || state.surfaceFound
        ar = state
        scanStage = .arDose(room)
    }

    /// After "One more thing" has shown: the ghost drops in.
    func arShowGhost() {
        guard ar.dose == .intro else { return }
        ar.dose = .ghost
        ar.ghostShownAt = Date()
        ar.pinTick += 1
        Haptics.play(.returnToTray)
        log.record("ar_ghost_shown", ["object": ar.doseObjectId ?? ""])
    }

    /// "Right after coffee · around 8:10"
    var doseCardLine: String {
        guard let anchor = timeAnchor else { return "" }
        let word = anchor.relation == .before ? "Right after" : "Right before"
        var line = "\(word) \(AnchorCopy.short(for: anchor.entry.name))"
        if let schedule = schedule() { line += " · around \(ScheduleEngine.displayText(schedule.expected))" }
        return line
    }

    /// The ghost's second line: the reason, or the note for a flagged surface.
    var ghostReason: String {
        if let object = planSpace.object(ar.doseObjectId ?? ""), let warning = object.warning {
            return warning.note
        }
        if ar.doseMoved, let object = planSpace.object(ar.doseObjectId ?? "") {
            return "On the \(object.displayName)"
        }
        guard let suggestion = spotSuggestion, let anchor = arEntry(suggestion.spotAnchorActivityId) else {
            return "Somewhere you'll see it"
        }
        return "Right where you \(AnchorCopy.plain(for: anchor.name))"
    }

    /// "Move": the ghost lifts and follows the reticle.
    func arMoveDose() {
        guard ar.dose == .ghost else { return }
        ar.dose = .moving
        Haptics.play(.lift)
    }

    /// "Drop it here": set down, then ask which surface this is.
    func arDropDose() {
        guard ar.dose == .moving, ar.surfaceFound, ar.surfaceIsTableHeight else { return }
        Haptics.play(.drop)
        ar.pinTick += 1
        let furniture = furnitureOptions(in: ar.roomId, for: arEntry(spotSuggestion?.spotAnchorActivityId))
        guard let preferred = ar.doseObjectId.flatMap({ furniture.options.contains($0) ? $0 : nil })
            ?? furniture.preferred ?? furniture.options.first else {
            ar.dose = .ghost
            return
        }
        ar.dose = .dropped
        ar.strip = FurnitureStrip(activityId: nil, options: furniture.options, selected: preferred, autoAccepts: false)
    }

    /// "Keep it here": the bottle's spot is saved.
    func arKeepDose() {
        guard ar.dose == .ghost, let objectId = ar.doseObjectId, let object = planSpace.object(objectId) else { return }
        chosenSpotID = objectId
        keptSuggestion = !ar.doseMoved
        bottleSpotSource = ar.doseMoved ? .arMoved : .arGhostAccepted
        bottleFlaggedOverride = !object.flags.isEmpty
        ar.dose = .kept
        Haptics.play(.success)
        let seconds = ar.ghostShownAt.map { Date().timeIntervalSince($0) } ?? 0
        log.record("ar_ghost_kept", [
            "object": objectId, "moved": String(ar.doseMoved),
            "flagged_override": String(bottleFlaggedOverride), "seconds": String(format: "%.1f", seconds),
        ])
        planChanged(.bottle)
        Task { @MainActor in
            do { try await Task.sleep(for: .seconds(0.9)) } catch { return }
            if self.ar.dose == .kept { self.ar.dose = .prompt }
        }
    }

    /// "It's there" or "Later" on "Put your bottle here now?".
    func arBottleThere(_ isThere: Bool) {
        bottlePlacedPhysically = isThere
        bottleReminderPending = !isThere
        log.record("bottle_placed_physically", ["there": String(isThere), "from": "ar"])
        planChanged(.bottle)
        completeRoomStages()
    }

    /// "Decide later": the 3D editor shows the suggestion instead.
    func arDecideLater() {
        let seconds = ar.ghostShownAt.map { Date().timeIntervalSince($0) } ?? 0
        log.record("ar_ghost_later", ["seconds": String(format: "%.1f", seconds)])
        completeRoomStages()
    }

    // MARK: Rooms list (H3d)

    func pinCount(in roomId: String) -> Int {
        pins.keys.filter { arEntry($0)?.roomId == roomId }.count
    }

    /// "Kitchen · 2 pins · your bottle"
    func roomSummary(_ room: Room) -> String {
        let count = pinCount(in: room.id)
        var text = "\(room.name) · \(count) \(count == 1 ? "pin" : "pins")"
        if let spot = chosenSpotID, planSpace.object(spot)?.roomId == room.id { text += " · your bottle" }
        return text
    }

    func removePin(for activityId: UUID) {
        pins[activityId] = nil
        pinSources[activityId] = nil
        log.record("pin_removed", ["activity": arEntry(activityId)?.name ?? ""])
        planChanged(.pins)
    }

    /// "Place routine again" for a room, from the rooms list.
    func placeRoutineAgain(in room: RoomKind) {
        isRoomsListPresented = false
        for entry in arActivities(in: room.rawValue) { pins[entry.id] = nil }
        beginARRoutine(in: room)
    }

    /// "Rescan this room" after the dose was kept there: its pins and the spot are cleared.
    func clearRoomPlacement(_ roomId: String) {
        for entry in arActivities(in: roomId) {
            pins[entry.id] = nil
            pinSources[entry.id] = nil
        }
        if let spot = chosenSpotID, planSpace.object(spot)?.roomId == roomId {
            chosenSpotID = nil
            bottleSpotSource = nil
            bottlePlacedPhysically = false
        }
        planChanged(.pins)
    }

    // MARK: Routine changes

    /// The routine was edited after onboarding's own screens: everything that
    /// hangs off it follows, and a new neighbour for the dose asks the time again.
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
