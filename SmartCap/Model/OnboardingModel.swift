import SwiftUI
import Observation

/// Where the room-by-room scan is.
struct ScanState: Equatable, Sendable {
    var rooms: [RoomKind] = []
    var index = 0
    var completed: [RoomKind] = []
    var instruction = ""
    var canFinishRoom = false
    /// Every room is done. The scan closes itself once the last "Done" card has shown.
    var isFinished = false
    /// Normalised capture progress for the current room (0...1).
    var roomProgress: Double = 0
    /// Name of the most recently revealed piece of furniture in the current room.
    var detectedObjectName: String?
    /// Re-scanning a single room from the 3D space.
    var isRedo = false
    /// The current room is done, and the next one waits for the person to tap "Next".
    var isAwaitingNext = false
    /// The room whose "Done with the bedroom" card is showing.
    var celebratedRoom: RoomKind?
    /// Rooms captured before this scan opened. A rescan keeps them built in the miniature.
    var alreadyBuilt: [RoomKind] = []
    /// Camera access is denied, so nothing is being captured and nothing progresses.
    var isBlockedByCamera = false

    var currentRoom: RoomKind? {
        rooms.indices.contains(index) ? rooms[index] : nil
    }

    /// The room that "Next" would start.
    var nextRoom: RoomKind? {
        rooms.indices.contains(index + 1) ? rooms[index + 1] : nil
    }

    /// Every room the miniature should draw as solid.
    var builtRooms: [RoomKind] {
        alreadyBuilt + completed.filter { !alreadyBuilt.contains($0) }
    }
}

/// One change to where an activity is pinned.
struct PinChange: Equatable, Sendable {
    var activityID: UUID
    var previous: String?
    var current: String?
}

struct DebugSettings: Equatable, Sendable {
    var capBehaviour: CapBehaviour = .success
    var scanSpeed: Double = 1
    var requireScanMotion: Bool
    var showSnapRadii = false
    var hapticsEnabled = true
    /// Behaves as if camera access had been refused, for the Simulator.
    var simulateCameraDenied = false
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
    var isScanPresented = false
    var isScanPaused = false
    var isDebugMenuPresented = false
    var pendingPrototypeScenario: PrototypeScenario?

    var currentRoute: Route { path.last ?? .welcome }

    // MARK: Sub-states of shared screens

    var pairingPhase: PairingPhase = .ready
    var pairingStatus: PairingStatus = .searching
    @ObservationIgnored private var pairingTask: Task<Void, Never>?
    var scan = ScanState()
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var liveAutoCompleteElapsed: Double = 0
    @ObservationIgnored private var detectedObjectCount = 0
    @ObservationIgnored private var celebrationTask: Task<Void, Never>?
    /// How long the "Done with the bedroom" card stays up, in seconds.
    @ObservationIgnored var roomDoneCardDuration: TimeInterval = 1.5
    /// Rooms captured so far in this session. Kept in memory only.
    var scannedRooms: [RoomKind] = []
    /// A room that has just been rescanned, so the 3D space can replay its build once.
    var rescannedRoomID: String?
    var placementTips = PlacementTips()
    var focusedRoomID: String?

    // MARK: Answers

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

    enum BottlePhase: Equatable, Sendable {
        case identifying
        case unlocking
        case unlocked
        case failed(CapUnlockFailure)
        case taken
    }

    var bottlePhase: BottlePhase?
    /// True when logging without a paired cap (or after falling back from an unlock failure).
    var isManualBottleEntry = false
    @ObservationIgnored private var bottleUnlockTask: Task<Void, Never>?

    func hasRecordedDose(on date: Date = Date()) -> Bool {
        lastDoseTakenAt.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false
    }

    /// The prototype supports one confirmed dose per calendar day.
    @discardableResult
    func recordDose(at date: Date = Date()) -> Bool {
        guard !hasRecordedDose(on: date), pillCount > 0 else { return false }
        lastDoseTakenAt = date
        setPillCount(pillCount - 1)
        store.save(snapshot())
        log.record("dose_confirmed", [
            "pills_remaining": String(pillCount),
            "manual": String(isManualBottleEntry)
        ])
        return true
    }

