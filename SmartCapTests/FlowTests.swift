import Foundation
import SceneKit
import SwiftUI
import simd
import Testing
@testable import SmartCap

@MainActor
final class InMemorySpaceStore: SpaceStore {
    var saved: SavedOnboarding?
    func load() -> SavedOnboarding? { saved }
    func save(_ state: SavedOnboarding) { saved = state }
    func clear() { saved = nil }
}

@MainActor
@Suite("Flow state machine")
struct FlowTests {
    @Test func controllerScenariosLoadWithoutSavingAndCanReset() {
        let store = InMemorySpaceStore()
        let model = makeModel(store: store)
        for scenario in PrototypeScenario.allCases {
            model.isDebugMenuPresented = true
            model.selectPrototypeScenario(scenario)
            #expect(!model.isDebugMenuPresented)
            #expect(model.pendingPrototypeScenario == scenario)
            model.applyPendingPrototypeScenario()
            #expect(model.currentRoute == .home)
            #expect(model.pendingPrototypeScenario == nil)
            #expect(store.saved == nil)
        }
        model.selectPrototypeScenario(.taken)
        model.applyPendingPrototypeScenario()
        #expect(model.hasRecordedDose())
        #expect(model.pillCount == 29)
        model.selectPrototypeScenario(.ready)
        model.applyPendingPrototypeScenario()
        #expect(!model.hasRecordedDose())
        #expect(model.pillCount == 30)
        #expect(model.bottlePhase == nil)
        #expect(model.cap != nil)
        model.selectPrototypeScenario(.bluetoothOff)
        model.applyPendingPrototypeScenario()
        #expect(model.bottlePhase == .failed(.bluetoothOff))
        model.selectPrototypeScenario(.unpaired)
        model.applyPendingPrototypeScenario()
        #expect(model.cap == nil)
        #expect(model.bottlePhase == nil)
    }

    @Test func confirmingDoseDecrementsOnceAndSurvivesRelaunch() {
        let store = InMemorySpaceStore()
        let model = makeModel(store: store)
        let date = Date()
        #expect(model.recordDose(at: date))
        #expect(model.pillCount == 29)
        #expect(!model.recordDose(at: date))
        #expect(model.pillCount == 29)
        let restored = makeModel(store: store)
        #expect(restored.hasRecordedDose(on: date))
        #expect(restored.pillCount == 29)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: date)!
        #expect(restored.recordDose(at: tomorrow))
        #expect(restored.pillCount == 28)
    }

    @Test func emptyBottleCannotRecordDose() {
        let model = makeModel()
        model.setPillCount(0)
        #expect(!model.recordDose())
        #expect(model.pillCount == 0)
        #expect(model.lastDoseTakenAt == nil)
    }

    @Test func olderSavedOnboardingStillLoadsWithoutDoseDate() throws {
        let store = InMemorySpaceStore()
        let model = makeModel(store: store)
        model.finishOnboarding()
        let saved = try #require(store.saved)
        let data = try JSONEncoder().encode(saved)
        let decoded = try JSONDecoder().decode(SavedOnboarding.self, from: data)
        #expect(decoded.lastDoseTakenAt == nil)
        #expect(decoded.cap == nil)
    }

    @Test func olderJsonWithoutCapOrDoseDateStillDecodes() throws {
        let json = """
        {
          "doseTime" : "morning",
          "pillCount" : 30,
          "pins" : [],
          "routine" : [],
          "scanSkipped" : true
        }
        """
        let decoded = try JSONDecoder().decode(SavedOnboarding.self, from: Data(json.utf8))
        #expect(decoded.pillCount == 30)
        #expect(decoded.lastDoseTakenAt == nil)
        #expect(decoded.cap == nil)
    }

    @Test func bottleTapUnlocksViaServiceAndConfirmsDose() async {
        let cap = MockCapService()
        cap.timings = .init(find: 0.01, connect: 0.01, giveUp: 0.03, unlockIdentify: 0.01, unlockOpen: 0.01, unlockTimeout: 0.02)
        let store = InMemorySpaceStore()
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(capService: cap, store: store, log: EventLog(fileURL: logURL))
        model.cap = CapInfo(pillCount: 30, batteryPercent: 100)
        model.finishOnboarding()

        model.triggerBottleTap(source: "long_press")
        #expect(model.bottlePhase == .identifying)
        await wait { model.bottlePhase == .unlocked }
        #expect(model.bottlePhase == .unlocked)
        #expect(!model.isManualBottleEntry)

        #expect(model.confirmDoseFromSheet())
        #expect(model.bottlePhase == .taken)
        #expect(model.pillCount == 29)
    }

    @Test func bottleUnlockRespectsCapFailureAndAllowsManualFallback() async {
        let cap = MockCapService()
        cap.timings = .init(find: 0.01, connect: 0.01, giveUp: 0.03, unlockIdentify: 0.01, unlockOpen: 0.01, unlockTimeout: 0.02)
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(capService: cap, store: InMemorySpaceStore(), log: EventLog(fileURL: logURL))
        model.cap = CapInfo(pillCount: 30, batteryPercent: 100)
        model.debug.capBehaviour = .bluetoothOff

        model.triggerBottleTap(source: "long_press")
        await wait { model.bottlePhase == .failed(.bluetoothOff) }
        #expect(model.bottlePhase == .failed(.bluetoothOff))

        model.switchToManualDoseEntry()
        #expect(model.bottlePhase == .unlocked)
        #expect(model.isManualBottleEntry)
    }

    @Test func bottleTapWithoutPairedCapUsesManualEntry() {
        let model = makeModel()
        model.cap = nil
        model.triggerBottleTap(source: "long_press")
        #expect(model.bottlePhase == .unlocked)
        #expect(model.isManualBottleEntry)
    }

