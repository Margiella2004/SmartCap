import SwiftUI

/// The debug menu's controls for everything the master brief added: the cap
/// flow, AR, the reminder ladder and Home's states.
struct MasterDebugSections: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        @Bindable var model = model

        Section {
            Menu("Supply state") {
                ForEach(SupplyStatus.allCases) { status in
                    Button(status.debugLabel) { model.debugSupply(status) }
                }
            }
            Menu("Shake card") {
                ForEach(SupplyStatus.allCases) { status in
                    Button(status.debugLabel) {
                        model.debugSupply(status)
                        // After the menu has slid away.
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(600))
                            model.showSupplyPeek()
                        }
                    }
                }
            }
            Menu("Refill sheet") {
                ForEach(RefillSheet.allCases) { sheet in
                    Button(sheet.debugLabel) { model.debugRefillSheet(sheet) }
                }
            }
            Button("Set-up-refills banner") { model.debugRefillBanner() }
            Menu("Scan and refill setup") {
                ForEach([Route.scanIntro, .labelScan, .addMedication, .refillMethod, .pharmacyResults], id: \.self) { route in
                    Button(route.rawValue) { model.debugOnboarding(route) }
                }
            }
            Toggle("Fake scan finds nothing", isOn: $model.debug.labelScanFails)
            Toggle("Next Walgreens order fails", isOn: $model.debug.refillOrderFails)
            Menu("Missed dose / trusted contact") {
                ForEach(ContactSheet.allCases) { sheet in
                    Button(sheet.debugLabel) { model.debugContactSheet(sheet) }
                }
                Button("Sign-up: How it works") { model.debugContactSetup() }
            }
        } header: {
            Text("Refills and trusted contact").textCase(nil)
        }

        Section {
            Picker("Search finds", selection: $model.debug.capFlow.search) {
                ForEach(CapFlowDebug.Search.allCases) { Text($0.label).tag($0) }
            }
            Toggle("Bluetooth off", isOn: $model.debug.capFlow.bluetoothOff)
            Toggle("Bluetooth permission denied", isOn: $model.debug.capFlow.bluetoothDenied)
            Toggle("Pairing fails", isOn: $model.debug.capFlow.pairingFails)
            Picker("Fit result", selection: $model.debug.capFlow.fit) {
                ForEach(CapFlowDebug.Fit.allCases) { Text($0.label).tag($0) }
            }
            Toggle("Count mismatch", isOn: $model.debug.capFlow.countMismatch)
            Menu("Jump to a pairing step") {
                ForEach(CapStep.allCases, id: \.self) { step in
                    Button(step.code) { model.jump(toCapStep: step) }
                }
            }
            Menu("Jump to a fit step") {
                ForEach(FitStep.allCases, id: \.self) { step in
                    Button(step.code) { model.jump(toFitStep: step) }
                }
            }
            Menu("Jump to a tutorial step") {
                ForEach(0..<4, id: \.self) { step in
                    Button("Step \(step + 1)") { model.jump(toTutorialStep: step) }
                }
            }
            Button("Fire cap opened") { model.fireCapOpened() }
            Button("Fire cap closed") { model.fireCapClosed() }
        } header: {
            Text("Cap setup").textCase(nil)
        }

        Section {
            Toggle("Fake AR (still backdrop)", isOn: $model.debug.fakeAR)
            Picker("AR picker", selection: $model.debug.fixedARPicker) {
                Text("Carousel").tag(false)
                Text("Fixed").tag(true)
            }
            Picker("Ask which furniture", selection: $model.debug.askWhichFurniture) {
                ForEach(FurnitureQuestion.allCases) { Text($0.label).tag($0) }
            }
            Toggle("Dose ghost in AR", isOn: $model.debug.arDoseGhost)
            Toggle("No furniture detected", isOn: $model.debug.noFurnitureDetected)
            Menu("Jump to a scan stage") {
                Button("H3b · Room scanned") { model.debugScanStage(.confirm(.kitchen)) }
                Button("H3c · Place your routine") { model.debugScanStage(.arRoutine(.kitchen)) }
                Button("H3e · Your dose in AR") { model.debugScanStage(.arDose(.kitchen)) }
                Button("H3d · Rooms list") { model.debugRoomsList() }
                Button("H5 · Processing") { model.jump(toPlanned: .processing) }
                Button("Fix your model") { model.jump(toPlanned: .fixModel) }
            }
            Toggle("Bottle was moved", isOn: $model.bottleMovedDetected)
        } header: {
            Text("Scan stages and AR").textCase(nil)
        } footer: {
            Text("The Simulator has no AR, so it always uses the still backdrop.")
        }

        Section {
            Button("Set anchor time to now + 1 min") { model.debugAnchorSoon() }
            Picker("Ladder speed", selection: Binding(
                get: { model.debug.ladderSpeed }, set: { model.setLadderSpeed($0) }
            )) {
                Text("×1").tag(1)
                Text("×10").tag(10)
                Text("×60").tag(60)
            }
            .pickerStyle(.segmented)
            Menu("Jump to ladder step") {
                Button("0 · Window opens") { model.debugJumpToLadderStep(0) }
                Button("1 · Cap light") { model.debugJumpToLadderStep(1) }
                Button("2 · Reminder") { model.debugJumpToLadderStep(2) }
                Button("3 · Cap sound") { model.debugJumpToLadderStep(3) }
                Button("4 · Last call") { model.debugJumpToLadderStep(4) }
                Button("5 · Window closes") { model.debugJumpToLadderStep(5) }
            }
            Menu("Seed 7 days of taken times") {
                ForEach(OnboardingModel.TakenSeed.allCases) { seed in
                    Button(seed.label) { model.debugSeedTakenTimes(seed) }
                }
            }
            Button("Show the learning card now") { model.debugShowLearningCard() }
            Button("Quiet hours now") { model.debugQuietHoursNow() }
            Button("Time zone shift +3 h") { model.debugShiftTimeZone() }
            Button("Back to the real clock") { model.resetLadderClock() }
            if let schedule = model.dose.state.schedule {
                LabeledContent("Window", value: "\(ScheduleEngine.displayText(schedule.opens))–\(ScheduleEngine.displayText(schedule.closes))")
                LabeledContent("Ladder clock", value: model.ladderNow().formatted(date: .omitted, time: .standard))
            }
        } header: {
            Text("Schedule and ladder").textCase(nil)
        } footer: {
            Text("Location near, home and away are under Proximity below.")
        }

        Section {
            Menu("Set phase") {
                Button("Starting") { model.debugSetPhase(.starting) }
                Button("Adjusting") { model.debugSetPhase(.adjusting) }
                Button("Steady") { model.debugSetPhase(.steady) }
                Button("Dose changed") { model.debugSetPhase(.starting, doseChanged: true) }
            }
            Menu("Force the support tier") {
                Button("No forcing") { model.forcedTier = nil }
                Button("Tier 0 · Okay") { model.forcedTier = .okay }
                Button("Tier 1 · Low day") { model.forcedTier = .lowDay }
                Button("Tier 2 · Low for a while") { model.forcedTier = .lowForAWhile }
                Button("Tier 3 · Needs help now") { model.forcedTier = .needsHelpNow }
            }
            if let tier = model.forcedTier {
                LabeledContent("Next check-in ends on", value: "Tier \(tier.rawValue)")
            }
            ForEach(OnboardingModel.MoodSeed.allCases) { seed in
                Button(seed.label) { model.debugSeedMood(seed) }
            }
            Button("Open the check-in") {
                model.isDebugMenuPresented = false
                model.openCheckIn(source: "debug")
            }
            Button("Open \"Need help now\"") {
                model.isDebugMenuPresented = false
                model.openCheckIn(source: "debug", help: true)
            }
            Button("Open \"Your week so far\"") { model.debugOpen(.weekSoFar) }
            Button("Open a day") { model.debugOpen(.dayDetail) }
        } header: {
            Text("Mood journal").textCase(nil)
        } footer: {
            Text("Test mode is on unless it was turned off above: calls and texts only show what they would do.")
        }

        Section {
            Menu("Show this week's card for week") {
                ForEach(0..<9, id: \.self) { week in
                    Button("Week \(week)") {
                        model.forcedWeek = week
                        model.setup.dismissedWeekCard = nil
                    }
                }
                Button("Follow the real date") { model.forcedWeek = nil }
            }
            Menu("Trigger milestone") {
                ForEach(Milestone.allCases) { milestone in
                    Button(milestone.short) { model.showMilestone(milestone) }
                }
            }
            Toggle("Treat as under 25", isOn: $model.debug.treatsAsUnder25)
            Button("Open the phase sheet") { model.debugOpen(.phaseSheet) }
            Button("Open \"Feeling nothing yet?\"") { model.debugOpen(.feelingNothing) }
            Button("Open prescriber summary with seed data") {
                model.debugSeedSummary()
                model.debugOpen(.prescriberSummary)
            }
        } header: {
            Text("Teaching and motivation").textCase(nil)
        }

        Section {
            Menu("Pills left") {
                Button("6") { model.dose.setPillsLeft(6) }
                Button("2") { model.dose.setPillsLeft(2) }
                Button("25") { model.dose.setPillsLeft(25) }
            }
            ForEach(OnboardingModel.HomeState.allCases) { state in
                Button(state.label) { model.debugHome(state) }
            }
        } header: {
            Text("Home states").textCase(nil)
        }
    }
}

extension OnboardingModel {
    /// Opens a screen over Home, with the sample person set up.
    func debugOpen(_ route: Route) {
        isDebugMenuPresented = false
        ensureSampleSetup()
        path = [.home, route]
    }

    /// Opens the scan on one of the stages that follow a room.
    func debugScanStage(_ stage: ScanStage) {
        isDebugMenuPresented = false
        ensureSampleSetup()
        isOnboardingComplete = false
        chosenSpotID = nil
        pins = [:]
        path = Route.trail(to: .scanHold)
        startScan()
        guard let room = stage.room else { return }
        if let index = scan.rooms.firstIndex(of: room) {
            scan.index = index
            scan.completed = Array(scan.rooms.prefix(index + 1))
        }
        pauseScanScript()
        switch stage {
        case .confirm: scanStage = stage
        case .arRoutine: beginARRoutine(in: room)
        case .arDose:
            beginARRoutine(in: room)
            beginARDose(in: room)
        case .scanning: break
        }
    }

    func debugRoomsList() {
        debugScanStage(.confirm(.kitchen))
        confirmedRooms = scan.completed
        scanStage = .scanning
        isRoomsListPresented = true
    }
}
