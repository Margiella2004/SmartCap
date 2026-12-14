import Foundation
import Observation

// User testing: a study is a participant and a list of tasks. Each task drops
// the person into one feature, set up with the sample person, behind a card
// that reads them the task. The moderator marks each task from a hidden panel
// (long-press the task tab on the right edge). Every step is written to the
// event log, and touches carry the task's id, so the heatmap can show one task.

/// One thing to ask a participant to do.
enum StudyTask: String, CaseIterable, Identifiable, Sendable {
    case checkIn, refill, addMedication, bottle

    var id: String { rawValue }

    /// The moderator's name for it.
    var title: String {
        switch self {
        case .checkIn: "Mood check-in"
        case .refill: "Order a refill"
        case .addMedication: "Add a medication"
        case .bottle: "Find the bottle, log the dose"
        }
    }

    /// Read to the participant, on the task card.
    var scenario: String {
        switch self {
        case .checkIn:
            "You've felt a bit low today. Use the app to note how you're feeling."
        case .refill:
            "You only have a few pills left. Order more from your pharmacy."
        case .addMedication:
            "Your doctor just prescribed Sertraline 50 mg, one tablet each morning. Add it to the app."
        case .bottle:
            "It's past your usual time and you haven't taken today's pill. Find your bottle, then make sure the app knows you took it."
        }
    }

    /// What success looks like, shown to the moderator only.
    var goal: String {
        switch self {
        case .checkIn: "A mood is chosen and the check-in is saved."
        case .refill: "The refill order is confirmed."
        case .addMedication: "Sertraline 50 mg, tablet, mornings, reaches the review screen."
        case .bottle: "They find the bottle's location, then the dose shows as taken."
        }
    }

    /// Puts the app where the task starts. Runs behind the task card.
    @MainActor
    func prepare(_ model: OnboardingModel) {
        switch self {
        case .checkIn:
            model.ensureSampleSetup()
            model.resetToday()
            model.studyOpenHome()
        case .refill:
            model.debugSupply(.orderToday)
            model.studyOpenHome()
        case .addMedication:
            model.reset()
            model.path = Route.trail(to: .addMedication)
        case .bottle:
            model.ensureSampleSetup()
            model.resetToday()
            model.dose.setPhase(.ringing, at: model.ladderNow())
            model.studyOpenHome()
        }
    }
}

extension OnboardingModel {
    /// Clears every sheet and cover, so a task starts on a clean screen.
    func studyClearScreens() {
        isDebugMenuPresented = false
        isScanPresented = false
        checkInRequest = nil
        refillSheet = nil
        contactSheet = nil
        isContactSetupPresented = false
        isRefillSetupPresented = false
        isAnchorQuestionPresented = false
        isRoutineEditorPresented = false
        isRoomsListPresented = false
    }

    /// Home, on the Today tab.
    func studyOpenHome() {
        path = [.home]
        appMapTarget = nil
        Task { @MainActor in
            // Lets the tab shell appear before it is asked to switch.
            try? await Task.sleep(for: .milliseconds(350))
            self.appMapTarget = .home
        }
    }
}

/// Runs one study at a time. The overlay window draws it; see `StudyOverlay`.
@MainActor
@Observable
final class StudyRunner {
    static let shared = StudyRunner()

    enum Stage: Equatable {
        /// No study.
        case idle
        /// The task card, before the participant starts.
        case intro
        /// The participant is using the app; only the task tab shows.
        case running
        /// The participant tapped the task tab to read the task again.
        case reminder
        /// The moderator's panel.
        case moderator
        /// Every task done.
        case summary
    }

    enum Outcome: String, CaseIterable, Sendable {
        case completed, withHelp, notCompleted, skipped

        var label: String {
            switch self {
            case .completed: "Completed"
            case .withHelp: "Completed with help"
            case .notCompleted: "Not completed"
            case .skipped: "Skipped"
            }
        }

        /// Paired with the label everywhere, so the result never rests on colour.
        var symbol: String {
            switch self {
            case .completed: "checkmark.circle.fill"
            case .withHelp: "checkmark.circle"
            case .notCompleted: "xmark.circle"
            case .skipped: "minus.circle"
            }
        }
    }

