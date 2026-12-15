import Foundation

/// The new onboarding's rules: Add a medication, Your reason, Your space and
/// Your routine. Views call these; they hold no logic of their own.
extension OnboardingModel {
    // MARK: Flow

    /// The primary button on a new onboarding screen.
    func advanceSetup() {
        let route = currentRoute
        if isEditingFromReview, route != .medicationReview {
            // Opened from "Edit" on the review screen: go back there.
            isEditingFromReview = false
            if path.last == route { path.removeLast() }
            return
        }
        switch route {
        case .labelScan:
            path.removeAll { $0 == .labelScan }
        case .routineList:
            commitSetup()
            push(.roomSpot)
        case .roomSpot:
            saveRoomSpot()
            push(.addCap)
        default:
            if let next = nextSetupRoute(after: route) {
                push(next)
            } else if let next = route.planned?.next {
                push(next)
            }
        }
    }

    /// The next step, passing over any the label or the catalog already answered.
    func nextSetupRoute(after route: Route) -> Route? {
        // Typing the name and the scanner are branches of the scan intro.
        let route: Route = route == .addMedication || route == .labelScan || route == .scanCheck ? .scanIntro : route
        guard var index = Route.setupFlow.firstIndex(of: route) else { return nil }
        while index + 1 < Route.setupFlow.count {
            index += 1
            let next = Route.setupFlow[index]
            if next == .medicationType, setup.medication.form != nil { continue }
            if next == .medicationStrength, setup.medication.strengthMg != nil { continue }
            return next
        }
        return nil
    }

    /// The end of the short onboarding: anything not asked gets a gentle
    /// default (today as the start, the routine's usual time as a guess the
    /// cap will correct, a room from the routine), then Home.
    func finishSetup() {
        if setup.treatmentStartDate == nil { setup.treatmentStartDate = Calendar.current.startOfDay(for: Date()) }
        placeDefaultDoseIfNeeded()
        commitSetup()
        if setup.scheduleAnchor == nil, timeAnchor != nil {
            saveAnchor(usual: anchorPrefill, weekend: nil, unsure: true, source: "default")
        }
        saveSuggestedRoom()
    }

    /// Drags in the routine list. The dose belongs to the step above it: a
    /// step takes its dose along when it moves, and the dose never goes first.
    func moveRoutineEntry(from source: Int, to destination: Int) {
        var routine = setup.routine
        guard routine.indices.contains(source), source != destination else { return }
        let entry = routine[source]
        let carriesDose = !entry.isDose && routine.indices.contains(source + 1) && routine[source + 1].isDose
        var moving = [routine.remove(at: source)]
        var target = destination
        if carriesDose {
            moving.append(routine.remove(at: source))
            if target > source { target -= 1 }
        }
        routine.insert(contentsOf: moving, at: min(max(target, 0), routine.count))
        if routine.first?.isDose == true, routine.count > 1 { routine.swapAt(0, 1) }
        setup.routine = routine
        if ScheduleEngine.needsTimeQuestion(routine: setup.routine, anchor: setup.scheduleAnchor) {
            setup.scheduleAnchor = nil
        }
        log.record(entry.isDose ? "dose_placed" : "routine_reordered", ["name": entry.name, "to": String(destination)])
    }

    /// Moves a step in the routine list. The medication stays inside the
    /// step it was in, so it moves with it.
    func moveStep(from source: Int, to destination: Int) {
        var activities = setup.activities
        guard activities.indices.contains(source), source != destination else { return }
        let dose = setup.routine.first(where: \.isDose)
        let holderId = setup.dosePosition.flatMap { $0 > 0 ? activities[$0 - 1].id : nil }
        let entry = activities.remove(at: source)
        activities.insert(entry, at: min(max(destination, 0), activities.count))
        if let dose {
            let index = holderId.flatMap { id in activities.firstIndex { $0.id == id } }.map { $0 + 1 }
            activities.insert(dose, at: index ?? min(1, activities.count))
        }
        setup.routine = activities
        if ScheduleEngine.needsTimeQuestion(routine: setup.routine, anchor: setup.scheduleAnchor) {
            setup.scheduleAnchor = nil
        }
        log.record("routine_reordered", ["name": entry.name, "to": String(destination)])
    }

