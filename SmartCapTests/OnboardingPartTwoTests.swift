import Foundation
import Testing
@testable import SmartCap

/// Place your dose, the anchor time, pairing, the fit check, and the stages
/// after a room's scan (milestones 4 to 9).
@MainActor
@Suite("Dose placement, cap setup and AR stages")
struct OnboardingPartTwoTests {
    private func makeModel(dorm: Bool = false) -> OnboardingModel {
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(store: InMemorySpaceStore(), log: EventLog(fileURL: logURL))
        model.prefillSetup(dorm: dorm)
        return model
    }

    // MARK: Place your dose

    @Test func placingTheDoseSetsTheTimeAnchor() {
        let model = makeModel()
        #expect(model.setup.dosePosition == nil)
        model.placeDose(at: 3)
        #expect(model.setup.routine.map(\.name) == ["Wake up", "Brush teeth", "Coffee", "Your dose", "Breakfast"])
        #expect(model.timeAnchor?.entry.name == "Coffee")
        #expect(model.timeAnchor?.relation == .before)
        #expect(model.dosePlacementSentence == "You'll take it after having coffee, in the kitchen.")
        #expect(!model.isDoseAnchorInBathroom)
    }

    @Test func aBathroomNeighbourGetsTheSteamNote() {
        let model = makeModel()
        model.placeDose(at: 2)
        #expect(model.timeAnchor?.entry.name == "Brush teeth")
        #expect(model.isDoseAnchorInBathroom)
        #expect(model.dosePlacementSentence == "You'll take it after brushing your teeth, in the bathroom.")
    }

    @Test func aDoseThatComesFirstLooksAtTheActivityAfterIt() {
        let model = makeModel()
        model.placeDose(at: 0)
        #expect(model.timeAnchor?.entry.name == "Wake up")
        #expect(model.timeAnchor?.relation == .after)
        #expect(model.dosePlacementSentence == "You'll take it before waking up, in the bedroom.")
    }

    @Test func movingTheDoseAsksTheTimeAgain() {
        let model = makeModel()
        model.placeDose(at: 3)
        model.saveAnchor(usual: ClockTime(8), weekend: nil, unsure: false)
        #expect(model.setup.scheduleAnchor != nil)
        model.placeDose(at: 4)
        #expect(model.timeAnchor?.entry.name == "Breakfast")
        #expect(model.setup.scheduleAnchor == nil)
    }

    @Test func reorderingActivitiesKeepsTheDosesPosition() {
        let model = makeModel()
        model.placeDose(at: 3)
        model.moveActivity(from: 0, to: 1)
        #expect(model.setup.routine.map(\.name) == ["Brush teeth", "Wake up", "Coffee", "Your dose", "Breakfast"])
    }

    // MARK: The anchor time

    @Test func theQuestionNamesTheAnchor() {
        #expect(AnchorCopy.question(for: "Coffee") == "When do you usually have coffee?")
        #expect(AnchorCopy.question(for: "Brush teeth") == "When do you usually brush your teeth?")
        #expect(AnchorCopy.question(for: "Stretch") == "When do you usually stretch?")
        #expect(AnchorCopy.question(for: "Journal time") == "When is \u{201C}Journal time\u{201D} usually?")
    }

    @Test func thePrefillFollowsThePresetTable() {
        #expect(AnchorCopy.prefill(for: "Coffee", timeOfDay: .morning) == ClockTime(8))
        #expect(AnchorCopy.prefill(for: "Brush teeth", timeOfDay: .morning) == ClockTime(7, 15))
        #expect(AnchorCopy.prefill(for: "Brush teeth", timeOfDay: .night) == ClockTime(22, 30))
        #expect(AnchorCopy.prefill(for: "Go to bed", timeOfDay: .night) == ClockTime(23))
        #expect(AnchorCopy.prefill(for: "Stretch", timeOfDay: .morning) == ClockTime(8))
        #expect(AnchorCopy.prefill(for: "Stretch", timeOfDay: .night) == ClockTime(22))
    }