    // MARK: Bottle tap & dose flow

    func triggerBottleTap(source: String = "long_press", at date: Date = Date()) {
        guard bottlePhase == nil else { return }
        let alreadyTaken = hasRecordedDose(on: date)
        log.record("bottle_tap_simulated", [
            "source": source,
            "paired": String(cap != nil),
            "taken_today": String(alreadyTaken)
        ])

        if alreadyTaken {
            isManualBottleEntry = cap == nil
            bottlePhase = .taken
            Haptics.play(.select)
            return
        }

        if cap == nil {
            isManualBottleEntry = true
            bottlePhase = .unlocked
            Haptics.play(.select)
            return
        }

        isManualBottleEntry = false
        startBottleUnlock()
    }

    func startBottleUnlock() {
        bottleUnlockTask?.cancel()
        applyDebugSettings()
        bottlePhase = .identifying

        bottleUnlockTask = Task { [weak self] in
            guard let events = self?.capService.unlock() else { return }
            for await event in events {
                guard !Task.isCancelled else { return }
                self?.handle(event)
            }
        }
    }

    private func handle(_ event: CapUnlockEvent) {
        switch event {
        case .identifying:
            bottlePhase = .identifying
        case .unlocking:
            bottlePhase = .unlocking
        case .unlocked:
            bottlePhase = .unlocked
            Haptics.play(.capUnlocked)
            log.record("bottle_unlocked")
        case .failed(let reason):
            bottlePhase = .failed(reason)
            Haptics.play(.nudge)
            log.record("bottle_unlock_failed", ["reason": reason.rawValue])
        }
    }

    func retryBottleUnlock() {
        isManualBottleEntry = false
        startBottleUnlock()
    }

    func switchToManualDoseEntry() {
        bottleUnlockTask?.cancel()
        bottleUnlockTask = nil
        isManualBottleEntry = true
        bottlePhase = .unlocked
        Haptics.play(.select)
        log.record("bottle_manual_fallback")
    }

    func confirmDoseFromSheet(at date: Date = Date()) -> Bool {
        if recordDose(at: date) || hasRecordedDose(on: date) {
            bottlePhase = .taken
            Haptics.playCapClosedThenSuccess()
            return true
        }
        return false
    }

    func dismissBottleSheet() {
        bottleUnlockTask?.cancel()
        bottleUnlockTask = nil
        switch bottlePhase {
        case .identifying, .unlocking:
            log.record("bottle_unlock_cancelled")
        case .unlocked:
            log.record("bottle_dismissed_unlocked")
        case .failed, .taken, nil:
            break
        }
        bottlePhase = nil
        isManualBottleEntry = false
    }

    func undoTodaysDose(at date: Date = Date()) {
        guard hasRecordedDose(on: date) else { return }
        lastDoseTakenAt = nil
        setPillCount(min(180, pillCount + 1))
        store.save(snapshot())
        Haptics.play(.select)
        log.record("dose_undone", ["pills_remaining": String(pillCount)])
        if bottlePhase == .taken {
            bottlePhase = nil
        }
    }

