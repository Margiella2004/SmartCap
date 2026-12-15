import SwiftUI
import Observation

/// One change to where an activity is pinned.
struct PinChange: Equatable, Sendable {
    var activityID: UUID
    var previous: String?
    var current: String?
}

struct DebugSettings: Equatable, Sendable {
    var capBehaviour: CapBehaviour = .success
    var hapticsEnabled = true
    /// Stretches every animation on Home and Settings to four times its length.
    var slowAnimations = false
    /// M1b returns "Sertraline 50 mg, Qty 30" after 2 seconds, without the camera.
    var fakeLabelScan = false
    /// The fake label scan finds nothing.
    var labelScanFails = false
    /// The fake scan reads the name but not the strength or the count.
    var labelScanPartial = false
    /// The next Walgreens order fails.
    var refillOrderFails = false
    /// What the fake cap does during pairing and the fit check.
    var capFlow = CapFlowDebug()
    /// Each minute of the reminder ladder takes this many times less: 1, 10 or 60.
    var ladderSpeed = 1
    /// Under 25: the youth safety line shows in the first weeks.
    /// Shows every screen as it looks with Reduce Motion on.
    var previewReduceMotion = false
}

/// The one-time tips on the 3D space. Each goes away for good once the person
/// has done the thing it describes.
struct PlacementTips: Equatable, Sendable {
    /// "Tap a room": cleared the first time a room is opened.
    var hasOpenedRoom = false
    /// "Tap a surface or drag the bottle": cleared the first time the bottle is put down.
    var hasPlacedBottle = false
}

/// Owns the whole onboarding flow: where the person is, what they've answered,
/// and the services behind it. Views read this and call its intents.
@MainActor
@Observable
final class OnboardingModel {
    // MARK: Navigation

    var path: [Route] = []
    /// A label scan that read only some details, shown on "Check your label".
    var partialLabel: LabelMatch?
    var isDebugMenuPresented = false
    /// Prototype only: a screen inside the tabs that the app map asked for.
    var appMapTarget: AppMapTarget?
    /// Bumped by the app map to rebuild the tabs from scratch, so nothing
    /// pushed for one screen stays underneath the next.
    var appMapResetCount = 0
    /// The shake card is up while this is set; each shake bumps it, which
    /// keeps the card up a little longer. See SupplyPeek.swift.
    var supplyPeekToken: Int?
    /// Prototype only: the last screen opened from the app map, shown as "You are here".
    var appMapLastOpened: String?
    /// Prototype only: the app map is photographing every screen; the
    /// controller button hides so it isn't in the pictures.
    var isCapturingScreens = false
    /// Prototype only: open the debug menu straight onto the app map.
    var showsAppMapOnOpen = false
    /// Set by `smartcap://dose`; Home scrolls to the dose module and clears it.
    var isDoseFocusRequested = false
    /// Set by `smartcap://checkin`; Home opens the mood check-in and clears it.
    var isCheckInRequested = false

    var currentRoute: Route { path.last ?? .welcome }

    // MARK: Sub-states of shared screens

    var pairingPhase: PairingPhase = .ready
    var pairingStatus: PairingStatus = .searching
    @ObservationIgnored private var pairingTask: Task<Void, Never>?
    /// Rooms captured so far in this session. Kept in memory only.
    var scannedRooms: [RoomKind] = []
    /// A room that has just been rescanned, so the 3D space can replay its build once.
    var rescannedRoomID: String?
    var placementTips = PlacementTips()
    var focusedRoomID: String?

    // MARK: Answers

    /// Today's dose, shared with the Live Activity through the App Group.
    let dose: DoseStore