    @Test func undoingTodaysDoseRestoresPillCountAndClearsTimestamp() {
        let store = InMemorySpaceStore()
        let model = makeModel(store: store)
        model.finishOnboarding()
        let date = Date()

        #expect(model.confirmDoseFromSheet(at: date))
        #expect(model.pillCount == 29)
        #expect(model.hasRecordedDose(on: date))

        model.undoTodaysDose(at: date)
        #expect(model.pillCount == 30)
        #expect(!model.hasRecordedDose(on: date))
        #expect(model.bottlePhase == nil)
    }

    @Test func tapDeepLinkOpensHomeAndTriggersBottleSheet() async throws {
        let cap = MockCapService()
        cap.timings = .init(find: 0.01, connect: 0.01, giveUp: 0.03, unlockIdentify: 0.01, unlockOpen: 0.01, unlockTimeout: 0.02)
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(capService: cap, store: InMemorySpaceStore(), log: EventLog(fileURL: logURL))
        model.finishOnboarding()
        model.cap = CapInfo(pillCount: 30, batteryPercent: 100)

        let url = try #require(URL(string: "smartcap://tap"))
        model.handle(url: url)
        #expect(model.currentRoute == .home)
        await wait { model.bottlePhase == .unlocked }
        #expect(model.bottlePhase == .unlocked)
    }

    @Test func updatePillCountClampsAndPersists() {
        let store = InMemorySpaceStore()
        let model = makeModel(store: store)
        model.finishOnboarding()

        model.updatePillCount(250)
        #expect(model.pillCount == 180)
        #expect(store.saved?.pillCount == 180)

        model.updatePillCount(-5)
        #expect(model.pillCount == 0)
        #expect(store.saved?.pillCount == 0)
    }

    private func makeModel(store: InMemorySpaceStore = InMemorySpaceStore()) -> OnboardingModel {
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        return OnboardingModel(store: store, log: EventLog(fileURL: logURL))
    }

    @Test func startsAtWelcome() {
        let model = makeModel()
        #expect(model.currentRoute == .welcome)
        #expect(model.path.isEmpty)
    }

    @Test func scanPathRunsFromWelcomeToHome() {
        let model = makeModel()
        var visited: [Route] = [model.currentRoute]
        for _ in 0..<20 where model.currentRoute != .home {
            if model.isScanPresented {
                model.finishScan()
            } else {
                model.advance()
            }
            visited.append(model.currentRoute)
        }
        #expect(visited.contains(.scanReady))
        #expect(visited.contains(.scanComplete))
        #expect(visited.contains(.spot))
        #expect(visited.contains(.placeBottle))
        // Taking the recommendation never opens the 3D space.
        #expect(!visited.contains(.space))
        #expect(model.chosenSpotID == "kitchenTable")
        #expect(model.currentRoute == .home)
        #expect(model.isOnboardingComplete)
        #expect(model.scanSkipped == false)
    }

    @Test func skipPathGoesToRoomSuggestionThenHome() {
        let model = makeModel()
        model.path = Route.trail(to: .scanChoice)
        model.skipScan()
        #expect(model.currentRoute == .roomSuggestion)
        #expect(model.scanSkipped)
        model.advance()
        #expect(model.currentRoute == .home)
    }

    @Test func finishedOnboardingSurvivesRelaunch() {
        let store = InMemorySpaceStore()
        let first = makeModel(store: store)
        first.path = Route.trail(to: .placeBottle)
        first.advance()

        let relaunched = makeModel(store: store)
        #expect(relaunched.currentRoute == .home)
        #expect(relaunched.isOnboardingComplete)
        #expect(relaunched.routine.map(\.name) == first.routine.map(\.name))
    }

    @Test func resetReturnsToFirstLaunch() {
        let store = InMemorySpaceStore()
        let model = makeModel(store: store)
        model.path = Route.trail(to: .placeBottle)
        model.advance()
        model.reset()
        #expect(model.currentRoute == .welcome)
        #expect(model.isOnboardingComplete == false)
        #expect(store.saved == nil)
    }

    @Test(arguments: DebugDestination.allCases)
    func everyDebugDestinationIsReachable(destination: DebugDestination) {
        let model = makeModel()
        model.jump(to: destination)
        switch destination {
        case .welcome:
            #expect(model.path.isEmpty)
        case .scanning:
            #expect(model.isScanPresented && !model.isScanPaused)
        case .scanPaused:
            #expect(model.isScanPresented && model.isScanPaused)
        default:
            #expect(!model.path.isEmpty)
            #expect(!model.isScanPresented)
        }
    }

    // MARK: Pairing

    private func makePairingModel(_ behaviour: CapBehaviour) -> OnboardingModel {
        let cap = MockCapService()
        cap.timings = .init(find: 0.02, connect: 0.02, giveUp: 0.05)
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(capService: cap, store: InMemorySpaceStore(), log: EventLog(fileURL: logURL))
        model.debug.capBehaviour = behaviour
        model.path = Route.trail(to: .pairing)
        return model
    }

