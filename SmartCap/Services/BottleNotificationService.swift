import Foundation
@preconcurrency import UserNotifications

enum NotificationScheduleResult: Equatable, Sendable {
    case scheduled(delaySeconds: Int)
    case denied
    case failed
}

/// Schedules simulated NFC tap notifications and forwards tapped banners into the app.
@MainActor
final class BottleNotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = BottleNotificationService()
    private static let tapRequestID = "smartcap.simulated.tap"

    private var onDeepLink: (@MainActor (URL) -> Void)?
    /// A button on a dose notification: "Ring my cap", "I took it", "Remind me in 15 min".
    var onAction: (@MainActor (String) -> Void)?

    func configure(onDeepLink: @escaping @MainActor (URL) -> Void) {
        self.onDeepLink = onDeepLink
        UNUserNotificationCenter.current().delegate = self
    }

    func scheduleSimulatedTap(medicationName: String?, delaySeconds: Int = 4) async -> NotificationScheduleResult {
        let center = UNUserNotificationCenter.current()
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound])
            guard granted else { return .denied }

            center.removePendingNotificationRequests(withIdentifiers: [Self.tapRequestID])

            let content = UNMutableNotificationContent()
            if let medicationName, !medicationName.isEmpty {
                content.title = "Bottle tapped · \(medicationName)"
            } else {
                content.title = "SmartCap"
            }
            content.body = "Tap to unlock your bottle and confirm today's dose."
            content.sound = .default
            content.userInfo = ["deepLink": "smartcap://tap"]

            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: TimeInterval(max(delaySeconds, 1)),
                repeats: false
            )
            let request = UNNotificationRequest(
                identifier: Self.tapRequestID,
                content: content,
                trigger: trigger
            )
            try await center.add(request)
            return .scheduled(delaySeconds: max(delaySeconds, 1))
        } catch {
            return .failed
        }
    }

    @MainActor
    private func dispatchDeepLink(_ url: URL) {
        onDeepLink?(url)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let action = response.actionIdentifier
        if action.hasPrefix("dose.") {
            await dispatchAction(action)
            return
        }
        guard let raw = response.notification.request.content.userInfo["deepLink"] as? String,
              let url = URL(string: raw)
        else { return }
        await dispatchDeepLink(url)
    }

    @MainActor
    private func dispatchAction(_ action: String) {
        onAction?(action)
    }
}