    /// The routine list shows the dose as a row to drag. It starts after the
    /// first thing they do.
    /// Readies "Add your routine": an example day if there are no steps, and
    /// the pill in its tray until the person drags it into a step. A pill
    /// saved before the first step goes back to the tray, since the list
    /// shows it inside the step it follows.
    func ensureDoseInRoutine() {
        if setup.activities.isEmpty { seedExampleRoutine() }
        if setup.dosePosition == 0 { unplaceDose() }
    }

    /// Back to the tray: the dose leaves the routine.
    func unplaceDose() {
        guard setup.routine.contains(where: \.isDose) else { return }
        setup.routine.removeAll { $0.isDose }
        log.record("dose_unplaced", [:])
    }

    /// The routine was skipped: the example day, with the pill after the
    /// step it usually goes with (coffee in the morning, dinner at night),
    /// so the reminder time still has something to follow.
    func placeDefaultDoseIfNeeded() {
        if setup.activities.isEmpty { seedExampleRoutine() }
        guard setup.dosePosition == nil || setup.dosePosition == 0 else { return }
        let names = setup.activities.map { $0.name.lowercased() }
        let after = names.firstIndex(of: "coffee") ?? names.firstIndex(of: "dinner") ?? 0
        placeDose(at: after + 1)
    }

    /// "Start from an example day": a short, ordinary routine for the person
    /// to edit. The pill waits in its tray: they choose where it goes.
    func seedExampleRoutine() {
        let time = setup.timeOfDay ?? .morning
        let space = setup.spaceType ?? .apartment
        let names: [String] = switch time {
        case .morning: ["Wake up", "Brush teeth", "Coffee", "Breakfast"]
        case .night: ["Dinner", "Wind down", "Brush teeth", "Go to bed"]
        }
        setup.routine = names.map {
            RoutineEntry.activity($0, in: RoutinePresets.defaultRoomId(for: $0, in: space) ?? "bedroom")
        }
        log.record("routine_example_seeded", ["time": time.rawValue])
    }

    /// "Edit" on a review card: open that step, and come back after "Next".
    func editFromReview(_ route: Route) {
        isEditingFromReview = true
        push(route)
    }

    // MARK: Medication

    /// M2: a row in the matches list.
    func selectMedication(_ medication: CatalogMedication) {
        if setup.medication.catalogId != medication.id {
            setup.medication.catalogId = medication.id
            setup.medication.form = nil
            setup.medication.strengthMg = nil
            setup.labelFields = []
        }
        setup.medication.source = .typed
        // One form only: it is already the answer.
        if medication.forms.count == 1 { setup.medication.form = medication.forms[0] }
        if setup.treatmentStartDate == nil { setup.treatmentStartDate = Calendar.current.startOfDay(for: Date()) }
        log.record("medication_selected", ["medication": medication.id, "source": "typed"])
        if currentRoute == .addMedication, let next = nextSetupRoute(after: .addMedication) { push(next) }
    }

    func selectForm(_ form: MedicationForm) {
        guard setup.medication.form != form else { return }
        setup.medication.form = form
        // Strengths differ by form, so an old one may not exist any more.
        if let strength = setup.medication.strengthMg,
           setup.medication.catalog?.strengths[form]?.contains(strength) == false {
            setup.medication.strengthMg = nil
        }
        setup.labelFields.remove(.form)
    }

    func selectStrength(_ mg: Double) {
        setup.medication.strengthMg = mg
        setup.labelFields.remove(.strength)
    }

    func setPillsPerDose(_ count: Int) {
        setup.medication.pillsPerDose = min(max(count, 1), 4)
    }

    func selectTimeOfDay(_ time: DoseTimeOfDay) {
        guard setup.timeOfDay != time else { return }
        setup.timeOfDay = time
        // Presets belong to a time of day; an untouched routine starts over.
        if setup.routine.allSatisfy({ RoutinePresets.names(for: time == .morning ? .night : .morning).contains($0.name) }) {
            setup.routine = []
        }
    }

    func setStartDate(_ date: Date) {
        setup.treatmentStartDate = min(date, Date())
    }

    func setBottleCount(_ count: Int) {
        setup.bottleCount = min(max(count, 1), 180)
        setup.labelFields.remove(.quantity)
    }

    func setWatch(_ item: MedicationDraft.WatchItem, _ isOn: Bool) {
        if isOn { setup.medication.watchFor.insert(item) } else { setup.medication.watchFor.remove(item) }
    }

    /// A search that matched nothing: "SmartCap works with SSRIs for now."
    func noteUnsupportedSearch(_ query: String) {
        log.record("not_an_ssri", ["query": query])
    }

    // MARK: Label scan