    /// Waits for the scripted cap to get somewhere, without a fixed sleep.
    private func wait(until condition: () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func pairingConnectsAndCarriesThePillCount() async {
        let model = makePairingModel(.success)
        model.pillCount = 28
        model.startPairing()
        #expect(model.pairingPhase == .connecting)
        await wait { model.pairingPhase == .connected }
        #expect(model.pairingPhase == .connected)
        #expect(model.cap?.pillCount == 28)
        #expect(model.cap?.batteryPercent == 100)
    }

    @Test func capThatIsNeverFoundEndsOnCantFind() async {
        let model = makePairingModel(.neverFound)
        model.startPairing()
        await wait { model.pairingPhase == .notFound }
        #expect(model.pairingPhase == .notFound)
        #expect(model.cap == nil)
    }

    @Test func bluetoothOffStaysOnConnectingWithItsOwnStatus() async {
        let model = makePairingModel(.bluetoothOff)
        model.startPairing()
        await wait { model.pairingStatus == .bluetoothOff }
        #expect(model.pairingPhase == .connecting)
        #expect(model.pairingStatus == .bluetoothOff)
    }

    @Test func cancellingReturnsToConnectAndStopsTheSearch() async {
        let model = makePairingModel(.success)
        model.startPairing()
        model.cancelPairing()
        try? await Task.sleep(for: .milliseconds(120))
        #expect(model.pairingPhase == .ready)
        #expect(model.cap == nil)
    }

    @Test func continuingWithoutACapMovesOn() {
        let model = makePairingModel(.success)
        model.continueWithoutCap()
        #expect(model.currentRoute == .medication)
        #expect(model.cap == nil)
    }

    // MARK: Medication, timing, routine

    @Test func medicationCanBeChangedAndCleared() {
        let model = makeModel()
        #expect(model.medication == .sertraline)
        model.toggleMedication(.sertraline)
        #expect(model.medication == nil)
        model.toggleMedication(Medication.all[1])
        #expect(model.medication == Medication.all[1])
    }

    @Test func changingTheTimeOfDaySwapsAnUntouchedRoutine() {
        let model = makeModel()
        model.selectDoseTime(.evening)
        #expect(model.routine.map(\.name) == ["Dinner", "Your dose", "Wind down", "Brush teeth", "Go to bed"])
        model.selectDoseTimeUnsure()
        #expect(model.doseTime == .morning)
        #expect(model.isDoseTimeUnsure)
        #expect(model.routine.map(\.name) == RoutineItem.seed().map(\.name))
    }

    @Test func changingTheTimeOfDayKeepsAnEditedRoutine() {
        let model = makeModel()
        model.addActivity(name: "Shower", room: .bathroom)
        model.selectDoseTime(.evening)
        #expect(model.routine.contains { $0.name == "Shower" })
        #expect(model.doseTime == .evening)
    }

    @Test func routineHoldsThreeToFiveActivities() {
        let model = makeModel()
        #expect(model.activityCount == 4)
        model.addActivity(name: "Shower", room: .bathroom)
        #expect(model.activityCount == 5)
        #expect(!model.canAddActivity)
        model.addActivity(name: "Get dressed", room: .bedroom)
        #expect(model.activityCount == 5)

        for item in model.routine.filter({ !$0.isDose }).prefix(3) {
            model.removeRoutineItem(item.id)
        }
        #expect(model.activityCount == 2)
        #expect(!model.hasEnoughActivities)
    }

    @Test func theDoseCanMoveButNotBeRemoved() throws {
        let model = makeModel()
        let dose = try #require(model.routine.first { $0.isDose })
        model.removeRoutineItem(dose.id)
        #expect(model.routine.contains { $0.isDose })

        model.moveRoutine(from: IndexSet(integer: 3), to: 0)
        #expect(model.routine.first?.isDose == true)
    }

    @Test func changingARoomDropsItsPin() throws {
        let model = makeModel()
        let coffee = try #require(model.routine.first { $0.name == "Coffee" })
        model.pins[coffee.id] = "kitchenTable"
        model.setRoom(.livingRoom, for: coffee.id)
        #expect(model.pins[coffee.id] == nil)
        #expect(model.routine.first { $0.id == coffee.id }?.room == .livingRoom)
    }

    // MARK: Scan

    private func makeScanModel() -> OnboardingModel {
        let script = ScanScript(scanningAt: 0.01, coachingAt: 0.02, readyAt: 0.03, autoCompleteAt: 0.06)
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(
            scanService: FakeScanService(script: script),
            store: InMemorySpaceStore(),
            log: EventLog(fileURL: logURL)
        )
        model.roomDoneCardDuration = 0.03
        return model
    }

    /// Taps "Next" each time a room finishes, until the last room is done.
    private func walkEveryRoom(_ model: OnboardingModel) async {
        for _ in 0..<400 where !model.scan.isFinished {
            if model.scan.isAwaitingNext {
                model.startNextRoom()
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func scanRoomsFollowTheRoutine() {
        let model = makeModel()
        #expect(model.scanRooms == [.bedroom, .bathroom, .kitchen])
        model.addActivity(name: "Wind down", room: .livingRoom)
        #expect(model.scanRooms == [.bedroom, .bathroom, .kitchen, .livingRoom])
    }

    @Test func scanWalksEveryRoomThenShowsTheFinishedModel() async {
        let model = makeScanModel()
        model.path = Route.trail(to: .scanHold)
        model.startScan()
        #expect(model.isScanPresented)
        #expect(model.scan.currentRoom == .bedroom)

        await walkEveryRoom(model)
        #expect(model.scan.completed == [.bedroom, .bathroom, .kitchen])

        // After the last room's "Done" card, the scan closes itself.
        await wait { !model.isScanPresented }
        #expect(!model.isScanPresented)
        #expect(model.currentRoute == .scanComplete)
        #expect(model.scannedRooms == [.bedroom, .bathroom, .kitchen])

        await model.buildSpace()
        #expect(model.space == .premade)
        model.advance()
        #expect(model.currentRoute == .spot)
    }

    @Test func theNextRoomWaitsForNext() async {
        let model = makeScanModel()
        model.roomDoneCardDuration = 0.2
        model.startScan()

        // Left alone, the room finishes itself, but the scan stays in it.
        await wait { model.scan.isAwaitingNext }
        #expect(model.scan.completed == [.bedroom])
        #expect(model.scan.currentRoom == .bedroom)
        #expect(model.scan.nextRoom == .bathroom)
        #expect(model.scan.celebratedRoom == .bedroom)
        #expect(model.scan.instruction == "Walk to the bathroom, then tap Next")

        try? await Task.sleep(for: .milliseconds(150))
        #expect(model.scan.currentRoom == .bedroom)
        #expect(model.scan.completed == [.bedroom])

        model.startNextRoom()
        #expect(model.scan.currentRoom == .bathroom)
        #expect(!model.scan.isAwaitingNext)
        #expect(model.scan.celebratedRoom == nil)
        #expect(model.scan.roomProgress == 0)
    }

    @Test func theDoneCardClearsItself() async {
        let model = makeScanModel()
        model.startScan()
        await wait { model.scan.celebratedRoom != nil }
        #expect(model.scan.celebratedRoom == .bedroom)
        await wait { model.scan.celebratedRoom == nil }
        #expect(model.scan.celebratedRoom == nil)
        #expect(model.scan.isAwaitingNext)
    }

    @Test func aRoomCannotBeFinishedBeforeItLooksGood() async {
        let model = makeScanModel()
        model.startScan()
        model.finishCurrentRoom()
        #expect(model.scan.completed.isEmpty)

        await wait { model.scan.canFinishRoom }
        #expect(model.scan.instruction == "Looks good")
        model.finishCurrentRoom()
        #expect(model.scan.completed == [.bedroom])
        #expect(model.scan.isAwaitingNext)
        // Finishing twice doesn't count the room twice.
        model.finishCurrentRoom()
        #expect(model.scan.completed == [.bedroom])

        model.startNextRoom()
        #expect(model.scan.currentRoom == .bathroom)
    }

    @Test func pausingKeepsFinishedRoomsAndRestartsTheCurrentOne() async {
        let model = makeScanModel()
        model.startScan()
        await wait { model.scan.completed.count == 1 }
        model.startNextRoom()
        model.pauseScan()
        #expect(model.isScanPaused)
        let pausedIn = model.scan.currentRoom
        #expect(pausedIn == .bathroom)

        try? await Task.sleep(for: .milliseconds(120))
        #expect(model.scan.completed.count == 1)

        model.resumeScan(restartingRoom: false)
        #expect(!model.isScanPaused)
        #expect(model.scan.currentRoom == pausedIn)
        #expect(!model.scan.canFinishRoom)
        await walkEveryRoom(model)
        #expect(model.scan.completed.count == 3)
    }

    @Test func pausingBetweenRoomsKeepsWaitingForNext() async {
        let model = makeScanModel()
        model.startScan()
        await wait { model.scan.isAwaitingNext }
        model.pauseScan()
        // "Next" does nothing while paused.
        model.startNextRoom()
        #expect(model.scan.currentRoom == .bedroom)

        model.resumeScan(restartingRoom: false)
        #expect(model.scan.isAwaitingNext)
        #expect(model.scan.completed == [.bedroom])

        // "Restart this room" between rooms scans the finished room again.
        model.pauseScan()
        model.resumeScan(restartingRoom: true)
        #expect(!model.scan.isAwaitingNext)
        #expect(model.scan.completed.isEmpty)
        #expect(model.scan.currentRoom == .bedroom)
    }

    @Test func aDeniedCameraHoldsTheScanAndCanSkipToARoomSuggestion() async {
        let model = makeScanModel()
        model.path = Route.trail(to: .scanHold)
        model.debug.simulateCameraDenied = true
        model.startScan()
        #expect(model.isScanPresented)
        #expect(model.scan.isBlockedByCamera)

        try? await Task.sleep(for: .milliseconds(150))
        #expect(model.scan.roomProgress == 0)
        #expect(model.scan.completed.isEmpty)
        #expect(!model.scan.canFinishRoom)

        // Access granted in Settings: the room starts from the beginning.
        model.debug.simulateCameraDenied = false
        model.refreshCameraAccess()
        #expect(!model.scan.isBlockedByCamera)
        await wait { model.scan.roomProgress > 0 }
        #expect(model.scan.roomProgress > 0)

        model.debug.simulateCameraDenied = true
        model.refreshCameraAccess()
        model.skipScanAfterCameraDenied()
        #expect(!model.isScanPresented)
        #expect(model.scanSkipped)
        #expect(model.currentRoute == .roomSuggestion)
    }

    @Test func redoingOneRoomReturnsWithoutProcessing() async {
        let model = makeScanModel()
        model.path = Route.trail(to: .space)
        model.startScan(redoing: .kitchen)
        #expect(model.scan.rooms == [.kitchen])
        // The other rooms stay built while this one starts again from nothing.
        #expect(model.scan.builtRooms == [.bedroom, .bathroom])
        #expect(model.scan.roomProgress == 0)
        await wait { model.scan.isFinished }
        #expect(model.scan.builtRooms.contains(.kitchen))
        model.finishScan()
        #expect(model.currentRoute == .space)
        // The 3D space replays this room's build once.
        #expect(model.rescannedRoomID == "kitchen")
    }

    @Test func resumingPreservesProgressWhileRestartingResetsIt() async {
        let script = ScanScript(scanningAt: 0.05, coachingAt: 0.15, readyAt: 0.25, autoCompleteAt: 0.6)
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(
            scanService: FakeScanService(script: script),
            store: InMemorySpaceStore(),
            log: EventLog(fileURL: logURL)
        )
        model.startScan()
        await wait { model.scan.roomProgress >= 0.5 }
        let progressBeforePause = model.scan.roomProgress
        model.pauseScan()

        model.resumeScan(restartingRoom: false)
        #expect(model.scan.roomProgress >= progressBeforePause)

        model.pauseScan()
        model.resumeScan(restartingRoom: true)
        #expect(model.scan.roomProgress == 0)
        #expect(!model.scan.canFinishRoom)
    }

    // MARK: Rooms for activities

    @Test(arguments: [
        ("Brush teeth", RoomKind.bathroom), ("Shower", .bathroom), ("Wash up", .bathroom),
        ("Breakfast", .kitchen), ("Coffee", .kitchen), ("Cooking dinner", .kitchen), ("Wash the dishes", .kitchen),
        ("Wake up", .bedroom), ("Go to bed", .bedroom), ("Get dressed", .bedroom),
        ("Watch TV", .livingRoom), ("Relax", .livingRoom), ("Wind down", .livingRoom),
        ("Walk the dog", .other), ("Get ready", .other), ("", .other),
    ])
    func activityNamesAreMatchedToRooms(name: String, room: RoomKind) {
        #expect(RoomKind.suggested(forActivityNamed: name) == room)
    }

    @Test func everyPresetIsMatchedToItsOwnRoom() {
        for time in DoseTime.allCases {
            for preset in time.presets {
                #expect(RoomKind.suggested(forActivityNamed: preset.name) == preset.room, "\(preset.name)")
            }
        }
    }

    @Test func aNewActivityGetsItsRoomFromItsName() {
        let model = makeModel()
        model.addActivity(name: "Take a shower")
        #expect(model.routine.last?.room == .bathroom)

        model.removeRoutineItem(model.routine.last!.id)
        model.addActivity(name: "Walk the dog")
        #expect(model.routine.last?.room == .other)
    }

    @Test func routineIsGroupedByRoomInScanOrderWithUnassignedLast() throws {
        let model = makeModel()
        model.addActivity(name: "Walk the dog")
        let groups = model.routineGroups
        #expect(groups.map(\.room) == [.bedroom, .bathroom, .kitchen, .other])
        #expect(groups.map(\.summary) == [
            "1 routine · Bedroom", "1 routine · Bathroom", "2 routines · Kitchen", "1 routine · Unassigned",
        ])
        // The dose is never in a room group.
        #expect(!groups.flatMap(\.items).contains { $0.isDose })
        // The scan still walks the rooms in the same order, leaving out the unassigned.
        #expect(model.scanRooms == [.bedroom, .bathroom, .kitchen])

        let dog = try #require(model.routine.first { $0.name == "Walk the dog" })
        let coffee = try #require(model.routine.first { $0.name == "Coffee" })
        model.moveActivities([dog.id, coffee.id], to: .livingRoom)
        #expect(model.routineGroups.map(\.summary) == [
            "1 routine · Bedroom", "1 routine · Bathroom", "2 routines · Living room", "1 routine · Kitchen",
        ])
        #expect(model.scanRooms == [.bedroom, .bathroom, .livingRoom, .kitchen])

        model.removeActivities([dog.id])
        #expect(model.routineGroups.first { $0.room == .livingRoom }?.items.map(\.name) == ["Coffee"])
    }