    /// The new onboarding's answers: medication, start date, reason, space and routine.
    var setup = SetupState()
    /// Where the person is inside the pairing, screw-on and tutorial screens.
    var capSetup = CapSetupState()
    /// What `RoutineCoordinator` last worked out: both anchors, the spot, the schedule.
    var planOutcome = RoutineCoordinator.Outcome()
    /// The time question, as a sheet, after the dose's neighbour changed.
    var isAnchorQuestionPresented = false
    /// Every check-in, one per day. Never shown on the lock screen.
    var moodEntries: [MoodEntry] = []
    /// The check-in was closed without saving: Home says so once.
    var checkInSkipped = false
    /// The check-in to open: today's, or an earlier day's from the Journal.
    var checkInRequest: CheckInRequest?
    /// The refill sheet showing over Home, if any.
    var refillSheet: RefillSheet?
    /// The missed-dose or trusted-contact sheet showing over Home, if any.
    var contactSheet: ContactSheet?
    /// "Choose someone": the trusted-contact sign-up, full screen.
    var isContactSetupPresented = false
    /// "Connect your account" after picking a pharmacy that works with SmartCap.
    var connectingPharmacy: Pharmacy?
    /// The app map opens the connect flow already on "is connected".
    var pharmacyConnectStartsDone = false
    /// The refill setup (method, then pharmacy), opened from Home or Settings.
    var isRefillSetupPresented = false
    /// What "Find your pharmacy" searched near: an address, or "Current location".
    var pharmacySearchArea = "Current location"
    /// Debug: the tier the next confirm screen is forced to.
    var forcedTier: SupportTier?
    /// Debug: the week whose "This week" card is shown, whatever the date.
    var forcedWeek: Int?
    /// The milestone to show on today's taken card.
    var milestoneToday: Milestone?
    /// Debug: the cap noticed the bottle was moved (Part 8.5).
    var bottleMovedDetected = false
    /// Bumped when "Fix your model" changes the space, so the 3D scene rebuilds.
    var spaceRevision = 0
    /// "Your spot changed. Pick a new one?"
    var spotChangedPrompt = false
    /// A state the debug menu asked a screen to open in.
    var pendingState: String?
    /// Rooms whose scan was confirmed with "Looks right".
    var confirmedRooms: [RoomKind] = []
    var isRoutineEditorPresented = false
    /// The person kept a surface flagged for heat or steam.
    var bottleFlaggedOverride = false
    /// "Later" on "Put your bottle here now?": Home shows a card for it.
    var bottleReminderPending = false
    /// Where each pin came from: AR, the editor, or a default.
    var pinSources: [UUID: ActivityPin.Source] = [:]
    var bottleSpotSource: BottleSpot.Source?
    /// "It's there": the bottle has actually been put on its spot.
    var bottlePlacedPhysically = false
    /// True while a step was opened from "Edit" on the review screen; its
    /// button then returns there.
    var isEditingFromReview = false

    var cap: CapInfo?
    var medication: Medication? = .sertraline
    var pillCount = 30
    var doseTime: DoseTime = .morning
    var isDoseTimeUnsure = false
    var routine: [RoutineItem] = RoutineItem.seed()
    /// Once the person edits the routine, changing the time of day no longer replaces it.
    var isRoutineEdited = false
    var scanSkipped = false
    /// The room suggested on the skip path.
    var suggestedRoom: RoomKind?

    /// "3 to 5 things": the dose itself doesn't count.
    static let activityLimits = 3...5
    var activityCount: Int { routine.filter { !$0.isDose }.count }
    var canAddActivity: Bool { activityCount < Self.activityLimits.upperBound }
    var hasEnoughActivities: Bool { activityCount >= Self.activityLimits.lowerBound }

    // MARK: Space

    var space: SpaceModel?
    /// Routine item id to the id of the object it is pinned on.
    var pins: [UUID: String] = [:]
    /// The most recent pin, move or removal, for "Undo".
    var lastPinChange: PinChange?
    var skippedRooms: Set<String> = []
    var chosenSpotID: String?
    var keptSuggestion: Bool?
    var isOnboardingComplete = false
    var lastDoseTakenAt: Date?

    func updatePillCount(_ count: Int) {
        let clamped = min(max(count, 0), 180)
        setPillCount(clamped)
        dose.setPillsLeft(clamped)
        if isOnboardingComplete {
            store.save(snapshot())
        }
        log.record("pill_count_updated", ["pills_remaining": String(clamped)])
    }