    /// "Use this" on a scanned label: fill in what it said, and skip ahead to
    /// the first step it couldn't answer.
    func useLabel(_ match: LabelMatch) {
        var draft = setup.medication
        var fields: Set<SetupState.LabelField> = [.medication]
        draft.catalogId = match.medication.id
        draft.source = .label
        draft.form = match.form
        if match.form != nil { fields.insert(.form) }
        draft.strengthMg = match.strengthMg
        if match.strengthMg != nil { fields.insert(.strength) }
        setup.medication = draft
        if let quantity = match.quantity, quantity > 0 {
            setup.bottleCount = min(quantity, 180)
            fields.insert(.quantity)
        }
        setup.labelFields = fields
        if setup.treatmentStartDate == nil { setup.treatmentStartDate = Calendar.current.startOfDay(for: Date()) }
        log.record("medication_selected", ["medication": match.medication.id, "source": "label"])

        var trail: [Route] = [.scanIntro]
        if draft.form == nil {
            trail.append(.medicationType)
        } else if draft.strengthMg == nil {
            trail += [.medicationType, .medicationStrength]
        } else {
            trail.append(.medicationReview)
        }
        path = trail
    }

    // MARK: Reason and space

    func setReason(_ text: String?) {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        setup.reason = trimmed.isEmpty ? nil : String(trimmed.prefix(SetupState.reasonLimit))
    }

    func selectSpaceType(_ type: SpaceType) {
        let changedKind = setup.spaceType?.choice != type.choice
        setup.spaceType = type
        guard changedKind else { return }
        // Rooms differ by space type: move each activity to its usual room there.
        let rooms = Set(setup.rooms.map(\.id))
        for index in setup.routine.indices where !rooms.contains(setup.routine[index].roomId) {
            let name = setup.routine[index].name
            setup.routine[index].roomId = RoutinePresets.defaultRoomId(for: name, in: type)
                ?? type.rooms.first?.id ?? ""
        }
    }

    // MARK: Routine

    /// The room the form preselects for an activity name.
    func suggestedRoomId(for activity: String) -> String? {
        RoutinePresets.defaultRoomId(for: activity.trimmingCharacters(in: .whitespaces), in: setup.spaceType ?? .apartment)
    }