    @Test func scanRevealsObjectsAsProgressAdvances() async {
        let model = makeScanModel()
        model.startScan()
        await wait { model.scan.detectedObjectName != nil }
        #expect(model.scan.detectedObjectName != nil)
    }

    // MARK: Room suggestion (the skip path)

    @Test func seedRoutineSuggestsTheKitchen() {
        let suggestion = recommendRoom(routine: RoutineItem.seed())
        #expect(suggestion.room == .kitchen)
        #expect(suggestion.stop?.item.name == "Coffee")
        #expect(suggestion.title() == "Keep it in the kitchen")
        #expect(suggestion.message(for: .morning)
            == "Near where you have coffee, right before your dose. Somewhere you'll see it every morning.")
    }

    @Test func roomSuggestionSkipsTheBathroom() {
        let suggestion = recommendRoom(routine: RoutineItem.alternative())
        // Brush teeth is right before the dose; Get dressed, right after, is next.
        #expect(suggestion.skippedBathroom)
        #expect(suggestion.room == .bedroom)
        #expect(suggestion.stop?.offset == 1)
        #expect(suggestion.message(for: .morning).contains("Bathrooms get steamy"))
    }

    @Test func routineWalkGoesClosestFirstAlternatingSides() {
        let names = routineWalk(RoutineItem.seed()).map(\.item.name)
        #expect(names == ["Coffee", "Breakfast", "Brush teeth", "Wake up"])

        var doseFirst = RoutineItem.seed()
        doseFirst.move(fromOffsets: IndexSet(integer: 3), toOffset: 0)
        #expect(routineWalk(doseFirst).first?.item.name == "Wake up")
        #expect(routineWalk(doseFirst).first?.offset == 1)
    }

    @Test func savingTheSuggestedRoomFinishesOnTheSkipPath() {
        let store = InMemorySpaceStore()
        let model = makeModel(store: store)
        model.skipScan()
        model.saveSuggestedRoom()
        #expect(model.currentRoute == .home)
        #expect(model.scanSkipped)
        #expect(store.saved?.suggestedRoom == .kitchen)
    }

    @Test func trailsEndAtTheirRoute() {
        for route in Route.allCases where route != .welcome {
            #expect(Route.trail(to: route).last == route)
        }
    }

    @Test func seedRoutinePutsCoffeeRightBeforeTheDose() throws {
        let routine = RoutineItem.seed()
        let dose = try #require(routine.firstIndex { $0.isDose })
        #expect(routine[dose - 1].name == "Coffee")
        #expect(routine[dose - 1].room == .kitchen)
    }
}