    func updatePillCount(_ count: Int) {
        let clamped = min(max(count, 0), 180)
        setPillCount(clamped)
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

    var debug = DebugSettings(requireScanMotion: ScanSensorMonitor.isAvailable)

    // MARK: Services

    @ObservationIgnored let capService: any CapService
    @ObservationIgnored let scanService: any ScanService
    @ObservationIgnored let store: any SpaceStore
    @ObservationIgnored let log: EventLog

    init(
        capService: any CapService = MockCapService(),
        scanService: any ScanService = FakeScanService(),
        store: any SpaceStore = JSONSpaceStore(),
        log: EventLog = EventLog()
    ) {
        self.capService = capService
        self.scanService = scanService
        self.store = store
        self.log = log
        if let saved = store.load() {
            restore(saved)
        }
    }

    // MARK: Flow

    func push(_ route: Route) {
        path.append(route)
    }

    /// The primary button's default: move to whatever comes next.
    func advance() {
        switch currentRoute {
        case .welcome: push(.pairing)
        case .pairing: push(.medication)
        case .medication: push(.timing)
        case .timing: push(.routine)
        case .routine: push(.scanChoice)
        case .scanChoice: chooseScan()
        case .roomSuggestion: saveSuggestedRoom()
        case .scanReady: push(.scanHold)
        case .scanHold: startScan()
        case .scanComplete: showSpot()
        case .spot: useRecommendedSpot()
        case .space: confirmBottleSpot()
        case .placeBottle: finishOnboarding()
        case .home: break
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
        path = Route.trail(to: .medication)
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

    // MARK: Scan

    func chooseScan() {
        scanSkipped = false
        path = Route.trail(to: .scanReady)
    }

    func skipScan() {
        scanSkipped = true
        path = Route.trail(to: .roomSuggestion)
    }

    /// The rooms to walk, in the order they first appear in the routine.
    var scanRooms: [RoomKind] {
        var rooms: [RoomKind] = []
        for item in routine where !item.isDose && item.room != .other && !rooms.contains(item.room) {
            rooms.append(item.room)
        }
        return rooms.isEmpty ? [.bedroom, .bathroom, .kitchen] : rooms
    }

    /// The plan shown in the primer and the scan's mini-map.
    var scanPreview: SpaceModel { scanService.preview }

    /// H2 "Start scanning": ask for the camera, then open the scan either way.
    func requestCameraThenStartScan() async {
        await CameraFeed.requestAccess()
        startScan()
    }

    /// Opens the scan. `redoing` re-scans one room from the 3D space; `startingAt`
    /// lets the debug menu land mid-scan with the earlier rooms already done.
    func startScan(redoing room: RoomKind? = nil, startingAt index: Int = 0) {
        applyDebugSettings()
        celebrationTask?.cancel()
        var state = ScanState()
        state.rooms = room.map { [$0] } ?? scanRooms
        state.isRedo = room != nil
        if let room {
            // Everything captured earlier stays built. Only this room starts again.
            state.alreadyBuilt = (scannedRooms.isEmpty ? scanRooms : scannedRooms).filter { $0 != room }
        }
        let start = min(max(index, 0), state.rooms.count - 1)
        state.completed = Array(state.rooms.prefix(start))
        state.index = start
        state.isBlockedByCamera = isCameraDenied
        scan = state
        isScanPaused = false
        isScanPresented = true
        log.record("scan_started", ["rooms": state.rooms.map(\.rawValue).joined(separator: ","), "redo": String(state.isRedo)])
        if state.isBlockedByCamera {
            // Nothing starts until there is a camera to scan with.
            log.record("scan_camera_denied")
        } else {
            beginRoom(start)
        }
    }

    /// The person refused camera access (or the debug menu is pretending they did).
    /// The Simulator has no camera at all, which doesn't count: its scan is scripted.
    var isCameraDenied: Bool {
        debug.simulateCameraDenied || (CameraFeed.isAvailable && !CameraFeed.isAuthorized)
    }

    /// Called when the scan appears and whenever the app comes back to the front,
    /// in case access was changed in Settings. A denied camera holds the scan
    /// still; once access is granted, the current room starts from the beginning.
    func refreshCameraAccess() {
        guard isScanPresented, !scan.isFinished else { return }
        let denied = isCameraDenied
        guard denied != scan.isBlockedByCamera else { return }
        scan.isBlockedByCamera = denied
        if denied {
            scanTask?.cancel()
            scanTask = nil
            log.record("scan_camera_denied")
        } else if !isScanPaused, !scan.isAwaitingNext {
            beginRoom(scan.index)
        }
    }

    /// The denied-camera card's "Skip scanning": close the scan and suggest a
    /// room from the routine instead, exactly as "Skip the scan" does.
    func skipScanAfterCameraDenied() {
        cancelScan()
        log.record("scan_skipped_camera_denied")
        skipScan()
    }

    var usesLiveScanSensors: Bool {
        ScanSensorMonitor.isAvailable && debug.requireScanMotion
    }

    private func beginRoom(_ index: Int, restarting: Bool = true) {
        scanTask?.cancel()
        scanTask = nil
        guard scan.rooms.indices.contains(index) else { return }
        let room = scan.rooms[index]
        scan.index = index
        scan.isAwaitingNext = false
        if restarting {
            scan.roomProgress = 0
            scan.canFinishRoom = false
            scan.detectedObjectName = nil
            liveAutoCompleteElapsed = 0
            detectedObjectCount = 0
        }

        let isFirst = index == 0 && !scan.isRedo
        if usesLiveScanSensors {
            if restarting {
                scan.instruction = isFirst ? "Start in \(room.phrase)" : "Now scan \(room.phrase)"
            } else {
                scan.instruction = scan.canFinishRoom ? "Looks good" : "Scanning \(room.phrase)"
            }
            return
        }

        let startingProgress = restarting ? 0 : scan.roomProgress
        scanTask = Task { [weak self] in
            guard let updates = self?.scanService.scanRoom(room, isFirst: isFirst, startingProgress: startingProgress) else { return }
            for await update in updates {
                guard !Task.isCancelled else { return }
                self?.handle(update)
            }
        }
    }

    private func handle(_ update: ScanUpdate) {
        switch update {
        case .instruction(let text):
            scan.instruction = text
        case .progress(let value):
            updateScanProgress(value)
        case .readyToFinish(let text):
            scan.roomProgress = 1
            scan.instruction = text
            if !scan.canFinishRoom {
                scan.canFinishRoom = true
                Haptics.play(.capUnlocked)
            }
        case .autoCompleted:
            finishCurrentRoom(automatically: true)
        }
    }

    /// Driven by CoreMotion + CameraFeed when running on a physical device.
    func stepLiveScan(motion: ScanMotionState, isTooDark: Bool, dt: TimeInterval) {
        guard usesLiveScanSensors, isScanPresented, !isScanPaused, !scan.isFinished, !scan.isAwaitingNext,
              !scan.isBlockedByCamera, let room = scan.currentRoom
        else { return }

        if isTooDark {
            scan.instruction = "It's too dark. Turn on a light"
            return
        }

        switch motion {
        case .still:
            if !scan.canFinishRoom {
                scan.instruction = scan.roomProgress < 0.12
                    ? "Pan slowly across \(room.phrase)"
                    : "Slowly pan around the room"
            }
            return
        case .tooFast:
            if !scan.canFinishRoom {
                scan.instruction = "Slow down"
            }
            return
        case .panning:
            break
        }

        let duration = max(scanService.captureDuration(for: room), 0.5)
        let nextProgress = min(scan.roomProgress + dt / duration, 1)
        updateScanProgress(nextProgress)

        if nextProgress >= 1 {
            scan.instruction = "Looks good"
            if !scan.canFinishRoom {
                scan.canFinishRoom = true
                Haptics.play(.capUnlocked)
            }
            liveAutoCompleteElapsed += dt * max(debug.scanSpeed, 1)
            if liveAutoCompleteElapsed >= 2.5 {
                finishCurrentRoom(automatically: true)
            }
        } else if nextProgress >= 0.85 {
            scan.instruction = "Looks good"
            if !scan.canFinishRoom {
                scan.canFinishRoom = true
                Haptics.play(.capUnlocked)
            }
        } else if nextProgress >= 0.12 {
            scan.instruction = "Scanning \(room.phrase)"
        }
    }

    private func updateScanProgress(_ value: Double) {
        let clamped = min(max(value, 0), 1)
        scan.roomProgress = clamped
        guard let room = scan.currentRoom else { return }
        let objects = scanPreview.objects(in: room.id)
        guard !objects.isEmpty else { return }
        // Reveal furniture between 55% and 95% of the room's capture.
        let furnitureFraction = min(max((clamped - 0.55) / 0.40, 0), 1)
        let revealed = Int(floor(furnitureFraction * Double(objects.count)))
        if revealed > detectedObjectCount, revealed <= objects.count {
            detectedObjectCount = revealed
            scan.detectedObjectName = objects[revealed - 1].titleName
            Haptics.play(.snap)
        }
    }

    /// "Done with this room", or the room finishing itself after a wait. The room
    /// is complete, but the next one only starts when the person taps "Next".
    func finishCurrentRoom(automatically: Bool = false) {
        guard isScanPresented, !scan.isFinished, !scan.isAwaitingNext, scan.canFinishRoom,
              let room = scan.currentRoom
        else { return }
        scanTask?.cancel()
        scanTask = nil
        scan.completed.append(room)
        scan.roomProgress = 1
        scan.canFinishRoom = false
        scan.detectedObjectName = nil
        Haptics.play(.success)
        log.record("scan_room_done", ["room": room.rawValue, "auto": String(automatically)])

        if let next = scan.nextRoom {
            scan.isAwaitingNext = true
            scan.instruction = "Walk to \(next.phrase), then tap Next"
        } else {
            scan.isFinished = true
            scan.instruction = scan.isRedo ? "\(room.name) rescanned" : "All rooms scanned"
        }
        celebrate(room)
    }

    /// Shows the "Done with the bedroom" card for a moment. After the last room,
    /// the scan then closes itself and moves on.
    private func celebrate(_ room: RoomKind) {
        celebrationTask?.cancel()
        scan.celebratedRoom = room
        let duration = roomDoneCardDuration
        celebrationTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(duration)) } catch { return }
            guard let self, self.scan.celebratedRoom == room else { return }
            self.scan.celebratedRoom = nil
            if self.scan.isFinished, self.isScanPresented, !self.isScanPaused {
                self.finishScan()
            }
        }
    }

