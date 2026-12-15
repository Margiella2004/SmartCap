import Foundation
import Testing
@testable import SmartCap

/// The new onboarding up to the routine (master brief, milestone 3).
@Suite("Setup")
@MainActor
struct SetupTests {
    private func makeModel() -> OnboardingModel {
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).jsonl")
        return OnboardingModel(store: InMemorySpaceStore(), log: EventLog(fileURL: logURL))
    }

    // MARK: Catalog

    @Test func searchCoversGenericAndBrandNames() {
        #expect(MedicationCatalog.search("").map(\.name)
            == ["Citalopram", "Escitalopram", "Fluoxetine", "Fluvoxamine", "Paroxetine", "Sertraline"])
        #expect(MedicationCatalog.search("zol").map(\.name) == ["Sertraline"])
        #expect(MedicationCatalog.search("LEXA").map(\.name) == ["Citalopram", "Escitalopram"])
        #expect(MedicationCatalog.search("pram").map(\.name) == ["Citalopram", "Escitalopram"])
        #expect(MedicationCatalog.search("Buprop").isEmpty)
    }

    @Test func formsAndStrengthsFollowTheCatalog() throws {
        let sertraline = try #require(MedicationCatalog.medication("sertraline"))
        #expect(sertraline.forms == [.tablet])
        #expect(sertraline.strengths[.tablet] == [25, 50, 100])
        let fluoxetine = try #require(MedicationCatalog.medication("fluoxetine"))
        #expect(fluoxetine.forms == [.tablet, .capsule])
        #expect(fluoxetine.strengths[.capsule] == [10, 20, 40])
        #expect(fluoxetine.strengths[.tablet] == [10, 20, 60])
        #expect(MedicationCatalog.strengthText(50) == "50 mg")
        #expect(MedicationCatalog.strengthText(12.5) == "12.5 mg")
        #expect(MedicationForm.tablet.count(1) == "1 tablet")
        #expect(MedicationForm.capsule.count(2) == "2 capsules")
    }

    // MARK: Label

    @Test func labelParserReadsNameStrengthAndQuantity() throws {
        let match = try #require(LabelParser.parse("RX 123456\nSERTRALINE HCL 50 MG TABLET\nTake 1 daily\nQty 30"))
        #expect(match.medication.id == "sertraline")
        #expect(match.strengthMg == 50)
        #expect(match.quantity == 30)
        #expect(match.form == .tablet)
        #expect(match.summary == "Sertraline 50 mg · 30 tablets")
    }

    @Test func labelParserKnowsBrandsAndOtherQuantityStyles() throws {
        let prozac = try #require(LabelParser.parse("Prozac 20mg caps #60"))
        #expect(prozac.medication.id == "fluoxetine")
        #expect(prozac.form == .capsule)
        #expect(prozac.strengthMg == 20)
        #expect(prozac.quantity == 60)

        // Two forms and nothing on the label to say which: left open.
        let unclear = try #require(LabelParser.parse("fluoxetine 10 mg"))
        #expect(unclear.form == nil)
        #expect(unclear.quantity == nil)

        #expect(LabelParser.parse("Ibuprofen 200 mg Qty 100") == nil)
        #expect(LabelParser.parse("") == nil)
    }

    @Test func usingALabelSkipsToTheFirstUnansweredStep() throws {
        let model = makeModel()
        model.path = [.scanIntro, .labelScan]
        model.useLabel(try #require(LabelParser.parse("Sertraline 50 mg tablets Qty 28")))
        #expect(model.path == [.scanIntro, .medicationReview])
        #expect(model.setup.medication.source == .label)
        #expect(model.setup.medication.strengthMg == 50)
        #expect(model.setup.bottleCount == 28)
        #expect(model.setup.labelFields == [.medication, .form, .strength, .quantity])

        // Fluoxetine with no form on the label still has to ask.
        model.useLabel(try #require(LabelParser.parse("fluoxetine 20 mg")))
        #expect(model.path == [.scanIntro, .medicationType])

        // A strength the label didn't give is asked for.
        model.useLabel(try #require(LabelParser.parse("Zoloft tablets qty 30")))
        #expect(model.path == [.scanIntro, .medicationType, .medicationStrength])
    }

    // MARK: Flow

    @Test func setupRunsInTheBriefsOrder() {
        let model = makeModel()
        model.advance()
        #expect(model.currentRoute == .scanIntro)
        // "I'll type it in".
        model.push(.addMedication)
        model.selectMedication(MedicationCatalog.medication("sertraline")!)
        // One form only: already chosen, so the type step is passed over.
        #expect(model.setup.medication.form == .tablet)
        #expect(model.currentRoute == .medicationStrength)
        // The start date defaults to today instead of being asked.
        #expect(model.setup.treatmentStartDate != nil)

        var visited: [Route] = []
        while model.currentRoute != .addCap, visited.count < 20 {
            model.advance()
            visited.append(model.currentRoute)
        }
        #expect(visited == [.medicationReview, .refillIntro, .refillMethod, .pharmacyResults,
                            .contactIntro, .routineIntro, .routineList, .roomSpot, .addCap])
    }

    @Test func connectingAPharmacyIsKeptUntilAnotherIsChosen() throws {
        let model = makeModel()
        let linked = try #require(FakePharmacies.all.first { $0.connects })
        let other = try #require(FakePharmacies.all.first { $0.id != linked.id })
        model.choosePharmacy(linked)
        model.connectPharmacy()
        #expect(model.refillPlan.accountConnected == true)
        model.choosePharmacy(linked)
        #expect(model.refillPlan.accountConnected == true)
        model.choosePharmacy(other)
        #expect(model.refillPlan.accountConnected == nil)
    }

    @Test func everyOptInCanBeTurnedDown() {
        let model = makeModel()
        model.path = Route.trail(to: .refillIntro)
        model.skipRefillSetup()
        #expect(model.currentRoute == .contactIntro)
        model.advanceSetup()
        #expect(model.currentRoute == .routineIntro)
        #expect(model.setup.trustedContact == nil)
        // "Not now" keeps the example routine and goes to the cap.
        model.skipRoutineSetup()
        #expect(model.currentRoute == .addCap)
        #expect(!model.routine.isEmpty)
        #expect(model.setup.dosePosition == 3)
        #expect(model.setupBars?.map(\.stage) == [.medication, .finish])
    }

    @Test func theRoutineStartsFromAnExampleDayWithThePillInItsTray() {
        let model = makeModel()
        model.setup.timeOfDay = .morning
        model.ensureDoseInRoutine()
        #expect(model.setup.activities.map(\.name) == ["Wake up", "Brush teeth", "Coffee", "Breakfast"])
        #expect(model.setup.dosePosition == nil)
        // Dropped into "Coffee", then dragged back out to the tray.
        model.placeDose(at: 3)
        #expect(model.setup.dosePosition == 3)
        model.unplaceDose()
        #expect(model.setup.dosePosition == nil)
        // A pill saved before the first step goes back to the tray.
        model.placeDose(at: 0)
        model.ensureDoseInRoutine()
        #expect(model.setup.dosePosition == nil)
    }

    @Test func aTappedSurfaceBecomesTheBottlesSpot() {
        let model = makeModel()
        model.path = Route.trail(to: .roomSpot)
        let room = GenericRoom.forKind(model.roomRecommendation.room)
        #expect(room.surfaces.count >= 2)
        let other = room.surfaces[1].name
        model.setup.bottleSurface = other
        model.advance()
        #expect(model.dose.state.spotName.lowercased() == other)
        #expect(RoomSpotScreen.line(model.roomRecommendation).hasPrefix("It's in your"))
    }

    @Test func aSpotNoteReplacesTheRecommendation() {
        let model = makeModel()
        model.path = Route.trail(to: .roomSpot)
        model.saveBottleSpotNote("  In my backpack ")
        #expect(model.currentRoute == .addCap)
        #expect(model.setup.bottleSpotNote == "In my backpack")
        #expect(model.dose.state.spotName == "In my backpack")
        // Next on the recommendation clears it.
        model.path = Route.trail(to: .roomSpot)
        model.advance()
        #expect(model.setup.bottleSpotNote == nil)
        #expect(model.dose.state.spotName == "Nightstand" || model.dose.state.spotName == "Counter"
                || model.dose.state.spotName == "Coffee table")
    }

    @Test func theRoomSpotShowsTheRoutinesRoomAndSkipsTheBathroom() {
        let model = makeModel()
        model.path = Route.trail(to: .routineList)
        model.advance()
        #expect(model.currentRoute == .roomSpot)
        model.routine = RoutineItem.alternative()
        #expect(model.roomRecommendation.skippedBathroom)
        #expect(model.roomRecommendation.room != .bathroom)
        #expect(RoomSpotScreen.line(model.roomRecommendation).hasPrefix("Bathrooms get steamy"))
        model.advance()
        #expect(model.currentRoute == .addCap)
        #expect(model.suggestedRoom == model.roomRecommendation.room)
    }

    @Test func aPartialScanIsCheckedThenAsksForWhatsMissing() throws {
        let match = try #require(LabelParser.parse("SERTRALINE HCL TABLET"))
        #expect(match.isPartial)
        #expect(try #require(LabelParser.parse("Sertraline 50 mg tablets Qty 28")).isPartial == false)
        #expect(Route.trail(to: .scanCheck) == [.scanIntro, .scanCheck])
        let model = makeModel()
        model.partialLabel = match
        model.path = [.scanIntro, .scanCheck]
        model.useLabel(match)
        #expect(model.path == [.scanIntro, .medicationType, .medicationStrength])
    }

    @Test func editingFromReviewComesBack() {
        let model = makeModel()
        model.path = Route.trail(to: .medicationReview)
        model.editFromReview(.medicationStrength)
        #expect(model.currentRoute == .medicationStrength)
        model.advance()
        #expect(model.currentRoute == .medicationReview)
        #expect(!model.isEditingFromReview)
        // Next on the review itself moves on, to the refills opt-in.
        model.advance()
        #expect(model.currentRoute == .refillIntro)
    }

    @Test func changingTheMedicationClearsWhatDependedOnIt() {
        let model = makeModel()
        model.selectMedication(MedicationCatalog.medication("fluoxetine")!)
        #expect(model.setup.medication.form == nil)
        model.selectForm(.capsule)
        model.selectStrength(40)
        // Tablets don't come in 40 mg.
        model.selectForm(.tablet)
        #expect(model.setup.medication.strengthMg == nil)
        model.selectStrength(60)
        model.selectMedication(MedicationCatalog.medication("sertraline")!)
        #expect(model.setup.medication.strengthMg == nil)
        #expect(model.setup.medication.form == .tablet)
    }

    @Test func answersStayWithinTheirLimits() {
        let model = makeModel()
        model.setPillsPerDose(9)
        #expect(model.setup.medication.pillsPerDose == 4)
        model.setPillsPerDose(0)
        #expect(model.setup.medication.pillsPerDose == 1)
        model.setBottleCount(500)
        #expect(model.setup.bottleCount == 180)
        model.setStartDate(Date().addingTimeInterval(86_400 * 3))
        #expect(model.setup.treatmentStartDate! <= Date())
        model.setReason(String(repeating: "a", count: 200))
        #expect(model.setup.reason?.count == SetupState.reasonLimit)
        model.setReason("   ")
        #expect(model.setup.reason == nil)
        model.setWatch(.alcohol, true)
        model.setWatch(.cannabis, true)
        model.setWatch(.alcohol, false)
        #expect(model.setup.medication.watchFor == [.cannabis])
    }

    @Test func startDateReadsAsARelativePhrase() {
        let calendar = Calendar.current
        let now = Date()
        var setup = SetupState()
        func started(_ days: Int) -> String {
            setup.treatmentStartDate = calendar.date(byAdding: .day, value: -days, to: now)
            return setup.startedText(now: now)
        }
        #expect(started(0) == "Started today")
        #expect(started(3) == "Started 3 days ago")
        #expect(started(21) == "Started about 3 weeks ago")
        #expect(started(70) == "Started about 2 months ago")
        setup.timeOfDay = .night
        setup.medication.form = .capsule
        setup.medication.pillsPerDose = 2
        #expect(setup.scheduleText == "Night · 2 capsules")
    }

    // MARK: Space and routine

    @Test func spaceTypeDecidesTheRooms() {
        #expect(SpaceType.dorm.rooms.map(\.name) == ["Dorm room", "Bathroom", "Common area", "Kitchenette"])
        #expect(SpaceType.apartment.rooms.map(\.name) == ["Bedroom", "Bathroom", "Kitchen", "Living room", "Entryway"])
        #expect(SpaceType.house.rooms.map(\.name)
            == ["Bedroom", "Bathroom", "Kitchen", "Living room", "Office", "Entryway"])
        #expect(SpaceType.other("A van").rooms == SpaceType.apartment.rooms)
        #expect(SpaceType.dorm.model.rooms.map(\.id) == ["dormRoom", "bathroom", "commonArea", "kitchenette"])
        // A dorm's optional rooms only show when the routine uses them.
        #expect(SpaceType.dorm.model(for: []).rooms.map(\.id) == ["dormRoom", "bathroom"])
        #expect(SpaceType.dorm.model(for: [.activity("Dinner", in: "kitchenette")]).rooms.map(\.id)
            == ["dormRoom", "bathroom", "kitchenette"])
        #expect(SpaceType.house.model.rooms.map(\.id).contains("office"))
        #expect(SpaceType.apartment.model.object("entryTable")?.isBottleSafe == true)
    }

    @Test func presetsKnowTheirUsualRoom() {
        #expect(RoutinePresets.defaultRoomId(for: "Brush teeth", in: .apartment) == "bathroom")
        #expect(RoutinePresets.defaultRoomId(for: "Coffee", in: .apartment) == "kitchen")
        #expect(RoutinePresets.defaultRoomId(for: "Coffee", in: .dorm) == "dormRoom")
        #expect(RoutinePresets.defaultRoomId(for: "Wake up", in: .dorm) == "dormRoom")
        #expect(RoutinePresets.defaultRoomId(for: "Go to bed", in: .house) == "bedroom")
        #expect(RoutinePresets.defaultRoomId(for: "Stretch", in: .apartment) == nil)
        #expect(RoutinePresets.names(for: .morning).count == 7)
        #expect(RoutinePresets.names(for: .night).contains("Wind down"))
    }

    @Test func theRoutineTakesThreeToFiveActivities() {
        let model = makeModel()
        model.selectSpaceType(.apartment)
        #expect(!model.setup.hasEnoughActivities)
        for name in ["Wake up", "Brush teeth", "Coffee"] {
            #expect(model.saveActivity(name: name, roomId: model.suggestedRoomId(for: name)!))
        }
        #expect(model.setup.hasEnoughActivities)
        #expect(model.saveActivity(name: "Breakfast", roomId: "kitchen"))
        #expect(model.saveActivity(name: "Get dressed", roomId: "bedroom"))
        #expect(!model.setup.canAddActivity)
        #expect(!model.saveActivity(name: "Shower", roomId: "bathroom"))
        #expect(!model.saveActivity(name: "  ", roomId: "bathroom"))
        #expect(model.setup.activities.map(\.name) == ["Wake up", "Brush teeth", "Coffee", "Breakfast", "Get dressed"])
    }

    @Test func routineRowsCanBeEditedMovedRemovedAndRestored() throws {
        let model = makeModel()
        model.prefillSetup(dorm: false)
        let coffee = try #require(model.setup.routine.first { $0.name == "Coffee" })

        #expect(model.saveActivity(name: "Tea", roomId: "livingRoom", editing: coffee.id))
        #expect(model.setup.routine[2].name == "Tea")
        #expect(model.setup.routine[2].roomId == "livingRoom")
        #expect(model.setup.routine.count == 4)

        model.moveActivity(from: 0, to: 3)
        #expect(model.setup.routine.map(\.name) == ["Brush teeth", "Tea", "Breakfast", "Wake up"])

        let removed = try #require(model.removeActivity(coffee.id))
        #expect(removed.index == 1)
        #expect(model.setup.routine.count == 3)
        model.restoreActivity(removed.entry, at: removed.index)
        #expect(model.setup.routine.map(\.name) == ["Brush teeth", "Tea", "Breakfast", "Wake up"])
    }

    @Test func aCustomRoomIsOfferedAfterwards() {
        let model = makeModel()
        model.selectSpaceType(.apartment)
        let id = model.addCustomRoom(named: " Balcony ")
        #expect(model.setup.roomName(id) == "Balcony")
        #expect(model.setup.rooms.last?.name == "Balcony")
        // The same name again doesn't make a second room.
        #expect(model.addCustomRoom(named: "balcony") == id)
        #expect(model.addCustomRoom(named: "Kitchen") == "kitchen")
    }

    @Test func changingTheSpaceTypeMovesActivitiesToRoomsThatExist() {
        let model = makeModel()
        model.prefillSetup(dorm: false)
        model.selectSpaceType(.dorm)
        let rooms = Dictionary(uniqueKeysWithValues: model.setup.routine.map { ($0.name, $0.roomId) })
        #expect(rooms["Wake up"] == "dormRoom")
        #expect(rooms["Coffee"] == "dormRoom")
        #expect(rooms["Brush teeth"] == "bathroom")
    }

    @Test func confirmingTheRoutineHandsTheAnswersToTheRestOfTheApp() {
        let model = makeModel()
        model.prefillSetup(dorm: false)
        model.setBottleCount(28)
        model.path = Route.trail(to: .routineList)
        model.advance()
        #expect(model.currentRoute == .roomSpot)
        #expect(model.medication?.nameWithStrength == "Sertraline 50 mg")
        #expect(model.pillCount == 28)
        #expect(model.doseTime == .morning)
        // Until "Place your dose" is built, the dose sits before the last activity.
        #expect(model.routine.map(\.name) == ["Wake up", "Brush teeth", "Coffee", "Your dose", "Breakfast"])
        #expect(model.routine[2].room == .kitchen)
    }

    @Test func theProgressLineGrowsWithWhatYouSayYesTo() {
        let model = makeModel()
        model.path = Route.trail(to: .medicationReview)
        #expect(model.setupBars?.map(\.stage) == [.medication, .finish])
        #expect(model.setupBars?.map(\.fill) == [1, 0])

        // "Set up refills" adds a piece.
        model.path = Route.trail(to: .pharmacyResults)
        #expect(model.setupBars?.map(\.stage) == [.medication, .refills, .finish])
        #expect(model.setupBars?.map(\.fill) == [1, 1, 0])

        // Choosing someone adds another, and "Set it up" on the routine one more.
        model.path = Route.trail(to: .routineList)
        model.setup.trustedContact = TrustedContact(name: "Sam", phone: "5551234")
        #expect(model.setupBars?.map(\.stage) == [.medication, .refills, .contact, .routine, .finish])
        #expect(model.setupBars?.map(\.fill) == [1, 1, 1, 0.5, 0])

        // Every setup step belongs to one piece or is an opt-in; off setup there's no line.
        #expect(Route.setupFlow.allSatisfy { SetupStage.stage(of: $0) != nil || SetupStage.optIns.contains($0) })
        #expect(SetupStage.stage(of: .labelScan) == .medication)
        model.path = [.home]
        #expect(model.setupBars == nil)
    }

    @Test func setupAnswersSurviveARelaunch() {
        let store = InMemorySpaceStore()
        let logURL = FileManager.default.temporaryDirectory.appendingPathComponent("log-\(UUID().uuidString).jsonl")
        let first = OnboardingModel(store: store, log: EventLog(fileURL: logURL))
        first.prefillSetup(dorm: true)
        first.setReason("For my family")
        // "Go to Home" at the end of the cap tutorial.
        first.path = Route.trail(to: .capTutorial)
        first.finishSetup()

        let second = OnboardingModel(store: store, log: EventLog(fileURL: logURL))
        #expect(second.setup.reason == "For my family")
        #expect(second.setup.spaceType == .dorm)
        #expect(second.setup.timeOfDay == .night)
        #expect(second.setup.activities.count == 4)
        #expect(second.setup.dosePosition != nil)
    }
}