@Suite("Dollhouse camera")
struct OrthoCameraTests {
    private let viewSize = CGSize(width: 400, height: 800)

    private func overview(yaw: Double = .pi / 4) -> OrthoCamera {
        let space = SpaceModel.premade
        let points = space.rooms.flatMap { room in
            room.floor.flatMap { [SIMD3($0.x, 0, $0.z), SIMD3($0.x, 1, $0.z)] }
        }
        return .fitting(points, yaw: yaw, in: CGRect(x: 20, y: 200, width: 360, height: 400), viewSize: viewSize)
    }

    @Test func fittingKeepsEveryPointInsideTheRect() {
        let rect = CGRect(x: 20, y: 200, width: 360, height: 400)
        for turn in 0..<4 {
            let camera = overview(yaw: .pi / 4 + Double(turn) * .pi / 2)
            for room in SpaceModel.premade.rooms {
                for corner in room.floor {
                    let point = camera.project(SIMD3(corner.x, 0, corner.z))
                    #expect(rect.insetBy(dx: -0.5, dy: -0.5).contains(point))
                }
            }
        }
    }

    @Test func quarterTurnsKeepTheSameZoom() {
        let first = overview().pointsPerMetre
        let turned = overview(yaw: .pi / 4 + .pi / 2).pointsPerMetre
        #expect(abs(first - turned) < 0.001)
    }

