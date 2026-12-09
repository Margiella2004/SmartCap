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
            RootView()
                .environment(model)
                .task {
                    BottleNotificationService.shared.configure { [model] url in
                        model.handle(url: url)
                    }
                    // Testing: `-jumpTo home` opens a screen straight from launch.
                    if PrototypeControls.isAvailable,
                       let name = UserDefaults.standard.string(forKey: "jumpTo") {
                        if let destination = DebugDestination(rawValue: name) {
                            model.jump(to: destination)
                        } else if let route = Route(rawValue: name), route.planned != nil {
                            // A screen that is still a placeholder: `-jumpTo anchorTime`.
                            model.jump(toPlanned: route)
                        }
                    }
                    // Testing: `-dosePhase ringing -doseProximity near -slowAnimations YES
                    // -doseWalk YES -seedHistory YES` set the dose up from launch.
                    if PrototypeControls.isAvailable {
                        let defaults = UserDefaults.standard
                        if defaults.bool(forKey: "seedHistory") { model.dose.seedHistory() }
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
                        model.dose.setCapConnected(!defaults.bool(forKey: "capDisconnected"))
                        if defaults.bool(forKey: "startActivity") { DoseActivityCenter.shared.start(model.dose.state) }
                    }
                }
        }
    }
}