    /// "Next: Kitchen". Starts the room after the one that just finished.
    func startNextRoom() {
        guard isScanPresented, !isScanPaused, scan.isAwaitingNext, scan.nextRoom != nil else { return }
        celebrationTask?.cancel()
        scan.celebratedRoom = nil
        log.record("scan_next_room", ["room": scan.nextRoom?.rawValue ?? ""])
        beginRoom(scan.index + 1)
    }

    /// The app went to the background mid-scan, or the debug menu asked for it.
    func pauseScan() {
        guard isScanPresented, !scan.isFinished, !isScanPaused, !scan.isBlockedByCamera else { return }
        scanTask?.cancel()
        scanTask = nil
        isScanPaused = true
        log.record("scan_paused", ["room": scan.currentRoom?.rawValue ?? ""])
    }

    /// "Resume where I left off" keeps the current room's progress; "Restart this room"
    /// restarts it from zero. Finished rooms always stay finished.
    func resumeScan(restartingRoom: Bool) {
        guard isScanPaused else { return }
        isScanPaused = false
        log.record("scan_resumed", ["restart_room": String(restartingRoom)])
        if scan.isAwaitingNext {
            // Paused between rooms: there is nothing in flight to resume.
            if restartingRoom, let room = scan.currentRoom {
                scan.completed.removeAll { $0 == room }
                beginRoom(scan.index)
            }
            return
        }
        beginRoom(scan.index, restarting: restartingRoom)
    }

