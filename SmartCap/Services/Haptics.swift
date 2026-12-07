import UIKit

/// Every haptic in the app, named by the moment it belongs to.
enum Haptic: Sendable {
    case lift           // tag or chip lift
    case snap           // snap onto or off a surface
    case drop           // drop on a surface
    case returnToTray   // bottle flies back to the tray
    case rotate         // 90° turn
    case roomTap        // touch-down on a room
    case select         // choosing a row
    case success        // room done, scan room done, cap connected, spot revealed
    case capTapStart    // finger presses and starts holding the bottle card
    case capUnlocked    // physical/simulated cap unlock acknowledgment
    case capClosed      // cap snaps shut after taking a pill
    case nudge          // short-tap reminder or unlock failure
}

@MainActor
enum Haptics {
    /// Switched from the debug menu.
    static var isEnabled = true
    private static var sequenceTask: Task<Void, Never>?

    static func play(_ haptic: Haptic) {
        guard isEnabled else { return }
        switch haptic {
        case .lift:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .snap:
            UISelectionFeedbackGenerator().selectionChanged()
        case .drop:
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        case .returnToTray:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        case .rotate, .roomTap, .select:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .success:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .capTapStart:
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
        case .capUnlocked:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.9)
        case .capClosed:
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.95)
        case .nudge:
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }

    /// Plays the mechanical cap-closing click followed by the confirmation vibration.
    static func playCapClosedThenSuccess() {
        sequenceTask?.cancel()
        play(.capClosed)
        guard isEnabled else { return }
        sequenceTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
            play(.success)
        }
    }
}