    func savePairedCapFromHome() {
        if isOnboardingComplete {
            store.save(snapshot())
        }
        log.record("cap_paired_from_home")
    }

    // MARK: Testing

    var debug = DebugSettings()

    // MARK: Services

    @ObservationIgnored let capService: any CapService
    @ObservationIgnored let scanService: any ScanService
    @ObservationIgnored let store: any SpaceStore
    @ObservationIgnored let log: EventLog
    @ObservationIgnored var coordinator: RoutineCoordinator?
    @ObservationIgnored var ladderTask: Task<Void, Never>?
    @ObservationIgnored var arriveHomeTask: Task<Void, Never>?
    /// The ladder's clock: real time, or sped up from this moment.
    @ObservationIgnored var ladderEpoch: (real: Date, virtual: Date)?
    @ObservationIgnored var lastDoseState: DoseState?
    @ObservationIgnored var moodFileURL: URL?
    /// Where the next phase change came from, for the event log.
    @ObservationIgnored var pendingPhaseSource: String?

    init(
        capService: any CapService = MockCapService(),
        scanService: any ScanService = FakeScanService(),
        store: any SpaceStore = JSONSpaceStore(),
        log: EventLog = EventLog(),
        dose: DoseStore = DoseStore()
    ) {
        self.capService = capService
        self.scanService = scanService
        self.store = store
        self.log = log
        self.dose = dose
        lastDoseState = dose.state
        if store is JSONSpaceStore {
            moodFileURL = AppFiles.directory.appendingPathComponent("mood.json")
            loadMood()
        }
        let previous = dose.onChange
        dose.onChange = { [weak self] state in
            previous?(state)
            self?.doseStateChanged(state)
        }
        if let saved = store.load() {
            restore(saved)
            syncDose()
        }
    }

    /// Hands what onboarding knows to the dose store: the pill count and last
    /// dose (once), and the name of the bottle's spot.
    func syncDose() {
        dose.adoptOnboarding(pillCount: pillCount, lastDoseTakenAt: lastDoseTakenAt)
        dose.setMedicationName(medication?.nameWithStrength ?? "Your medication")
        if let spot = chosenSpot, let room = space?.room(spot.roomId) {
            dose.setSpot(name: spot.titleName, room: room.name)
        }
        if let draft = setup.medication.nameWithStrength { dose.setMedicationName(draft) }
        // The routine, the anchor time and the spot, through the coordinator.
        if setup.dosePosition != nil { planChanged(.launch) }
    }

    // MARK: Flow

    func push(_ route: Route) {
        path.append(route)
    }

    /// The primary button's default: move to whatever comes next.
    func advance() {
        switch currentRoute {
        case .welcome: push(.scanIntro)
        case .pairing: saveSuggestedRoom()
        case .medication: push(.timing)
        case .timing: push(.routine)
        case .routine: saveSuggestedRoom()
        case .home: break
        default:
            advanceSetup()
        }
    }

    // MARK: Pairing

    /// B1 "Connect" and B4 "Try again".
    func startPairing() {
        pairingTask?.cancel()
        applyDebugSettings()
        pairingStatus = .searching
        pairingPhase = .connecting
        log.record("pairing_started", ["cap": debug.capBehaviour.rawValue])

        pairingTask = Task { [weak self] in
            guard let events = self?.capService.connect() else { return }
            for await event in events {
                guard !Task.isCancelled else { return }
                self?.handle(event)
            }
        }
    }

    private func handle(_ event: CapEvent) {
        switch event {
        case .searching:
            pairingStatus = .searching
        case .connecting:
            pairingStatus = .connecting
        case .finishing:
            pairingStatus = .finishing
        case .connected(var info):
            info.pillCount = pillCount
            cap = info
            pairingPhase = .connected
            Haptics.play(.success)
            log.record("pairing_result", ["result": "connected"])
        case .notFound:
            pairingPhase = .notFound
            log.record("pairing_result", ["result": "not_found"])
        case .bluetoothOff:
            pairingStatus = .bluetoothOff
            log.record("pairing_result", ["result": "bluetooth_off"])
        }
    }