    @Test func projectingThenUnprojectingReturnsTheSamePoint() throws {
        let camera = overview()
        let original = SIMD3(6.4, 0.75, 2.05)
        let onScreen = camera.project(original)
        let back = try #require(camera.unproject(onScreen, toHeight: 0.75))
        #expect(simd_distance(original, back) < 0.0001)
    }

    @Test func tappingTheKitchenTableFindsIt() {
        let camera = overview()
        let tableTop = camera.project(SIMD3(6.4, 0.75, 2.05))
        let hit = SpaceModel.premade.hit(from: camera.rayOrigin(through: tableTop), direction: -camera.back)
        #expect(hit == SpaceHit(roomID: "kitchen", objectID: "kitchenTable"))
    }

    @Test func tappingBareFloorFindsTheRoom() {
        let camera = overview()
        // A patch of living-room floor with no furniture between it and the camera.
        let floor = camera.project(SIMD3(3.4, 0, 4.4))
        let hit = SpaceModel.premade.hit(from: camera.rayOrigin(through: floor), direction: -camera.back)
        #expect(hit == SpaceHit(roomID: "livingRoom", objectID: nil))
    }

    @Test func tappingOutsideTheApartmentFindsNothing() {
        let camera = overview()
        let hit = SpaceModel.premade.hit(from: camera.rayOrigin(through: CGPoint(x: 5, y: 5)), direction: -camera.back)
        #expect(hit == nil)
    }
}

@MainActor
@Suite("3D space")
struct SpaceFlowTests {
    private func makeModel() -> OnboardingModel {
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(store: InMemorySpaceStore(), log: EventLog(fileURL: logURL))
        model.ensureSpace()
        return model
    }

    @Test func anyRoomInTheSpaceCanBeOpened() {
        let model = makeModel()
        model.focusRoom("garage")
        #expect(model.focusedRoomID == nil)
        model.focusRoom("livingRoom")
        #expect(model.focusedRoomID == "livingRoom")
        model.unfocusRoom()
        #expect(model.focusedRoomID == nil)
    }

    @Test func seedRoutineRecommendsTheKitchenTable() throws {
        let model = makeModel()
        let recommendation = try #require(model.spotRecommendation)
        #expect(recommendation.object.id == "kitchenTable")
        #expect(recommendation.room.kind == .kitchen)
        #expect(recommendation.title() == "Keep it on the kitchen table")
        #expect(recommendation.reason(for: .morning)
            == "It's in your kitchen, near where you have coffee, right before your dose.")
    }

    @Test func recommendationSkipsTheBathroomAndSaysSo() throws {
        let model = makeModel()
        model.loadAlternativeRoutine()
        let recommendation = try #require(model.spotRecommendation)
        // Brush teeth is right before the dose; Get dressed, right after, is next.
        #expect(recommendation.room.kind == .bedroom)
        #expect(recommendation.object.id == "nightstand")
        #expect(recommendation.reason(for: .morning).contains("Bathrooms get steamy"))
    }

    @Test func theBestSpotComesFirstThenTheOthersWithoutWarnings() {
        let model = makeModel()
        let options = model.spotOptions
        #expect(options.first?.object.id == "kitchenTable")
        // Nearest the dose first: the rest of the kitchen, then the bedroom, then rooms the routine skips.
        #expect(options.map(\.object.id) == ["kitchenTable", "farCounter", "nightstand", "dresser", "sideTable", "tvUnit"])
        #expect(options.allSatisfy { $0.object.flags.isEmpty })
        #expect(options[1].summary == "Kitchen · where you have coffee")

        model.showSpot()
        model.useSpot("nightstand")
        #expect(model.chosenSpotID == "nightstand")
        #expect(model.keptSuggestion == false)
        #expect(model.currentRoute == .placeBottle)
        #expect(model.path.suffix(2) == [.spot, .placeBottle])
    }

    @Test func aWarnedSurfaceIsNeverRecommended() throws {
        // A kitchen whose only surface is the counter by the stove.
        var space = SpaceModel.premade
        space.objects.removeAll { $0.roomId == "kitchen" && $0.id != "stoveCounter" }
        let moved = try #require(recommendSpot(routine: RoutineItem.seed(), space: space))
        #expect(moved.object.flags.isEmpty)
        #expect(moved.room.kind != .kitchen)

        // With nothing but warned surfaces anywhere, there is no recommendation.
        space.objects.removeAll { $0.flags.isEmpty }
        #expect(recommendSpot(routine: RoutineItem.seed(), space: space) == nil)

        // Whatever the routine, the pick never carries a warning.
        for routine in [RoutineItem.seed(), RoutineItem.alternative()] + DoseTime.allCases.map({ $0.defaultRoutine() }) {
            let pick = try #require(recommendSpot(routine: routine, space: .premade))
            #expect(pick.object.isBottleSafe && pick.object.flags.isEmpty)
        }
    }

    @Test func usingTheRecommendedSpotGoesStraightToTheInstruction() {
        let model = makeModel()
        model.showSpot()
        #expect(model.currentRoute == .spot)
        model.useRecommendedSpot()
        #expect(model.chosenSpotID == "kitchenTable")
        #expect(model.keptSuggestion == true)
        #expect(model.currentRoute == .placeBottle)
        #expect(model.placementInstruction == "Put your bottle on the kitchen table in your kitchen")
        // Back goes to the recommendation.
        #expect(model.path.suffix(2) == [.spot, .placeBottle])
    }

    @Test func choosingADifferentSpotStartsWithTheBottleOffEverySurface() {
        let model = makeModel()
        model.setBottleSpot("kitchenTable")
        model.showSpot()
        model.chooseDifferentSpot()
        #expect(model.currentRoute == .space)
        #expect(model.chosenSpotID == nil)

        // "Keep it here" does nothing until the bottle is somewhere.
        model.confirmBottleSpot()
        #expect(model.currentRoute == .space)

        model.setBottleSpot("nightstand")
        model.confirmBottleSpot()
        #expect(model.currentRoute == .placeBottle)
        #expect(model.keptSuggestion == false)
        #expect(model.placementInstruction == "Put your bottle on the nightstand in your bedroom")
        // Back returns to the 3D space, where the bottle still is, not to the recommendation.
        #expect(model.path.suffix(3) == [.spot, .space, .placeBottle])
        model.path.removeLast()
        #expect(model.currentRoute == .space)
        #expect(model.chosenSpotID == "nightstand")
    }

    @Test func warnedSpotsAreFlaggedBeforeTheyAreKept() {
        let model = makeModel()
        model.setBottleSpot("kitchenTable")
        #expect(model.chosenSpotWarning == nil)
        model.setBottleSpot("vanity")
        #expect(model.chosenSpotWarning?.risk.contains("humidity") == true)
        model.setBottleSpot("stoveCounter")
        #expect(model.chosenSpotWarning?.risk.contains("heat") == true)
    }

    @Test func placementTipsGoAwayOnceTheActionIsDone() {
        let model = makeModel()
        #expect(!model.placementTips.hasOpenedRoom)
        #expect(!model.placementTips.hasPlacedBottle)
        model.focusRoom("kitchen")
        #expect(model.placementTips.hasOpenedRoom)
        #expect(!model.placementTips.hasPlacedBottle)
        model.setBottleSpot("kitchenTable")
        #expect(model.placementTips.hasPlacedBottle)
    }

    @Test func seeYourSpotWaitsForEveryActivity() throws {
        let model = makeModel()
        #expect(model.roomsToPlace == ["bedroom", "bathroom", "kitchen"])
        #expect(!model.areAllActivitiesPlaced)

        for item in model.routine where !item.isDose {
            model.pins[item.id] = "anything"
        }
        #expect(model.isRoomComplete("kitchen"))
        #expect(model.areAllActivitiesPlaced)

        let coffee = try #require(model.routine.first { $0.name == "Coffee" })
        model.pins[coffee.id] = nil
        #expect(!model.isRoomComplete("kitchen"))
        #expect(!model.areAllActivitiesPlaced)
    }
}

