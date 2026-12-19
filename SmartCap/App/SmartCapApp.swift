import SwiftUI
import UIKit

@main
struct SmartCapApp: App {
    @State private var model = OnboardingModel(dose: .shared)

    init() {
        // UIKit alerts and fields sit outside SwiftUI’s tint environment.
        let ink = UIColor(BrandColor.ink)
        UIView.appearance(whenContainedInInstancesOf: [UIAlertController.self]).tintColor = ink
        UITextField.appearance().tintColor = ink
    }

    var body: some Scene {
        WindowGroup {
            // Sketch lab: `-labRender 8765` makes the app the lab's renderer.
            if LabLink.port > 0 {
                LabCanvas().environment(model)
            } else {
            RootView()
                .environment(model)
                .task {
                    BottleNotificationService.shared.configure { [model] url in
                        model.handle(url: url)
                    }
                    BottleNotificationService.shared.onAction = { [model] action in
                        model.handleNotificationAction(action)
                    }
                    DoseNotifications.shared.registerCategories()
                    // Shake belongs to the supply card, not to Undo.
                    UIApplication.shared.applicationSupportsShakeToEdit = false
                    // Testing: `-jumpTo home` opens a screen straight from launch.
                    // Testing: `-prefill apartment` or `-prefill dorm` loads a sample person.
                    if PrototypeControls.isAvailable,
                       let profile = UserDefaults.standard.string(forKey: "prefill") {
                        model.prefillSetup(dorm: profile == "dorm")
                    }
                    if PrototypeControls.isAvailable,
                       let name = UserDefaults.standard.string(forKey: "jumpTo") {
                        if let destination = DebugDestination(rawValue: name) {
                            model.jump(to: destination)
                        } else if let route = Route(rawValue: name), route.catalogued != nil {
                            // A screen that is still a placeholder: `-jumpTo anchorTime`.
                            model.jump(toPlanned: route)
                        }
                    }
                    // Testing: `-homeState usedTakenMood`, `-scanStage arDose`, `-capStep P3`.
                    if PrototypeControls.isAvailable {
                        let defaults = UserDefaults.standard
                        if defaults.bool(forKey: "clearMood") {
                            model.moodEntries = []
                            model.saveMoodFile()
                        }
                        if let raw = defaults.string(forKey: "homeState"),
                           let state = OnboardingModel.HomeState(rawValue: raw) {
                            model.debugHome(state)
                        }
                        // Testing: `-ladderSpeed 60 -anchorSoon YES` plays a whole window in minutes.
                        if defaults.integer(forKey: "ladderSpeed") > 1 {
                            model.setLadderSpeed(defaults.integer(forKey: "ladderSpeed"))
                        }
                        if defaults.bool(forKey: "anchorSoon") { model.debugAnchorSoon() }
                        if let raw = defaults.string(forKey: "moodSeed"),
                           let seed = OnboardingModel.MoodSeed(rawValue: raw) {
                            model.debugSeedMood(seed)
                        }
                        if let raw = defaults.string(forKey: "phase"), let phase = TreatmentPhase(rawValue: raw) {
                            model.debugSetPhase(phase)
                        }
                        if defaults.object(forKey: "tier") != nil,
                           let tier = SupportTier(rawValue: defaults.integer(forKey: "tier")) {
                            model.forcedTier = tier
                        }
                        if let raw = defaults.string(forKey: "open"), let route = Route(rawValue: raw) {
                            model.debugOpen(route)
                        }
                        if defaults.bool(forKey: "checkIn") { model.openCheckIn(source: "debug") }
                        // Testing: `-supply ordered`, `-refillSheet pickedUp`, `-contactSheet warning`,
                        // `-onboard refillMethod`, `-refillBanner YES`, `-contactSetup YES`.
                        if let raw = defaults.string(forKey: "supply"), let status = SupplyStatus(rawValue: raw) {
                            model.debugSupply(status)
                        }
                        if let raw = defaults.string(forKey: "refillSheet"), let sheet = RefillSheet(rawValue: raw) {
                            model.debugRefillSheet(sheet)
                        }
                        if let raw = defaults.string(forKey: "contactSheet"), let sheet = ContactSheet(rawValue: raw) {
                            model.debugContactSheet(sheet)
                        }
                        if let raw = defaults.string(forKey: "onboard"), let route = Route(rawValue: raw) {
                            model.debugOnboarding(route)
                        }
                        if defaults.bool(forKey: "refillBanner") { model.debugRefillBanner() }
                        if defaults.bool(forKey: "contactSetup") { model.debugContactSetup() }
                        if let raw = defaults.string(forKey: "capSearch"), let search = CapFlowDebug.Search(rawValue: raw) {
                            model.debug.capFlow.search = search
                        }
                        if let code = defaults.string(forKey: "capStep") {
                            if let step = CapStep.allCases.first(where: { $0.code == code }) {
                                model.jump(toCapStep: step)
                            } else if let step = FitStep.allCases.first(where: { $0.code == code }) {
                                model.jump(toFitStep: step)
                            }
                        }
                    }
                    // Testing: `-dosePhase ringing -doseProximity near -slowAnimations YES
                    // -doseWalk YES -seedHistory YES` set the dose up from launch.
                    if PrototypeControls.isAvailable {
                        let defaults = UserDefaults.standard
                        if defaults.bool(forKey: "seedHistory") { model.dose.seedHistory() }
                        if defaults.bool(forKey: "exportSupplyPeeks") { SupplyPeekExport.run(model: model) }
                        if defaults.bool(forKey: "showSupplyPeek") { model.showSupplyPeek() }
                        if defaults.bool(forKey: "slowAnimations") { model.debug.slowAnimations = true }
                        if let raw = defaults.string(forKey: "doseProximity"),
                           let proximity = DoseState.Proximity(rawValue: raw) {
                            model.dose.setProximity(proximity)
                        }
                        if let raw = defaults.string(forKey: "dosePhase"),
                           let phase = DoseState.Phase(rawValue: raw) {
                            model.dose.setPhase(phase)
                        }
                        model.dose.setFlag(\.capLeftOpen, defaults.bool(forKey: "doseWarning"))
                        if defaults.bool(forKey: "doseWalk") { model.dose.walkToBottle() }
                        // Presenting: `-gameLink 5173` lets the Afterlight game drive Find my bottle.
                        let gamePort = defaults.integer(forKey: "gameLink")
                        if gamePort > 0 { GameLink.shared.start(port: gamePort, dose: model.dose) }
                        model.dose.setCapConnected(!defaults.bool(forKey: "capDisconnected"))
                        if defaults.bool(forKey: "startActivity") { DoseActivityCenter.shared.start(model.dose.state) }
                    }
                }
            }
        }
    }
}