    func cancelPairing() {
        pairingTask?.cancel()
        pairingTask = nil
        if pairingPhase == .connecting {
            pairingPhase = .ready
            log.record("pairing_result", ["result": "cancelled"])
        }
    }

    /// Leaving the screen mid-search (the back button) stops the search.
    func pairingScreenDisappeared() {
        if pairingPhase == .connecting, currentRoute != .pairing {
            cancelPairing()
        }
    }

    func continueWithoutCap() {
        pairingTask?.cancel()
        pairingTask = nil
        cap = nil
        pairingPhase = .ready
        log.record("pairing_result", ["result": "skipped"])
        saveSuggestedRoom()
    }

    // MARK: Medication and timing

    func toggleMedication(_ choice: Medication) {
        medication = medication == choice ? nil : choice
    }

    func setPillCount(_ count: Int) {
        pillCount = count
        cap?.pillCount = count
    }

    func selectDoseTime(_ time: DoseTime) {
        isDoseTimeUnsure = false
        changeDoseTime(to: time)
    }

    /// "Not sure" carries on as a morning dose.
    func selectDoseTimeUnsure() {
        isDoseTimeUnsure = true
        changeDoseTime(to: .morning)
    }

    private func changeDoseTime(to time: DoseTime) {
        guard time != doseTime else { return }
        doseTime = time
        if !isRoutineEdited {
            routine = time.defaultRoutine()
            pins = [:]
        }
    }

    // MARK: Routine

    func moveRoutine(from source: IndexSet, to destination: Int) {
        routine.move(fromOffsets: source, toOffset: destination)
        isRoutineEdited = true
    }

    func moveRoutineItem(_ id: UUID, by step: Int) {
        guard let index = routine.firstIndex(where: { $0.id == id }) else { return }
        let target = index + step
        guard routine.indices.contains(target) else { return }
        routine.swapAt(index, target)
        isRoutineEdited = true
    }

    /// The dose row can be moved but never removed.
    func removeRoutineItem(_ id: UUID) {
        routine.removeAll { $0.id == id && !$0.isDose }
        pins[id] = nil
        isRoutineEdited = true
    }

    func setRoom(_ room: RoomKind, for id: UUID) {
        guard let index = routine.firstIndex(where: { $0.id == id }), routine[index].room != room else { return }
        routine[index].room = room
        // A pin belongs to a piece of furniture in the old room.
        pins[id] = nil
        isRoutineEdited = true
    }