    @Test func savingTheAnchorGivesTheSeedWindow() throws {
        let model = makeModel()
        model.placeDose(at: 3)
        model.saveAnchor(usual: ClockTime(8), weekend: ClockTime(9), unsure: true)
        let anchor = try #require(model.setup.scheduleAnchor)
        #expect(anchor.confidence == .unsure)
        #expect(anchor.weekendTime == ClockTime(9))
        var parts = DateComponents()
        (parts.year, parts.month, parts.day) = (2026, 1, 14) // A Wednesday.
        let day = try #require(Calendar.current.date(from: parts))
        let schedule = try #require(model.schedule(on: day))
        #expect(ScheduleEngine.reminderSentence(for: schedule)
            == "We'll remind you around 8:20 if you haven't taken it. Your window closes at 10:00.")
        // The earlier screens still get the routine, with the dose where it was put.
        #expect(model.routine.map(\.name) == ["Wake up", "Brush teeth", "Coffee", "Your dose", "Breakfast"])
        #expect(model.routine.map(\.id) == model.setup.routine.map(\.id))
    }

    @Test func theRoutineGoesStraightToTheCap() {
        let model = makeModel()
        model.path = Route.trail(to: .routineList)
        model.advance()
        #expect(model.currentRoute == .addCap)
    }

    @Test func theTrustedContactFromHomeGoesBackHome() {
        let model = makeModel()
        model.path = [.home, .trustedContact]
        model.advance()
        #expect(model.currentRoute == .home)
    }

    @Test func finishingSetupFillsTheGapsAndGoesHome() {
        let model = makeModel()
        model.prefillSetup(dorm: false)
        // The routine list always places the dose.
        model.ensureDoseInRoutine()
        model.path = Route.trail(to: .capTutorial)
        model.finishSetup()
        #expect(model.currentRoute == .home)
        #expect(model.isOnboardingComplete)
        #expect(model.setup.treatmentStartDate != nil)
        #expect(model.setup.scheduleAnchor != nil)
    }

    @Test func theDoseRowCanBeDraggedInTheRoutine() {
        let model = makeModel()
        model.setup.routine = [.activity("Wake up", in: "bedroom"), .activity("Coffee", in: "kitchen")]
        model.ensureDoseInRoutine()
        #expect(model.setup.routine.map(\.name) == ["Wake up", "Your dose", "Coffee"])
        model.moveRoutineEntry(from: 1, to: 2)
        #expect(model.setup.routine.map(\.name) == ["Wake up", "Coffee", "Your dose"])
    }

    @Test func aStepTakesItsMedicationWithItWhenMoved() {
        let model = makeModel()
        model.setup.routine = [.activity("Wake up", in: "bedroom"), .activity("Coffee", in: "kitchen"), .activity("Shower", in: "bathroom")]
        model.placeDose(at: 2)
        #expect(model.setup.routine.map(\.name) == ["Wake up", "Coffee", "Your dose", "Shower"])
        model.moveStep(from: 1, to: 2)
        #expect(model.setup.routine.map(\.name) == ["Wake up", "Shower", "Coffee", "Your dose"])
        model.moveStep(from: 2, to: 0)
        #expect(model.setup.routine.map(\.name) == ["Coffee", "Your dose", "Wake up", "Shower"])
    }

    // MARK: Pairing and the fit check

    @Test func pairingFollowsTheDebugOutcome() {
        let model = makeModel()
        model.searchForCap()
        #expect(model.capSetup.step == .searching)
        model.capSearchFinished()
        #expect(model.capSetup.step == .available)
        #expect(model.capSetup.found.map(\.serial) == ["SC-0042-KT"])
        model.setCapStep(.pairing)
        model.capPairingFinished()
        #expect(model.capSetup.step == .paired)
        #expect(model.cap?.pillCount == 30)

        model.debug.capFlow.search = .neverFound
        model.capSearchFinished()
        #expect(model.capSetup.step == .cantFind)
        model.debug.capFlow.search = .several
        model.capSearchFinished()
        #expect(model.capSetup.found.count == 3)

        model.debug.capFlow.bluetoothOff = true
        model.searchForCap()
        #expect(model.capSetup.step == .bluetoothOff)
        model.returnedFromSettings()
        #expect(model.capSetup.step == .searching)

        model.debug.capFlow.pairingFails = true
        model.setCapStep(.pairing)
        model.capPairingFinished()
        #expect(model.capSetup.step == .failed)
    }

    @Test func aCountMismatchCanGoEitherWay() {
        let model = makeModel()
        model.debug.capFlow.countMismatch = true
        model.fitCheckFinished()
        #expect(model.capSetup.fit == .on)
        #expect(model.capSetup.capCount == 27)
        #expect(model.hasCountMismatch)
        model.keepEnteredCount()
        #expect(!model.hasCountMismatch)
        #expect(model.setup.bottleCount == 30)

        model.fitCheckFinished()
        model.useCapCount()
        #expect(model.setup.bottleCount == 27)
        #expect(!model.hasCountMismatch)
    }

    @Test func twoFailedFitTriesOfferSkipping() {
        let model = makeModel()
        model.debug.capFlow.fit = .notTight
        model.fitCheckFinished()
        #expect(model.capSetup.fit == .notTight)
        #expect(!model.canSkipFit(.notTight))
        model.fitCheckFinished()
        #expect(model.canSkipFit(.notTight))
        model.skipFitCheck()
        #expect(model.setup.capSetupUnfinished == true)
        #expect(model.currentRoute == .capTutorial)
    }

    @Test func aTutorialOpenNeverCountsAsADose() {
        let model = makeModel()
        let before = model.dose.state
        model.path = Route.trail(to: .capTutorial)
        model.capSetup.tutorial = 1
        model.fireCapOpened()
        #expect(model.capSetup.tutorial == 2)
        model.fireCapClosed()
        #expect(model.capSetup.tutorialClosed)
        #expect(model.dose.state == before)
    }

    @Test func settingUpLaterLeavesNoCap() {
        let model = makeModel()
        model.path = Route.trail(to: .addCap)
        model.setUpCapLater()
        #expect(model.cap == nil)
        #expect(model.setup.capSetupUnfinished == true)
        #expect(model.currentRoute == .home)
        #expect(!model.path.contains(.addCap))
    }

    // MARK: After a room's scan

    /// A model with the dose placed and the time set, mid-scan.
    private func scanningModel(dorm: Bool = false) -> OnboardingModel {
        let model = makeModel(dorm: dorm)
        model.placeDose(at: 3)
        model.saveAnchor(usual: dorm ? ClockTime(22, 30) : ClockTime(8), weekend: nil, unsure: false)
        model.debug.fakeAR = true
        model.debug.askWhichFurniture = .never
        return model
    }

    @Test func theSeedWalkPinsTheRoutineThenShowsTheGhostInTheKitchen() throws {
        let model = scanningModel()
        #expect(model.scanRooms == [.bedroom, .bathroom, .kitchen])
        #expect(model.spotSuggestion?.objectId == "kitchenTable")

        // Bedroom: one activity, no ghost.
        model.scanStage = .confirm(.bedroom)
        model.confirmRoom()
        #expect(model.scanStage == .arRoutine(.bedroom))
        #expect(model.ar.activityIds.count == 1)
        model.arConfirmPin()
        #expect(model.scanStage == .scanning)
        let wake = try #require(model.setup.activities.first)
        #expect(model.pins[wake.id] == "nightstand")
        #expect(model.pinSources[wake.id] == .arAutoAccepted)

        // Kitchen: coffee and breakfast, then the dose.
        model.scanStage = .confirm(.kitchen)
        model.confirmRoom()
        #expect(model.ar.activityIds.count == 2)
        model.arConfirmPin()
        model.arConfirmPin()
        #expect(model.scanStage == .arDose(.kitchen))
        #expect(model.ar.dose == .intro)
        #expect(model.doseCardLine == "Right after coffee · around 8:10")
        model.arShowGhost()
        #expect(model.ar.dose == .ghost)
        #expect(model.ghostReason == "Right where you have coffee")
        model.arKeepDose()
        #expect(model.chosenSpotID == "kitchenTable")
        #expect(model.bottleSpotSource == .arGhostAccepted)
        #expect(model.currentPlan.bottleSpot?.source == .arGhostAccepted)
        model.arBottleThere(true)
        #expect(model.bottlePlacedPhysically)
        #expect(model.scanStage == .scanning)
        // The ghost only ever appears once.
        #expect(!model.shouldShowDoseGhost(in: "kitchen"))
    }

    @Test func theFurnitureStripLetsThePinBeMatchedByHand() throws {
        let model = scanningModel()
        model.debug.askWhichFurniture = .always
        model.scanStage = .confirm(.kitchen)
        model.confirmRoom()
        model.arConfirmPin()
        let strip = try #require(model.ar.strip)
        #expect(strip.selected == "kitchenTable")
        #expect(Set(strip.options) == ["kitchenTable", "farCounter", "stoveCounter"])
        #expect(!strip.autoAccepts)
        model.arChooseFurniture("farCounter")
        model.arAcceptFurniture(automatically: false)
        let coffee = try #require(model.setup.activities.first { $0.name == "Coffee" })
        #expect(model.pins[coffee.id] == "farCounter")
        #expect(model.pinSources[coffee.id] == .ar)
        #expect(model.ar.index == 1)
    }

    @Test func movingTheGhostToAFlaggedSurfaceIsAllowedAndRecorded() {
        let model = scanningModel()
        model.debug.askWhichFurniture = .always
        model.beginARDose(in: .kitchen)
        model.arShowGhost()
        model.arMoveDose()
        #expect(model.ar.dose == .moving)
        model.arDropDose()
        #expect(model.ar.dose == .dropped)
        model.arChooseFurniture("stoveCounter")
        model.arAcceptFurniture(automatically: false)
        #expect(model.ar.dose == .ghost)
        #expect(model.ghostReason.contains("stove"))
        model.arKeepDose()
        #expect(model.chosenSpotID == "stoveCounter")
        #expect(model.bottleSpotSource == .arMoved)
        #expect(model.bottleFlaggedOverride)
    }

    @Test func decidingLaterLeavesTheSpotToTheEditor() {
        let model = scanningModel()
        model.beginARDose(in: .kitchen)
        model.arShowGhost()
        model.arDecideLater()
        #expect(model.chosenSpotID == nil)
        #expect(model.scanStage == .scanning)
        #expect(model.suggestedSpotName == "kitchen table")
        model.useSuggestedSpot()
        #expect(model.bottleSpotSource == .editorGhost)
    }

    @Test func aBathroomAnchorPutsTheGhostInTheDormRoom() {
        // Dinner · Kitchenette → Wind down → Brush teeth · Bathroom → [dose] → Go to bed.
        let model = scanningModel(dorm: true)
        #expect(model.timeAnchor?.entry.name == "Brush teeth")
        #expect(model.spotSuggestion?.objectId == "dormNightstand")
        #expect(model.shouldShowDoseGhost(in: "dormRoom"))
        #expect(!model.shouldShowDoseGhost(in: "bathroom"))
        #expect(model.planSpace.rooms.map(\.id) == ["dormRoom", "bathroom", "kitchenette"])
        #expect(model.roomSuggestionCopy?.body == "On the nightstand, right after you brush your teeth.")
    }

    // MARK: The editor

    @Test func aBottleOnAnotherActivitysSurfaceOffersTheReorder() throws {
        let model = scanningModel()
        let wake = try #require(model.setup.activities.first)
        let coffee = try #require(model.setup.activities.first { $0.name == "Coffee" })
        model.pins = [wake.id: "nightstand", coffee.id: "kitchenTable"]
        model.ensureSpace()
        model.setBottleSpot("kitchenTable")
        #expect(model.reorderSuggestion == nil)
        model.setBottleSpot("nightstand")
        #expect(model.bottleSpotSource == .editorDragged)
        #expect(model.reorderSuggestion?.name == "Wake up")
        #expect(model.routineDistanceText(for: wake) == "three steps before your dose")
    }

    @Test func fixingTheModelCanInvalidateTheSpot() {
        let model = scanningModel()
        model.ensureSpace()
        model.setBottleSpot("kitchenTable")
        model.setObjectKind(.chair, for: "kitchenTable")
        #expect(model.space?.object("kitchenTable")?.isBottleSafe == false)
        #expect(model.chosenSpotID == nil)
        #expect(model.spotChangedPrompt)
        #expect(model.spaceRevision == 1)
        model.removeObject("farCounter")
        #expect(model.space?.object("farCounter") == nil)
    }
}
