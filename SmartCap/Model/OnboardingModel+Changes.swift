import Foundation

/// Changes made after setup that ripple through the plan (Part 8.5).
extension OnboardingModel {
    /// The fake home geofence. Swap in a `CLMonitor`-backed one for a real build.
    var locationService: LocationService { FakeLocationService(dose: dose) }

    // MARK: Morning ⇄ night

    /// "This changes your routine and reminder. Your bottle's spot stays."
    /// The routine starts again from that time of day's presets, the pins are
    /// kept but marked as old, and the routine editor opens.
    func changeTimeOfDay(to time: DoseTimeOfDay) {
        guard setup.timeOfDay != time else { return }
        let space = setup.spaceType ?? .apartment
        let names: [String] = time == .morning
            ? ["Wake up", "Brush teeth", "Coffee", "Breakfast"]
            : ["Dinner", "Wind down", "Brush teeth", "Go to bed"]
        var routine = names.map { name in
            RoutineEntry.activity(name, in: RoutinePresets.defaultRoomId(for: name, in: space) ?? space.rooms[0].id)
        }
        routine.insert(.dose(), at: 3)
        // Old pins stay on the map, marked "From your morning routine".
        setup.stalePinNote = "From your \(setup.timeOfDay?.noun ?? "earlier") routine"
        setup.timeOfDay = time
        setup.routine = routine
        setup.scheduleAnchor = nil
        log.record("time_of_day_changed", ["to": time.rawValue])
        commitSetup()
        planChanged(.timeOfDay)
        isRoutineEditorPresented = true
    }

    /// The person confirmed or re-placed the old pins.
    func confirmStalePins() {
        setup.stalePinNote = nil
        saveProgress()
    }

    // MARK: Rooms the routine uses that were never scanned

    /// Rooms with an activity but no scan: "Living room · not scanned".
    var unscannedRooms: [Room] {
        guard space != nil, !scanSkipped else { return [] }
        let template = (setup.spaceType ?? .apartment).model(for: setup.routine)
        let scanned = Set((scannedRooms + confirmedRooms).map(\.rawValue))
        var seen = Set<String>()
        return setup.activities.compactMap { entry in
            guard !scanned.contains(entry.roomId), seen.insert(entry.roomId).inserted else { return nil }
            return template.room(entry.roomId)
        }
    }

    /// "Scan this room": the scan and the AR placement, for that one room.
    func scanRoom(_ room: Room) {
        guard let kind = RoomKind(rawValue: room.id) else { return }
        isRoomsListPresented = false
        // The room joins the saved space from the premade model.
        if var current = space, current.room(room.id) == nil {
            let template = (setup.spaceType ?? .apartment).model(for: setup.routine)
            current.rooms.append(room)
            current.objects += template.objects(in: room.id)
            space = current
            (scanService as? FakeScanService)?.space = current
            spaceRevision += 1
        }
        log.record("scan_one_room", ["room": room.id])
        startScan(redoing: kind)
    }

    // MARK: Time zone

    /// The phone moved to another time zone: the next window follows; one that
    /// is already open is left alone.
    func timeZoneChanged() {
        coordinator?.calendar = .current
        planChanged(.timeZone)
    }

    /// Debug: "Time zone shift +3 h".
    func debugShiftTimeZone(hours: Int = 3) {
        var calendar = Calendar.current
        let seconds = TimeZone.current.secondsFromGMT() + hours * 3600
        calendar.timeZone = TimeZone(secondsFromGMT: seconds) ?? .current
        if coordinator == nil { planChanged(.launch) }
        coordinator?.calendar = calendar
        log.record("debug_time_zone", ["shift_hours": String(hours)])
        planChanged(.timeZone)
    }

    // MARK: Debug profiles (Part 13)

    enum Profile: String, CaseIterable, Identifiable {
        case seed, nightDorm, doseFirst, flaggedAnchor, house

        var id: String { rawValue }

        var label: String {
            switch self {
            case .seed: "Seed: morning, apartment"
            case .nightDorm: "Night + dorm"
            case .doseFirst: "Dose first"
            case .flaggedAnchor: "Flagged anchor"
            case .house: "House"
            }
        }
    }

    /// Loads a whole sample person: medication, routine, dose and anchor time.
    func loadProfile(_ profile: Profile, now: Date = Date()) {
        prefillSetup(dorm: profile == .nightDorm, now: now)
        pins = [:]
        pinSources = [:]
        chosenSpotID = nil
        space = nil
        switch profile {
        case .seed:
            placeDose(at: 3)
            saveAnchor(usual: ClockTime(8), weekend: nil, unsure: false, source: "debug")
        case .nightDorm:
            // Dinner → Wind down → Brush teeth → [dose] → Go to bed.
            placeDose(at: 3)
            saveAnchor(usual: ClockTime(22, 30), weekend: nil, unsure: false, source: "debug")
        case .doseFirst:
            setup.routine = [.activity("Wake up", in: "bedroom"), .activity("Coffee", in: "kitchen"),
                             .activity("Breakfast", in: "kitchen")]
            placeDose(at: 0)
            saveAnchor(usual: ClockTime(7), weekend: nil, unsure: false, source: "debug")
        case .flaggedAnchor:
            // The dose right after brushing teeth: the vanity is skipped for steam.
            setup.routine = [.activity("Wake up", in: "bedroom"), .activity("Brush teeth", in: "bathroom"),
                             .activity("Get dressed", in: "bedroom"), .activity("Coffee", in: "kitchen")]
            placeDose(at: 2)
            saveAnchor(usual: ClockTime(7, 15), weekend: nil, unsure: false, source: "debug")
        case .house:
            setup.spaceType = .house
            setup.routine = [.activity("Wake up", in: "bedroom"), .activity("Coffee", in: "kitchen"),
                             .activity("Check email", in: "office"), .activity("Leave for class/work", in: "entryway")]
            placeDose(at: 2)
            saveAnchor(usual: ClockTime(8), weekend: nil, unsure: false, source: "debug")
        }
        setup.trustedContact = TrustedContact(name: "Alex", phone: "555 0100")
        setup.prescriber = PrescriberContact(name: "Dr. Lee", contact: "555 0142")
        log.record("debug_profile", ["profile": profile.rawValue])
        if isOnboardingComplete {
            ensureSpace()
            planChanged(.routine)
        }
    }

    /// "Add a dose change today".
    func debugAddDoseChange(now: Date = Date()) {
        setup.lastDoseChangeDate = now
        setup.dismissedWeekCard = nil
        log.record("debug_dose_change")
        saveProgress()
    }

    /// "Show the learning card now".
    func debugShowLearningCard() {
        debugHome(.usedLearning)
    }

    /// "Reset today": the dose back to the start of its day; history kept.
    func resetToday() {
        dose.resetToday(at: ladderNow())
        dose.startNewDoseDay(at: ladderNow())
        milestoneToday = nil
        let calendar = Calendar.current
        moodEntries.removeAll { calendar.isDate($0.date, inSameDayAs: ladderNow()) }
        saveMoodFile()
        log.record("reset_today")
        planChanged(.launch)
    }
}