    struct Result: Identifiable, Sendable {
        let task: StudyTask
        let outcome: Outcome
        let seconds: Int
        let touches: Int
        let noResponse: Int
        var id: String { task.id }
    }

    private(set) var stage: Stage = .idle {
        didSet { StudyOverlay.shared.layout(for: stage) }
    }
    private(set) var participant = ""
    private(set) var tasks: [StudyTask] = []
    private(set) var index = 0
    private(set) var results: [Result] = []
    private(set) var taskStartedAt: Date?
    @ObservationIgnored private weak var model: OnboardingModel?

    var isActive: Bool { stage != .idle }
    var current: StudyTask? { tasks.indices.contains(index) ? tasks[index] : nil }

    /// The task a touch in the app belongs to, for the heatmap.
    var activeTaskID: String? {
        stage == .running ? current?.id : nil
    }

    private init() {}

    // MARK: Moving through a study

    func start(_ chosen: [StudyTask], participant: String, model: OnboardingModel) {
        guard !chosen.isEmpty else { return }
        self.model = model
        self.participant = participant
        model.log.participantID = participant
        tasks = chosen
        index = 0
        results = []
        model.log.record("study_started", [
            "tasks": chosen.map(\.id).joined(separator: ","),
            "heatmap": String(TapRecorder.isOn),
        ])
        prepareCurrent()
    }

    /// Shows the card and sets the app up behind it.
    private func prepareCurrent() {
        guard let model, let task = current else { return }
        taskStartedAt = nil
        stage = .intro
        model.studyClearScreens()
        let expected = index
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            // Ending early skips several tasks at once: only the card still showing is set up.
            guard self.index == expected, self.stage == .intro else { return }
            task.prepare(model)
        }
    }

    /// The participant tapped Start.
    func begin() {
        guard let task = current else { return }
        taskStartedAt = Date()
        model?.log.record("task_started", ["task": task.id, "title": task.title, "index": String(index + 1)])
        stage = .running
    }

    func showReminder() {
        guard stage == .running else { return }
        model?.log.record("task_reread", ["task": current?.id ?? ""])
        stage = .reminder
    }

    func resume() {
        stage = taskStartedAt == nil ? .intro : .running
    }

    func openModerator() {
        stage = .moderator
    }

    /// The moderator's verdict on the current task; moves on.
    func mark(_ outcome: Outcome) {
        guard let model, let task = current else { return }
        let counts = touchCounts(for: task)
        let seconds = taskStartedAt.map { Int(Date().timeIntervalSince($0).rounded()) } ?? 0
        results.append(Result(task: task, outcome: outcome, seconds: seconds,
                              touches: counts.all, noResponse: counts.noResponse))
        model.log.record("task_result", [
            "task": task.id,
            "title": task.title,
            "outcome": outcome.rawValue,
            "seconds": String(seconds),
            "touches": String(counts.all),
            "noResponse": String(counts.noResponse),
        ])
        index += 1
        if current == nil {
            finishTasks()
        } else {
            prepareCurrent()
        }
    }

    /// Back to this task's card, with the app set up again.
    func restartTask() {
        model?.log.record("task_restarted", ["task": current?.id ?? ""])
        prepareCurrent()
    }

    /// Stops early: the tasks not reached are skipped.
    func endEarly() {
        while current != nil { mark(.skipped) }
    }

    private func finishTasks() {
        let done = results.filter { $0.outcome == .completed || $0.outcome == .withHelp }.count
        model?.log.record("study_ended", ["completed": String(done), "tasks": String(results.count)])
        stage = .summary
    }

    /// Closes the study and leaves the app on Home.
    func close() {
        if let model {
            model.studyClearScreens()
            model.ensureSampleSetup()
            model.studyOpenHome()
        }
        stage = .idle
    }

    // MARK: Numbers

    /// Touches logged for this task so far, and those where nothing changed.
    func touchCounts(for task: StudyTask) -> (all: Int, noResponse: Int) {
        guard let model, let since = taskStartedAt else { return (0, 0) }
        let touches = model.log.events.filter {
            $0.name == "touch" && $0.time >= since.addingTimeInterval(-1) && $0.details["task"] == task.id
        }
        return (touches.count, touches.filter { $0.details["response"] == "no" }.count)
    }
}
