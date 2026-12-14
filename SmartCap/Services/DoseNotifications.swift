import Foundation
@preconcurrency import UserNotifications

/// The local notifications for the reminder ladder (Part 5.10). One category
/// per trigger, all in the "dose" thread. No medication name unless
/// "Medication name on lock screen" is on.
@MainActor
final class DoseNotifications: NotificationScheduler {
    static let shared = DoseNotifications()

    enum Kind: String, CaseIterable {
        case reminder, home, lastCall, missed, capOpen, refillWeek, refillSoon, away

        var category: String { "dose.category.\(rawValue)" }
        var id: String { "smartcap.dose.\(rawValue)" }
    }

    enum Action: String {
        case ring = "dose.ring"
        case took = "dose.took"
        case remind = "dose.remind15"
        case tomorrow = "dose.tomorrow"
    }

    /// Reads today's dose, for the copy: the spot, the anchor, the settings.
    var state: () -> DoseState = { DoseStore.shared.state }
    /// The ladder's clock and how much faster than real time it runs.
    var clock: () -> Date = { Date() }
    var speed: Double = 1
    /// Minutes after midnight.
    var quiet: () -> QuietHours = { .standard }
    var log: EventLog?

    private let center = UNUserNotificationCenter.current()

    func registerCategories() {
        func action(_ action: Action, _ title: String) -> UNNotificationAction {
            UNNotificationAction(identifier: action.rawValue, title: title, options: [])
        }
        let ring = action(.ring, "Ring my cap")
        let took = action(.took, "I took it")
        let remind = action(.remind, "Remind me in 15 min")
        let tomorrow = action(.tomorrow, "Remind me tomorrow")
        func category(_ kind: Kind, _ actions: [UNNotificationAction]) -> UNNotificationCategory {
            UNNotificationCategory(identifier: kind.category, actions: actions, intentIdentifiers: [])
        }
        center.setNotificationCategories([
            category(.reminder, [ring, took, remind]),
            category(.home, [ring, took]),
            category(.lastCall, [took]),
            category(.missed, []),
            category(.capOpen, []),
            category(.refillWeek, [tomorrow]),
            category(.refillSoon, []),
            category(.away, []),
        ])
    }

    func requestPermission() {
        Task { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }
    }

    // MARK: Copy

    /// "morning"
    private func timeWord(_ state: DoseState) -> String {
        (state.schedule?.label ?? "Morning dose").lowercased().contains("night") ? "night" : "morning"
    }

    private func doseName(_ state: DoseState) -> String {
        state.settings.showNameOnLockScreen ? state.medicationName : "\(timeWord(state)) dose"
    }

    func content(for kind: Kind) -> UNMutableNotificationContent {
        let state = state()
        let spot = state.spotName.lowercased()
        let content = UNMutableNotificationContent()
        switch kind {
        case .reminder:
            content.title = "Time for your \(doseName(state))"
            let anchor = state.anchorName.map { ", right after \(AnchorCopy.short(for: $0))" } ?? ""
            content.body = "It's on the \(spot)\(anchor)."
            content.interruptionLevel = .timeSensitive
        case .home:
            content.title = "You're home"
            content.body = "Your medication is on the \(spot)."
            content.interruptionLevel = .timeSensitive
        case .away:
            content.title = "Take it when you're home"
            content.body = "We'll remind you when you get back."
        case .lastCall:
            content.title = "Still time for your \(doseName(state))"
            let closes = state.schedule.map { ScheduleEngine.displayText($0.closes) } ?? state.window.closesText
            content.body = "Your window closes at \(closes)."
        case .missed:
            content.title = "You missed this \(timeWord(state))'s dose"
            content.body = ClinicalCopy.missedNotificationBody
        case .capOpen:
            content.title = "Your cap is still open"
            content.body = "Close it so we can count your pills."
        case .refillWeek:
            content.title = "About a week of pills left"
            content.body = "Time to ask for a refill."
        case .refillSoon:
            content.title = "3 days of pills left"
            content.body = "Ask your pharmacy for a refill today."
        }
        content.sound = .default
        content.categoryIdentifier = kind.category
        content.threadIdentifier = "dose"
        content.userInfo = ["deepLink": "smartcap://dose"]
        return content
    }

    // MARK: Scheduling

    /// Lines the pending notifications up with a window. Called on every recompute.
    func reschedule(for schedule: DoseSchedule?, plan: Plan) {
        cancelPending()
        guard let schedule, state().phase != .taken else { return }
        let now = clock()
        if let step = schedule.step(.notification) {
            add(.reminder, at: step.at, now: now)
        }
        if let step = schedule.step(.lastCall) {
            add(.lastCall, at: step.at, now: now)
        }
        // A missed dose in quiet hours is held for Home the next morning.
        if !quiet().contains(schedule.closes, calendar: .current) {
            add(.missed, at: schedule.closes, now: now)
        }
    }

    /// The dose was taken, or the window is over.
    func cancelPending() {
        center.removePendingNotificationRequests(withIdentifiers: [
            Kind.reminder.id, Kind.lastCall.id, Kind.missed.id, Kind.reminder.id + ".again",
        ])
    }

    /// Away at reminder time: the reminder is swapped for the quiet away line.
    func replaceReminderWithAway() {
        center.removePendingNotificationRequests(withIdentifiers: [Kind.reminder.id])
        center.removeDeliveredNotifications(withIdentifiers: [Kind.reminder.id])
        post(.away)
    }

    /// Posts one now.
    func post(_ kind: Kind) {
        let request = UNNotificationRequest(identifier: kind.id, content: content(for: kind), trigger: nil)
        log?.record("notification_posted", ["kind": kind.rawValue])
        Task { try? await center.add(request) }
    }

    /// "Remind me in 15 min": the reminder once more, without changing the ladder.
    func remindAgain(inMinutes minutes: Double = 15) {
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(minutes * 60 / speed, 1), repeats: false)
        let request = UNNotificationRequest(
            identifier: Kind.reminder.id + ".again", content: content(for: .reminder), trigger: trigger
        )
        Task { try? await center.add(request) }
    }

    private func add(_ kind: Kind, at date: Date, now: Date) {
        let interval = date.timeIntervalSince(now) / max(speed, 1)
        guard interval > 0.5 else { return }
        let request = UNNotificationRequest(
            identifier: kind.id, content: content(for: kind),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        )
        Task { try? await center.add(request) }
    }
}
