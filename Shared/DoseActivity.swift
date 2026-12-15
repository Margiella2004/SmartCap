@preconcurrency import ActivityKit
import AppIntents
import Foundation
import Observation
@preconcurrency import UserNotifications

/// What the Live Activity shows. The App Group store stays the source of truth;
/// this is the slice of it the lock screen and Dynamic Island need.
struct DoseActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var phase: DoseState.Phase
        var pillsLeft: Int
        var takenAt: Date?
        var pausedUntil: Date?
        /// 1...4 on "Reminder → Cap open → Pill out → Closed".
        var step: Int
        /// Whether the medication's name may be shown.
        var showName: Bool
        /// When today's window closes.
        var closesAt: Date
        /// The window's last 15 minutes. Optional so older activities still decode.
        var closingSoon: Bool?
    }

    /// "Sertraline 50 mg"
    var medicationName: String
    /// "Morning"
    var windowLabel: String
}

extension DoseActivityAttributes.ContentState {
    init(_ state: DoseState, at now: Date = Date()) {
        self.init(
            phase: state.phase,
            pillsLeft: state.pillsLeft,
            takenAt: state.takenAt,
            pausedUntil: state.pausedUntil,
            step: max(state.step, 1),
            showName: state.settings.showNameOnLockScreen,
            closesAt: state.schedule?.closes ?? state.window.end(on: now),
            closingSoon: state.windowClosingSoon
        )
    }

    /// "8:12"
    static func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm"
        return formatter.string(from: date)
    }

    var statusText: String {
        switch phase {
        case .upcoming, .aboutToTake: "Please take your medication"
        case .ringing: "Your cap is ringing"
        case .paused: "Ringing again in"
        case .capOpen: "Currently taking medication"
        case .pillOut: "Close your cap"
        case .taken: "Taken at \(Self.clock(takenAt ?? Date()))"
        case .away: "Take it when you're home"
        case .missed: "Dose missed"
        }
    }

    /// The one value beside the cap in the compact Dynamic Island.
    var compactText: String {
        switch phase {
        case .ringing: return "Ringing"
        case .taken: return Self.clock(takenAt ?? Date())
        case .capOpen: return "Open"
        case .pillOut: return "Close"
        default:
            let hours = max(Int((closesAt.timeIntervalSinceNow / 3600).rounded(.up)), 0)
            return "\(hours)h"
        }
    }
}

/// Starts, updates and ends the dose's Live Activity so it always agrees with
/// the store.
@MainActor
@Observable
final class DoseActivityCenter {
    static let shared = DoseActivityCenter()

    /// Taken out on December 15, 2026: the lock screen card predates design
    /// system v3 and doesn't match the black shake card (`SupplyPeekCard`).
    /// Nothing starts it until it's redrawn in that style.
    static let isRetired = true

    /// True while an activity is on the lock screen.
    private(set) var isRunning = false
    @ObservationIgnored private var lastPhase: DoseState.Phase?
    @ObservationIgnored private var startTask: Task<Void, Never>?

    private var live: [Activity<DoseActivityAttributes>] {
        Activity<DoseActivityAttributes>.activities.filter {
            $0.activityState == .active || $0.activityState == .stale
        }
    }

    func refresh() {
        // Clears a card left over from before it was taken out.
        if Self.isRetired, !live.isEmpty { end() }
        isRunning = !live.isEmpty && !Self.isRetired
    }

    /// Shows the activity now. Does nothing if one is already up.
    @discardableResult
    func start(_ state: DoseState) -> Bool {
        guard !Self.isRetired, live.isEmpty, ActivityAuthorizationInfo().areActivitiesEnabled else {
            refresh()
            return isRunning
        }
        let attributes = DoseActivityAttributes(
            medicationName: state.medicationName, windowLabel: state.window.label
        )
        let content = ActivityContent(state: DoseActivityAttributes.ContentState(state), staleDate: nil)
        _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
        lastPhase = state.phase
        refresh()
        return isRunning
    }

    /// Debug: "start in 10 seconds", to lock the phone first.
    func start(_ state: @escaping @MainActor () -> DoseState, after delay: TimeInterval) {
        startTask?.cancel()
        startTask = Task {
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            start(state())
        }
    }

    /// "Turn off", and the debug menu's "End".
    func end() {
        startTask?.cancel()
        for activity in Activity<DoseActivityAttributes>.activities {
            nonisolated(unsafe) let activity = activity
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        isRunning = false
    }

    /// Called after every change to the dose.
    func sync(_ state: DoseState) {
        let previous = lastPhase
        lastPhase = state.phase
        let activities = live

        if state.phase == .missed {
            // A missed dose ends the activity at once; a normal notification says it.
            guard !activities.isEmpty else { return }
            for activity in activities {
                nonisolated(unsafe) let activity = activity
                Task { await activity.end(nil, dismissalPolicy: .immediate) }
            }
            isRunning = false
            // With a schedule, the reminder ladder sends the missed notification.
            if state.schedule == nil { notifyMissed(label: state.window.label) }
            return
        }

        if activities.isEmpty {
            // With a schedule, the ladder starts it at its second step (D + 10 min).
            // Without one, the window opening does.
            if state.schedule == nil, previous == .upcoming, state.phase == .aboutToTake {
                start(state)
            }
            return
        }

        let content = ActivityContent(state: DoseActivityAttributes.ContentState(state), staleDate: nil)
        if state.phase == .taken {
            for activity in activities {
                nonisolated(unsafe) let activity = activity
                Task {
                    await activity.end(content, dismissalPolicy: .after(Date().addingTimeInterval(15 * 60)))
                }
            }
            isRunning = false
            return
        }

        // Ringing arrives with an alert, so phones without a Dynamic Island show a banner.
        let alert: AlertConfiguration? = state.phase == .ringing && previous != .ringing
            ? AlertConfiguration(title: "Your cap is ringing", body: "Take your medication.", sound: .default)
            : nil
        for activity in activities {
            nonisolated(unsafe) let activity = activity
            Task { await activity.update(content, alertConfiguration: alert) }
        }
    }

    private func notifyMissed(label: String) {
        let content = UNMutableNotificationContent()
        content.title = "You missed this \(label.lowercased())'s dose"
        content.body = "That's okay. Check with your prescriber about missed doses."
        content.userInfo = ["deepLink": "smartcap://dose"]
        let request = UNNotificationRequest(identifier: "smartcap.dose.missed", content: content, trigger: nil)
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            try? await center.add(request)
        }
    }
}

// MARK: Lock-screen buttons

struct PauseAlertIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pause alert"
    static let description = IntentDescription("Pauses your cap's alert.")

    @MainActor
    func perform() async throws -> some IntentResult {
        DoseStore.shared.pauseAlert()
        return .result()
    }
}

struct TookItIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "I took it"
    static let description = IntentDescription("Records today's dose as taken.")

    @MainActor
    func perform() async throws -> some IntentResult {
        DoseStore.shared.markTaken()
        return .result()
    }
}

struct RingNowIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Ring now"
    static let description = IntentDescription("Ends the pause and rings your cap.")

    @MainActor
    func perform() async throws -> some IntentResult {
        DoseStore.shared.setPhase(.ringing)
        return .result()
    }
}

struct RemindLaterIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Remind me later"
    static let description = IntentDescription("Keeps the reminder until you're home.")

    @MainActor
    func perform() async throws -> some IntentResult {
        // The reminder already waits for the person to get home.
        return .result()
    }
}