@Suite("Snapping")
struct SnapTrackerTests {
    private let table = SnapTarget(id: "table", point: CGPoint(x: 200, y: 300))
    private let counter = SnapTarget(id: "counter", point: CGPoint(x: 290, y: 300))

    @Test func snapsInsideSixtyFourPointsAndNotBefore() {
        var tracker = SnapTracker()
        var changed = tracker.update(bottle: CGPoint(x: 200, y: 370), targets: [table])
        #expect(!changed)
        #expect(tracker.snappedID == nil)
        changed = tracker.update(bottle: CGPoint(x: 200, y: 360), targets: [table])
        #expect(changed)
        #expect(tracker.snappedID == "table")
    }

    @Test func holdsUntilPastEightyPoints() {
        var tracker = SnapTracker()
        _ = tracker.update(bottle: CGPoint(x: 200, y: 310), targets: [table])
        // Between 64 and 80 points away it stays snapped: no flicker at the edge.
        var changed = tracker.update(bottle: CGPoint(x: 200, y: 375), targets: [table])
        #expect(!changed)
        #expect(tracker.snappedID == "table")
        changed = tracker.update(bottle: CGPoint(x: 200, y: 385), targets: [table])
        #expect(changed)
        #expect(tracker.snappedID == nil)
    }

    @Test func hopsToANeighbourOnlyWhenClearlyCloser() {
        var tracker = SnapTracker()
        _ = tracker.update(bottle: CGPoint(x: 200, y: 300), targets: [table, counter])
        #expect(tracker.snappedID == "table")
        // Halfway between the two: stays put.
        var changed = tracker.update(bottle: CGPoint(x: 248, y: 300), targets: [table, counter])
        #expect(!changed)
        #expect(tracker.snappedID == "table")
        // Clearly nearer the counter: hops across.
        changed = tracker.update(bottle: CGPoint(x: 262, y: 300), targets: [table, counter])
        #expect(changed)
        #expect(tracker.snappedID == "counter")
    }

    @Test func nothingSnapsWithNoTargets() {
        var tracker = SnapTracker()
        _ = tracker.update(bottle: CGPoint(x: 200, y: 300), targets: [table])
        let changed = tracker.update(bottle: CGPoint(x: 200, y: 300), targets: [])
        #expect(changed)
        #expect(tracker.snappedID == nil)
    }
}

@MainActor
@Suite("Pinning")
struct PinningTests {
    private func makeModel() -> OnboardingModel {
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(store: InMemorySpaceStore(), log: EventLog(fileURL: logURL))
        model.ensureSpace()
        return model
    }

    @Test func pinningMovingAndUndoing() throws {
        let model = makeModel()
        let coffee = try #require(model.routine.first { $0.name == "Coffee" })

        model.setPin("kitchenTable", for: coffee.id)
        #expect(model.pins[coffee.id] == "kitchenTable")

        model.setPin("farCounter", for: coffee.id)
        #expect(model.pins[coffee.id] == "farCounter")
        model.undoLastPin()
        #expect(model.pins[coffee.id] == "kitchenTable")

        model.setPin(nil, for: coffee.id)
        #expect(model.pins[coffee.id] == nil)
        model.undoLastPin()
        #expect(model.pins[coffee.id] == "kitchenTable")
    }