    /// Adds a room the person named with "Other room", and returns its id.
    func addCustomRoom(named name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = setup.rooms.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return existing.id
        }
        let room = SpaceRoom(id: "custom-\(UUID().uuidString)", name: trimmed)
        setup.customRooms.append(room)
        return room.id
    }

    /// "Continue" in the Add a routine sheet. `editing` replaces an existing row.
    @discardableResult
    func saveActivity(name: String, roomId: String, editing id: UUID? = nil) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !roomId.isEmpty else { return false }
        if let id, let index = setup.routine.firstIndex(where: { $0.id == id }) {
            setup.routine[index].name = trimmed
            setup.routine[index].roomId = roomId
            setup.routine[index].icon = ActivityIcon.symbol(for: trimmed)
            log.record("routine_edited", ["name": trimmed, "room": roomId])
            return true
        }
        guard setup.canAddActivity else { return false }
        setup.routine.append(.activity(trimmed, in: roomId))
        log.record("routine_added", ["name": trimmed, "room": roomId])
        return true
    }

    /// Removes a row and returns it with its position, for "Undo".
    func removeActivity(_ id: UUID) -> (entry: RoutineEntry, index: Int)? {
        guard let index = setup.routine.firstIndex(where: { $0.id == id }) else { return nil }
        let entry = setup.routine.remove(at: index)
        log.record("routine_removed", ["name": entry.name])
        return (entry, index)
    }

    func restoreActivity(_ entry: RoutineEntry, at index: Int) {
        guard setup.canAddActivity else { return }
        setup.routine.insert(entry, at: min(index, setup.routine.count))
    }

    /// Reorders the activities. Positions count activities only; the dose
    /// keeps its place by number, so its neighbour may change.
    func moveActivity(from source: Int, to destination: Int) {
        var activities = setup.activities
        guard activities.indices.contains(source), source != destination else { return }
        let dose = setup.routine.first { $0.isDose }
        let dosePosition = setup.dosePosition
        let entry = activities.remove(at: source)
        activities.insert(entry, at: min(max(destination, 0), activities.count))
        if let dose, let dosePosition {
            activities.insert(dose, at: min(dosePosition, activities.count))
        }
        setup.routine = activities
        log.record("routine_reordered", ["name": entry.name, "to": String(destination)])
    }

    // MARK: Handing over to the rest of the app

    /// The scan, the spot and Home still read the earlier onboarding's
    /// answers. Until their milestones, copy the new answers across.
    func commitSetup() {
        if let catalog = setup.medication.catalog {
            medication = Medication(
                id: catalog.id, name: catalog.name, brand: catalog.brand,
                strength: setup.medication.strengthText
            )
        }
        setPillCount(setup.bottleCount)
        if let time = setup.timeOfDay { doseTime = time == .morning ? .morning : .evening }

        let activities = setup.activities
        guard !activities.isEmpty else { return }
        // The same ids as the new routine, so pins made on either side line up.
        var items = activities.map {
            RoutineItem(id: $0.id, name: $0.name, room: Self.legacyRoom(for: $0.roomId), isDose: false)
        }
        let doseId = setup.routine.first { $0.isDose }?.id ?? UUID()
        // Until the dose is placed, it sits before the last activity.
        items.insert(
            RoutineItem(id: doseId, name: "Your dose", room: .other, isDose: true),
            at: min(setup.dosePosition ?? max(items.count - 1, 1), items.count)
        )
        routine = items
        isRoutineEdited = true
        (scanService as? FakeScanService)?.space = (setup.spaceType ?? .apartment).model(for: setup.routine)
    }

    /// The earlier model only knows four rooms.
    static func legacyRoom(for roomId: String) -> RoomKind {
        RoomKind(rawValue: roomId) ?? .other
    }

    // MARK: Testing

    /// The sample person (Part 1.5), in an apartment or a dorm.
    func prefillSetup(dorm: Bool, now: Date = Date()) {
        var state = SetupState()
        state.medication = MedicationDraft(catalogId: "sertraline", form: .tablet, strengthMg: 50)
        state.bottleCount = 30
        state.treatmentStartDate = Calendar.current.date(byAdding: .day, value: -21, to: now)
        if dorm {
            state.timeOfDay = .night
            state.spaceType = .dorm
            state.routine = [
                .activity("Dinner", in: "kitchenette"),
                .activity("Wind down", in: "dormRoom"),
                .activity("Brush teeth", in: "bathroom"),
                .activity("Go to bed", in: "dormRoom"),
            ]
        } else {
            state.timeOfDay = .morning
            state.spaceType = .apartment
            state.routine = [
                .activity("Wake up", in: "bedroom"),
                .activity("Brush teeth", in: "bathroom"),
                .activity("Coffee", in: "kitchen"),
                .activity("Breakfast", in: "kitchen"),
            ]
        }
        setup = state
        log.record("debug_prefill", ["profile": dorm ? "dorm" : "apartment"])
    }

    /// Sets the start date so each treatment phase can be seen downstream.
    func setStartDate(daysAgo: Int, now: Date = Date()) {
        setup.treatmentStartDate = Calendar.current.date(byAdding: .day, value: -daysAgo, to: now)
    }
}

// MARK: Routine opt-in and the room spot

extension OnboardingModel {
    /// "Not now" on "Fit it into your day": the example routine stays as it
    /// is (the reminder time still comes from it) and setup moves to the cap.
    func skipRoutineSetup() {
        placeDefaultDoseIfNeeded()
        commitSetup()
        log.record("routine_optin", ["choice": "no"])
        push(.addCap)
    }

    /// "Next" on "Where to keep it": the recommended spot becomes the bottle's.
    func saveRoomSpot() {
        let suggestion = roomRecommendation
        suggestedRoom = suggestion.room
        setup.bottleSpotNote = nil
        applyBottleSpot()
        log.record("room_spot_shown", ["room": suggestion.room.rawValue])
    }

    /// "I keep it somewhere else": their own words replace the recommendation.
    func saveBottleSpotNote(_ note: String) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        setup.bottleSpotNote = trimmed
        applyBottleSpot()
        log.record("bottle_spot_note", [:])
        push(.addCap)
    }

    /// What Find my bottle and reminders call the bottle's spot: the
    /// person's note, else the recommended surface in its room.
    func applyBottleSpot() {
        if let note = setup.bottleSpotNote {
            dose.setSpot(name: note, room: "")
        } else if let room = suggestedRoom {
            let surface = GenericRoom.forKind(room).surface(named: setup.bottleSurface).name
            dose.setSpot(name: surface.prefix(1).uppercased() + surface.dropFirst(), room: room.name)
        }
    }
}