    /// Adds an activity. With no room given, its name decides the room, and anything
    /// that doesn't match a room is left unassigned (`.other`).
    func addActivity(name: String, room: RoomKind? = nil) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canAddActivity, !name.isEmpty else { return }
        routine.append(.activity(name, room ?? RoomKind.suggested(forActivityNamed: name)))
        isRoutineEdited = true
    }

    /// The activities grouped by room, for the tags above each room in the 3D space.
    /// Rooms come in the order they first appear in the routine: the same order the
    /// scan walks them. Unassigned activities come last.
    var routineGroups: [RoutineGroup] {
        let activities = routine.filter { !$0.isDose }
        var rooms: [RoomKind] = []
        for item in activities where item.room != .other && !rooms.contains(item.room) {
            rooms.append(item.room)
        }
        if activities.contains(where: { $0.room == .other }) {
            rooms.append(.other)
        }
        return rooms.map { room in
            RoutineGroup(room: room, items: activities.filter { $0.room == room })
        }
    }

    func moveActivities(_ ids: Set<UUID>, to room: RoomKind) {
        for id in ids {
            setRoom(room, for: id)
        }
        log.record("activities_moved", ["count": String(ids.count), "room": room.rawValue])
    }

    func removeActivities(_ ids: Set<UUID>) {
        for id in ids {
            removeRoutineItem(id)
        }
    }

    // MARK: 3D space

    /// The debug menu can land on the 3D space without a scan.
    func ensureSpace() {
        if space == nil {
            space = scanService.preview
        }
    }

    func activities(inRoom roomID: String) -> [RoutineItem] {
        routine.filter { !$0.isDose && $0.room.rawValue == roomID }
    }

    /// Every activity in the room has been put on a piece of furniture, or the
    /// room was skipped because it has nowhere to put one.
    func isRoomComplete(_ roomID: String) -> Bool {
        let activities = activities(inRoom: roomID)
        guard !activities.isEmpty else { return false }
        return skippedRooms.contains(roomID) || activities.allSatisfy { pins[$0.id] != nil }
    }

    func activity(_ id: UUID) -> RoutineItem? {
        routine.first { $0.id == id }
    }

    /// The surfaces in a room that a bottle could sit on.
    func bottleSafeObjects(inRoom roomID: String) -> [SpaceObject] {
        (space?.objects(in: roomID) ?? []).filter(\.isBottleSafe)
    }

    /// K. Puts an activity on a piece of furniture, moves it, or (with `nil`) takes
    /// it off again. Remembers the change so it can be undone.
    func setPin(_ objectID: String?, for activityID: UUID) {
        let previous = pins[activityID]
        guard previous != objectID else { return }
        pins[activityID] = objectID
        lastPinChange = PinChange(activityID: activityID, previous: previous, current: objectID)
    }

    func undoLastPin() {
        guard let change = lastPinChange else { return }
        pins[change.activityID] = change.previous
        lastPinChange = nil
        log.record("pin_undo", ["activity": activity(change.activityID)?.name ?? ""])
    }

    /// "Skip this room", for a room with no table or shelf.
    func skipRoom(_ roomID: String) {
        skippedRooms.insert(roomID)
        log.record("room_skipped", ["room": roomID])
        unfocusRoom()
    }

    /// The rooms that have activities to place.
    var roomsToPlace: [String] {
        (space?.rooms ?? []).map(\.id).filter { !activities(inRoom: $0).isEmpty }
    }

    var areAllActivitiesPlaced: Bool {
        !roomsToPlace.isEmpty && roomsToPlace.allSatisfy(isRoomComplete)
    }

    /// Zoom into a room. Any room can be opened: the bottle can go on a surface in any of them.
    func focusRoom(_ roomID: String) {
        guard space?.room(roomID) != nil, focusedRoomID != roomID else { return }
        focusedRoomID = roomID
        placementTips.hasOpenedRoom = true
        log.record("screen_view", ["screen": "room", "room": roomID])
    }

    /// Back out to the whole apartment.
    func unfocusRoom() {
        guard focusedRoomID != nil else { return }
        focusedRoomID = nil
        log.record("screen_view", ["screen": "space"])
    }

    // MARK: The bottle's spot

    /// The one surface suggested after a scan: the room comes from the same routine
    /// reasoning as the skip path, then an eligible surface in it is chosen.
    /// `nil` when the space has no surface free of heat and humidity warnings.
    var spotRecommendation: SpotRecommendation? {
        guard let space else { return nil }
        return recommendSpot(routine: routine, space: space, pins: pins)
    }

    /// The surface the bottle is on, if it has been put anywhere.
    var chosenSpot: SpaceObject? {
        chosenSpotID.flatMap { space?.object($0) }
    }

    /// L3's heading, built from the surface that was chosen and the room it is in:
    /// "Put your bottle on the nightstand in your bedroom".
    var placementInstruction: String {
        guard let spot = chosenSpot else { return "Put your bottle in its spot" }
        guard let room = space?.room(spot.roomId), room.kind != .other else {
            return "Put your bottle on the \(spot.displayName)"
        }
        return "Put your bottle on the \(spot.displayName) in \(room.kind.possessivePhrase)"
    }

    /// L1's list: the best spot first, then every other surface free of warnings,
    /// nearest the dose first.
    var spotOptions: [SpotRecommendation] {
        guard let space else { return [] }
        return recommendSpots(routine: routine, space: space, pins: pins)
    }

    /// The person put the bottle on a surface.
    func setBottleSpot(_ objectID: String) {
        if chosenSpotID != objectID {
            bottleSpotSource = .editorDragged
            bottlePlacedPhysically = false
            log.record("bottle_moved", ["object": objectID, "suggested": String(objectID == spotSuggestion?.objectId)])
        }
        chosenSpotID = objectID
        placementTips.hasPlacedBottle = true
    }

    /// The heat or humidity warning on the surface the bottle is on, if it has one.
    /// "Keep it here" asks before going ahead with one of these.
    var chosenSpotWarning: SurfaceWarning? {
        chosenSpot?.warning
    }

    // MARK: Skip path

    var roomRecommendation: RoomRecommendation {
        recommendRoom(routine: routine)
    }

    /// G "Save this spot".
    func saveSuggestedRoom() {
        suggestedRoom = roomRecommendation.room
        scanSkipped = true
        if let suggestion = spotSuggestion, setup.dosePosition != nil {
            // Room level: the spot anchor's room and its default surface.
            suggestedRoom = RoomKind(rawValue: suggestion.roomId) ?? suggestedRoom
            chosenSpotID = suggestion.objectId
            bottleSpotSource = .roomSuggestion
        }
        log.record("room_suggestion_saved", ["room": roomRecommendation.room.rawValue])
        finishOnboarding()
    }

    /// Saves everything again after a change made from Home or Settings.
    func saveProgress() {
        guard isOnboardingComplete else { return }
        store.save(snapshot())
    }

    func finishOnboarding() {
        isOnboardingComplete = true
        if setup.setupCompletedAt == nil { setup.setupCompletedAt = Date() }
        stashBottleState()
        store.save(snapshot())
        log.record("onboarding_finished", ["scan_skipped": String(scanSkipped)])
        syncDose()
        if dose === DoseStore.shared {
            DoseNotifications.shared.registerCategories()
            DoseNotifications.shared.requestPermission()
        }
        path = [.home]
    }

    // MARK: Persistence

    private func snapshot() -> SavedOnboarding {
        SavedOnboarding(
            medication: medication,
            pillCount: pillCount,
            doseTime: doseTime,
            routine: routine,
            scanSkipped: scanSkipped,
            space: space,
            pins: pins,
            chosenSpotID: chosenSpotID,
            keptSuggestion: keptSuggestion,
            suggestedRoom: suggestedRoom,
            lastDoseTakenAt: lastDoseTakenAt,
            cap: cap,
            setup: setup
        )
    }

    private func restore(_ saved: SavedOnboarding) {
        medication = saved.medication
        pillCount = saved.pillCount
        doseTime = saved.doseTime
        routine = saved.routine
        scanSkipped = saved.scanSkipped
        space = saved.space
        pins = saved.pins
        chosenSpotID = saved.chosenSpotID
        keptSuggestion = saved.keptSuggestion
        suggestedRoom = saved.suggestedRoom
        lastDoseTakenAt = saved.lastDoseTakenAt
        cap = saved.cap
        setup = saved.setup ?? SetupState()
        unstashBottleState()
        isOnboardingComplete = true
        path = [.home]
    }

    // MARK: Testing tools

    /// Back to a first launch. The event log is kept, with a marker between participants.
    func reset() {
        store.clear()
        log.record("onboarding_reset")
        dose.eraseAll()
        pairingTask?.cancel()
        pairingTask = nil
        confirmedRooms = []
        pinSources = [:]
        bottleSpotSource = nil
        bottlePlacedPhysically = false
        bottleFlaggedOverride = false
        bottleReminderPending = false
        scannedRooms = []
        rescannedRoomID = nil
        placementTips = PlacementTips()
        suggestedRoom = nil
        pairingPhase = .ready
        focusedRoomID = nil
        cap = nil
        setup = SetupState()
        moodEntries = []
        saveMoodFile()
        milestoneToday = nil
        forcedTier = nil
        forcedWeek = nil
        capSetup = CapSetupState()
        planOutcome = RoutineCoordinator.Outcome()
        coordinator = nil
        ladderTask?.cancel()
        isEditingFromReview = false
        medication = .sertraline
        lastDoseTakenAt = nil
        pillCount = 30
        doseTime = .morning
        isDoseTimeUnsure = false
        routine = RoutineItem.seed()
        isRoutineEdited = false
        scanSkipped = false
        space = nil
        pins = [:]
        lastPinChange = nil
        skippedRooms = []
        chosenSpotID = nil
        keptSuggestion = nil
        isOnboardingComplete = false
        path = []
    }

    func loadSeedRoutine() {
        doseTime = .morning
        isDoseTimeUnsure = false
        routine = RoutineItem.seed()
        isRoutineEdited = false
        pins = [:]
        log.record("debug_routine_loaded", ["routine": "seed"])
    }

    func loadAlternativeRoutine() {
        doseTime = .morning
        isDoseTimeUnsure = false
        routine = RoutineItem.alternative()
        isRoutineEdited = true
        pins = [:]
        log.record("debug_routine_loaded", ["routine": "alternative"])
    }

    /// Pushes debug settings into the things they control.
    func applyDebugSettings() {
        Haptics.isEnabled = debug.hapticsEnabled
        DS.Motion.slowFactor = debug.slowAnimations ? 4 : 1
        (capService as? MockCapService)?.behaviour = debug.capBehaviour
    }

    func jump(to destination: DebugDestination) {
        isDebugMenuPresented = false
        log.record("debug_jump", ["to": destination.rawValue])
        pairingTask?.cancel()
        pairingTask = nil

        switch destination {
        case .welcome: path = []
        case .pairConnect: pairingPhase = .ready; path = Route.trail(to: .pairing)
        case .pairConnecting:
            // Runs for real, so it follows the cap behaviour chosen in this menu.
            path = Route.trail(to: .pairing)
            startPairing()
        case .pairConnected:
            cap = CapInfo(pillCount: pillCount, batteryPercent: 100)
            pairingPhase = .connected
            path = Route.trail(to: .pairing)
        case .pairNotFound: pairingPhase = .notFound; path = Route.trail(to: .pairing)
        case .medication: path = Route.trail(to: .medication)
        case .timing: path = Route.trail(to: .timing)
        case .routine: path = Route.trail(to: .routine)
        case .home:
            scanSkipped = false
            if cap == nil {
                cap = CapInfo(pillCount: pillCount, batteryPercent: 100)
            }
            path = [.home]
        case .homeSkipped:
            scanSkipped = true
            if cap == nil {
                cap = CapInfo(pillCount: pillCount, batteryPercent: 100)
            }
            path = [.home]
        }
    }

    /// `smartcap://debug`, `smartcap://reset`, `smartcap://tap`, and `smartcap://jump/<destination>`,
    /// for notifications and Simulator testing.
    func handle(url: URL) {
        guard url.scheme == "smartcap" else { return }
        // Only the simulated bottle tap is part of the product story. The rest are testing tools.
        let host = url.host()
        guard ["tap", "dose", "checkin"].contains(host ?? "") || PrototypeControls.isAvailable else { return }
        switch host {
        case "debug":
            isDebugMenuPresented = true
        case "reset":
            reset()
        case "tap", "dose", "checkin":
            isCheckInRequested = host == "checkin"
            isDoseFocusRequested = host == "dose"
            isDebugMenuPresented = false
            if !isOnboardingComplete {
                if cap == nil {
                    cap = CapInfo(pillCount: pillCount, batteryPercent: 100)
                }
                path = [.home]
            } else if currentRoute != .home {
                path = [.home]
            }
        case "jump":
            if let destination = DebugDestination(rawValue: url.lastPathComponent) {
                jump(to: destination)
            }
        default:
            break
        }
    }
}