    func cancelScan() {
        scanTask?.cancel()
        celebrationTask?.cancel()
        scan.celebratedRoom = nil
        isScanPaused = false
        isScanPresented = false
        log.record("scan_stopped", ["rooms_done": String(scan.completed.count)])
    }

    /// Every room is captured: leave the camera and show the finished model.
    func finishScan() {
        guard isScanPresented else { return }
        scanTask?.cancel()
        celebrationTask?.cancel()
        scan.celebratedRoom = nil
        isScanPaused = false
        isScanPresented = false
        for room in scan.completed where !scannedRooms.contains(room) {
            scannedRooms.append(room)
        }
        if scan.isRedo {
            rescannedRoomID = scan.rooms.first?.rawValue
            log.record("scan_room_redone", ["room": scan.rooms.first?.rawValue ?? ""])
        } else {
            path = Route.trail(to: .scanComplete)
        }
    }

    /// H5. Turns the capture into the space the rest of the app works with. This
    /// is what the old "Mapping your space" screen waited on.
    func buildSpace() async {
        space = await scanService.buildSpace()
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

    /// L1. The recommendation.
    func showSpot() {
        ensureSpace()
        focusedRoomID = nil
        path = Route.trail(to: .spot)
    }

    /// L1's list: the best spot first, then every other surface free of warnings,
    /// nearest the dose first.
    var spotOptions: [SpotRecommendation] {
        guard let space else { return [] }
        return recommendSpots(routine: routine, space: space, pins: pins)
    }

    /// L1 "Use this spot" with the best spot.
    func useRecommendedSpot() {
        guard let recommendation = spotRecommendation else {
            chooseDifferentSpot()
            return
        }
        useSpot(recommendation.object.id)
    }

    /// L1 "Use this spot": straight to the instruction for the best spot, or for
    /// one of the other spots in the list.
    func useSpot(_ objectID: String) {
        guard space?.object(objectID) != nil else { return }
        let recommended = objectID == spotRecommendation?.object.id
        chosenSpotID = objectID
        keptSuggestion = recommended
        log.record("spot_confirmed", ["object": objectID, "recommended": String(recommended)])
        path = Route.trail(to: .placeBottle)
    }

    /// L1 "Choose a different spot": the 3D space, with the bottle off every
    /// surface and waiting in its tray.
    func chooseDifferentSpot() {
        ensureSpace()
        chosenSpotID = nil
        focusedRoomID = nil
        log.record("spot_choose_different")
        path = Route.trail(to: .space)
    }

    /// The 3D space's back button, from the overview.
    func backToRecommendation() {
        focusedRoomID = nil
        path = Route.trail(to: .spot)
    }

    /// The person put the bottle on a surface.
    func setBottleSpot(_ objectID: String) {
        chosenSpotID = objectID
        placementTips.hasPlacedBottle = true
    }

    /// The heat or humidity warning on the surface the bottle is on, if it has one.
    /// "Keep it here" asks before going ahead with one of these.
    var chosenSpotWarning: SurfaceWarning? {
        chosenSpot?.warning
    }

    /// "Rescan this room", from inside a room in the 3D space.
    func rescanRoom(_ roomID: String) {
        guard let room = space?.room(roomID), room.kind != .other else { return }
        startScan(redoing: room.kind)
    }

    /// "Keep it here": the bottle's spot is decided. Going back from the
    /// instruction returns to the 3D space, not to the recommendation.
    func confirmBottleSpot() {
        guard let chosenSpotID else { return }
        let recommended = chosenSpotID == spotRecommendation?.object.id
        keptSuggestion = recommended
        log.record("spot_confirmed", ["object": chosenSpotID, "recommended": String(recommended)])
        path = Route.trail(to: .space) + [.placeBottle]
    }

    // MARK: Skip path

    var roomRecommendation: RoomRecommendation {
        recommendRoom(routine: routine)
    }

    /// G "Save this spot".
    func saveSuggestedRoom() {
        suggestedRoom = roomRecommendation.room
        scanSkipped = true
        log.record("room_suggestion_saved", ["room": roomRecommendation.room.rawValue])
        finishOnboarding()
    }

    func finishOnboarding() {
        isOnboardingComplete = true
        store.save(snapshot())
        log.record("onboarding_finished", ["scan_skipped": String(scanSkipped)])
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
            cap: cap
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
        isOnboardingComplete = true
        path = [.home]
    }

    // MARK: Testing tools

    /// Back to a first launch. The event log is kept, with a marker between participants.
    func reset() {
        store.clear()
        log.record("onboarding_reset")
        pairingTask?.cancel()
        pairingTask = nil
        bottleUnlockTask?.cancel()
        bottleUnlockTask = nil
        bottlePhase = nil
        isManualBottleEntry = false
        scanTask?.cancel()
        scanTask = nil
        celebrationTask?.cancel()
        celebrationTask = nil
        scan = ScanState()
        scannedRooms = []
        rescannedRoomID = nil
        placementTips = PlacementTips()
        suggestedRoom = nil
        isScanPresented = false
        isScanPaused = false
        pairingPhase = .ready
        focusedRoomID = nil
        cap = nil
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
        (capService as? MockCapService)?.behaviour = debug.capBehaviour
        (scanService as? FakeScanService)?.script.speed = debug.scanSpeed
    }

    func jump(to destination: DebugDestination) {
        isDebugMenuPresented = false
        isScanPresented = false
        isScanPaused = false
        log.record("debug_jump", ["to": destination.rawValue])
        pairingTask?.cancel()
        pairingTask = nil
        bottleUnlockTask?.cancel()
        bottleUnlockTask = nil
        bottlePhase = nil
        isManualBottleEntry = false
        scanTask?.cancel()
        scanTask = nil
        celebrationTask?.cancel()
        scan.celebratedRoom = nil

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
        case .scanChoice: path = Route.trail(to: .scanChoice)
        case .roomSuggestion: scanSkipped = true; path = Route.trail(to: .roomSuggestion)
        case .scanReady: path = Route.trail(to: .scanReady)
        case .scanHold: path = Route.trail(to: .scanHold)
        case .scanning:
            path = Route.trail(to: .scanHold)
            startScan()
        case .scanPaused:
            // Paused in the last room, with the earlier ones already saved.
            path = Route.trail(to: .scanHold)
            startScan(startingAt: scanRooms.count - 1)
            // Part-way through the room, so the mini 3D preview has something built.
            scan.roomProgress = 0.65
            scan.instruction = "Scanning \(scan.currentRoom?.phrase ?? "your space")"
            pauseScan()
        case .scanComplete:
            scanSkipped = false
            ensureSpace()
            path = Route.trail(to: .scanComplete)
        case .space:
            scanSkipped = false
            ensureSpace()
            focusedRoomID = nil
            path = Route.trail(to: .space)
        case .pinning:
            scanSkipped = false
            ensureSpace()
            focusedRoomID = RoomKind.kitchen.rawValue
            path = Route.trail(to: .space)
        case .spotReveal:
            scanSkipped = false
            showSpot()
        case .spotChoose:
            scanSkipped = false
            chooseDifferentSpot()
        case .placeBottle:
            scanSkipped = false
            ensureSpace()
            if chosenSpot == nil {
                chosenSpotID = spotRecommendation?.object.id
            }
            path = Route.trail(to: .placeBottle)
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
        guard url.host() == "tap" || PrototypeControls.isAvailable else { return }
        switch url.host() {
        case "debug":
            isDebugMenuPresented = true
        case "reset":
            reset()
        case "tap":
            isDebugMenuPresented = false
            isScanPresented = false
            isScanPaused = false
            if !isOnboardingComplete {
                if cap == nil {
                    cap = CapInfo(pillCount: pillCount, batteryPercent: 100)
                }
                path = [.home]
            } else if currentRoute != .home {
                path = [.home]
            }
            triggerBottleTap(source: "notification")
        case "jump":
            if let destination = DebugDestination(rawValue: url.lastPathComponent) {
                jump(to: destination)
            }
        default:
            break
        }
    }
}
