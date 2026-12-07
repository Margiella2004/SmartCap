import SwiftUI
import UIKit

/// Installs a three-finger double-tap on the app's window, so the debug menu opens
/// from anywhere, including over the scan cover, without stealing touches.
struct DebugGestureInstaller: UIViewRepresentable {
    let onTrigger: () -> Void

    func makeUIView(context: Context) -> InstallerView {
        let view = InstallerView()
        view.isUserInteractionEnabled = false
        view.onTrigger = onTrigger
        return view
    }

    func updateUIView(_ view: InstallerView, context: Context) {
        view.onTrigger = onTrigger
    }

    final class InstallerView: UIView, UIGestureRecognizerDelegate {
        var onTrigger: (() -> Void)?
        private var recognizer: UITapGestureRecognizer?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window, recognizer?.view !== window else { return }
            if let recognizer {
                recognizer.view?.removeGestureRecognizer(recognizer)
            }
            let tap = UITapGestureRecognizer(target: self, action: #selector(triggered))
            tap.numberOfTouchesRequired = 3
            tap.numberOfTapsRequired = 2
            tap.cancelsTouchesInView = false
            tap.delaysTouchesBegan = false
            tap.delaysTouchesEnded = false
            tap.delegate = self
            window.addGestureRecognizer(tap)
            recognizer = tap
        }

        @objc private func triggered() {
            onTrigger?()
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}

extension Notification.Name {
    /// Posted on shake in the Simulator only, where three fingers aren't available.
    static let debugShake = Notification.Name("debugShake")
}

#if targetEnvironment(simulator)
extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake {
            NotificationCenter.default.post(name: .debugShake, object: nil)
        }
    }
}
#endif