    @Test func aRoomIsDoneWhenEveryActivityIsPlacedOrItIsSkipped() throws {
        let model = makeModel()
        let kitchen = model.activities(inRoom: "kitchen")
        #expect(kitchen.map(\.name) == ["Coffee", "Breakfast"])
        model.setPin("kitchenTable", for: kitchen[0].id)
        #expect(!model.isRoomComplete("kitchen"))
        model.setPin("kitchenTable", for: kitchen[1].id)
        #expect(model.isRoomComplete("kitchen"))

        #expect(!model.isRoomComplete("bathroom"))
        model.focusRoom("bathroom")
        model.skipRoom("bathroom")
        #expect(model.isRoomComplete("bathroom"))
        #expect(model.focusedRoomID == nil)
    }

    @Test func everyRoomInThePremadeApartmentHasSomewhereToPutABottle() {
        let model = makeModel()
        for room in SpaceModel.premade.rooms {
            #expect(!model.bottleSafeObjects(inRoom: room.id).isEmpty)
        }
        #expect(model.bottleSafeObjects(inRoom: "bathroom").map(\.id) == ["vanity"])
    }
}

@Suite("Surfaces under the bottle")
struct SurfacePickingTests {
    private let space = SpaceModel.premade
    private let down = SIMD3<Double>(0, -1, 0)

    @Test func aboveATableLandsOnItsTop() throws {
        let surface = try #require(space.surface(from: SIMD3(6.4, 10, 2.05), direction: down))
        #expect(surface.objectID == "kitchenTable")
        #expect(abs(surface.point.y - 0.75) < 0.0001)
    }

    @Test func aboveBareFloorLandsOnTheFloor() throws {
        let surface = try #require(space.surface(from: SIMD3(4.2, 10, 4.6), direction: down))
        #expect(surface.objectID == nil)
        #expect(abs(surface.point.y) < 0.0001)
    }

    @Test func lookingAtTheSideOfACabinetStillLandsOnItsTop() throws {
        // A level line of sight from the south, into the front of the far counter.
        let surface = try #require(space.surface(from: SIMD3(5.42, 0.4, 3), direction: SIMD3(0, 0, -1)))
        #expect(surface.objectID == "farCounter")
        #expect(abs(surface.point.y - 0.9) < 0.0001)
        #expect(abs(surface.point.x - 5.42) < 0.0001)
    }

    @Test func topDownAndDollhouseCamerasBothFindTheTable() {
        for pitch in [OrthoCamera.defaultPitch, Double.pi / 2] {
            let points = space.rooms.flatMap { room in room.floor.map { SIMD3($0.x, 0, $0.z) } }
            let camera = OrthoCamera.fitting(
                points, yaw: .pi / 2, pitch: pitch,
                in: CGRect(x: 20, y: 200, width: 360, height: 400), viewSize: CGSize(width: 400, height: 800)
            )
            let onScreen = camera.project(SIMD3(6.4, 0.75, 2.05))
            let surface = space.surface(from: camera.rayOrigin(through: onScreen), direction: -camera.back)
            #expect(surface?.objectID == "kitchenTable")
        }
    }
}

@MainActor
@Suite("Model materials")
struct EdgedMaterialTests {
    /// Renders one square face head-on, on a white background, and reads two
    /// pixels: the middle of the face, and one on its edge.
    private func render(_ configure: (EdgedMaterial) -> Void) throws -> (centre: SIMD3<Double>, edge: SIMD3<Double>) {
        let scene = SCNScene()
        scene.background.contents = UIColor.white

        let material = EdgedMaterial(fill: UIColor(white: 0.5, alpha: 1), edge: .black, edgePoints: 6)
        material.setDisplayScale(1)
        material.setFlat(true)
        configure(material)
        let plane = SCNPlane(width: 2, height: 2)
        plane.materials = [material.material]
        scene.rootNode.addChildNode(SCNNode(geometry: plane))

        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.usesOrthographicProjection = true
        camera.camera?.orthographicScale = 2
        camera.position = SCNVector3(0, 0, 10)
        scene.rootNode.addChildNode(camera)

        let device = try #require(MTLCreateSystemDefaultDevice())
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        let size = 200
        let image = renderer.snapshot(atTime: 0, with: CGSize(width: size, height: size), antialiasingMode: .none)
        let cgImage = try #require(image.cgImage)

        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        let context = try #require(CGContext(
            data: &pixels, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))

        func pixel(_ x: Int, _ y: Int) -> SIMD3<Double> {
            let index = (y * size + x) * 4
            return SIMD3(Double(pixels[index]), Double(pixels[index + 1]), Double(pixels[index + 2])) / 255
        }
        // The face covers the middle half of the picture, so its left edge is a quarter of the way in.
        return (pixel(size / 2, size / 2), pixel(size / 4 + 2, size / 2))
    }

    @Test func aSolidFaceIsFilledWithADarkEdge() throws {
        let solid = try render { _ in }
        #expect(solid.centre.x < 0.85, "the grey fill should show, not the white background")
        #expect(solid.edge.x < 0.3, "the edge should be drawn dark")
    }

    @Test func outlineOnlyLeavesTheFillOutButKeepsTheEdge() throws {
        let outline = try render { $0.setOutlineOnly(true) }
        #expect(outline.centre.x > 0.95, "the background should show through the middle")
        #expect(outline.edge.x < 0.75, "the edge should still be drawn")
    }

    @Test func aTintTurnsTheFillBlueAndFadesBack() throws {
        let blue = UIColor(red: 0.22, green: 0.5, blue: 0.98, alpha: 1)
        let tinted = try render { $0.setTint(blue, amount: 1) }
        #expect(tinted.centre.z - tinted.centre.x > 0.15, "the fill should be clearly blue")

        let plain = try render { $0.setTint(blue, amount: 0) }
        #expect(abs(plain.centre.z - plain.centre.x) < 0.03, "with no tint the fill is grey again")
    }
}
