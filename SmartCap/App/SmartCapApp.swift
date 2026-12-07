import SwiftUI
import UIKit

@main
struct SmartCapApp: App {
    @State private var model = OnboardingModel()

    init() {
        // System alerts and text carets sit outside SwiftUI's tint, and default to
        // blue. Keep them black (white on dark), so nothing on screen has colour.
        UIView.appearance(whenContainedInInstancesOf: [UIAlertController.self]).tintColor = .label
        UITextField.appearance().tintColor = .label
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task {
                    BottleNotificationService.shared.configure { [model] url in
                        model.handle(url: url)
                    }
                }
        }
    }
}
