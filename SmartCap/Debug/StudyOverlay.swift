import AchooDesignSystem
import SwiftUI
import UIKit

/// The study's own window, above the app and every sheet in it. While the
/// participant works it shrinks to the task tab on the right edge, so the app
/// underneath gets every other touch (and the heatmap records them); for the
/// task card, the moderator's panel and the summary it fills the screen.
@MainActor
final class StudyOverlay {
    static let shared = StudyOverlay()

    private var window: UIWindow?

    /// The tab's place: the right edge, where the Controls tab usually sits.
    /// Narrow enough to stay inside the page margin, so it covers no control.
    static let tabSize = CGSize(width: 22, height: 64)

    func install(in scene: UIWindowScene, model: OnboardingModel) {
        guard window?.windowScene !== scene else { return }
        let host = UIHostingController(rootView: StudyOverlayView().environment(model))
        host.view.backgroundColor = .clear
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.backgroundColor = .clear
        window.rootViewController = host
        window.isHidden = true
        self.window = window
        layout(for: StudyRunner.shared.stage)
    }

    func layout(for stage: StudyRunner.Stage) {
        guard let window, let scene = window.windowScene else { return }
        let screen = scene.screen.bounds
        switch stage {
        case .idle:
            window.isHidden = true
        case .running:
            let size = Self.tabSize
            window.frame = CGRect(x: screen.width - size.width, y: screen.midY + 110 - size.height / 2,
                                  width: size.width, height: size.height)
            window.isHidden = false
        case .intro, .reminder, .moderator, .summary:
            window.frame = screen
            window.isHidden = false
        }
    }

    /// The share sheet for the heatmap, from the summary.
    func share(_ url: URL) {
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        window?.rootViewController?.present(sheet, animated: true)
    }
}

/// Puts the overlay window in the app's scene. Lives in `RootView`'s background.
struct StudyOverlayInstaller: UIViewRepresentable {
    let model: OnboardingModel

    func makeUIView(context: Context) -> InstallerView {
        let view = InstallerView()
        view.model = model
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: InstallerView, context: Context) {}

    final class InstallerView: UIView {
        weak var model: OnboardingModel?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let scene = window?.windowScene, let model else { return }
            StudyOverlay.shared.install(in: scene, model: model)
        }
    }
}

// MARK: - What the window shows

struct StudyOverlayView: View {
    @Environment(OnboardingModel.self) private var model
    private var runner: StudyRunner { StudyRunner.shared }

    var body: some View {
        Group {
            switch runner.stage {
            case .idle:
                Color.clear
            case .running:
                TaskTab()
            case .intro:
                TaskCard(isReminder: false)
            case .reminder:
                TaskCard(isReminder: true)
            case .moderator:
                ModeratorPanel()
            case .summary:
                StudySummary()
            }
        }
        .environment(\.colorScheme, .light)
    }
}

/// The right-edge tab. Tap: read the task again. Long-press: the moderator's panel.
private struct TaskTab: View {
    private var runner: StudyRunner { StudyRunner.shared }

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "list.bullet.clipboard")
                .font(.system(size: 11, weight: .semibold))
            Text("\(runner.index + 1)")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
        }
        .foregroundStyle(BrandColor.onBrand)
        .frame(width: StudyOverlay.tabSize.width, height: StudyOverlay.tabSize.height)
        .background(BrandColor.accentDeep, in: UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 10))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .contentShape(Rectangle())
        .onTapGesture { runner.showReminder() }
        .onLongPressGesture(minimumDuration: 0.8) { runner.openModerator() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Task \(runner.index + 1) of \(runner.tasks.count)")
        .accessibilityHint("Shows the task again")
        .accessibilityAction(named: "Moderator panel") { runner.openModerator() }
        .ignoresSafeArea()
    }
}

/// The participant's card: the task, in their words.
private struct TaskCard: View {
    let isReminder: Bool
    private var runner: StudyRunner { StudyRunner.shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Task \(runner.index + 1) of \(runner.tasks.count)")
                .achooTypography(BrandType.strong)
                .foregroundStyle(BrandColor.accentDeep)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                // The moderator's way out before a task starts.
                .onLongPressGesture(minimumDuration: 0.8) { runner.openModerator() }
                .accessibilityAction(named: "Moderator panel") { runner.openModerator() }

            Text(runner.current?.scenario ?? "")
                .achooTypography(BrandType.hero)
                .foregroundStyle(BrandColor.ink)
                .padding(.top, 12)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            Text(isReminder
                 ? "Carry on where you left off."
                 : "There are no wrong answers. Think out loud as you go.")
                .achooTypography(BrandType.body)
                .foregroundStyle(BrandColor.supporting)
                .padding(.bottom, BrandSpace.small)

            if !isReminder {
                Text("Tap the tab on the right edge to read this again.")
                    .achooTypography(BrandType.guidance)
                    .foregroundStyle(BrandColor.muted)
                    .padding(.bottom, 20)
            }

            PrimaryButton(isReminder ? "Back to the app" : "Start") {
                isReminder ? runner.resume() : runner.begin()
            }
            .accessibilityIdentifier("study.start")
        }
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(BrandColor.paper)
    }
}

/// Only for the moderator: how the task is going, and the verdict.
private struct ModeratorPanel: View {
    private var runner: StudyRunner { StudyRunner.shared }
    @State private var confirmsEnd = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Moderator · \(runner.participant)")
                        .achooTypography(BrandType.strong)
                        .foregroundStyle(BrandColor.accentDeep)
                    Text(runner.current?.title ?? "")
                        .achooTypography(BrandType.sheet)
                        .foregroundStyle(BrandColor.ink)
                    Text("Task \(runner.index + 1) of \(runner.tasks.count)")
                        .achooTypography(BrandType.guidance)
                        .foregroundStyle(BrandColor.muted)
                }

                if let task = runner.current {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Success looks like")
                            .achooTypography(BrandType.guidance)
                            .foregroundStyle(BrandColor.muted)
                        Text(task.goal)
                            .achooTypography(BrandType.body)
                            .foregroundStyle(BrandColor.ink)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card))
                    .overlay(RoundedRectangle(cornerRadius: BrandRadius.card).stroke(BrandColor.cardBorder))

                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        let counts = runner.touchCounts(for: task)
                        HStack(spacing: 10) {
                            figure(elapsed, "time")
                            figure("\(counts.all)", "touches")
                            figure("\(counts.noResponse)", "did nothing")
                        }
                    }
                }

                VStack(spacing: 10) {
                    AchooAction("Completed") { runner.mark(.completed) }
                    AchooAction("Completed with help", style: .outline) { runner.mark(.withHelp) }
                    AchooAction("Not completed", style: .outline) { runner.mark(.notCompleted) }
                }
                .disabled(runner.taskStartedAt == nil)

                HStack(spacing: 10) {
                    AchooAction("Back to the task", style: .quiet) { runner.resume() }
                    AchooAction("Restart task", style: .quiet) { runner.restartTask() }
                }

                Button("End the study") { confirmsEnd = true }
                    .achooTypography(BrandType.strong)
                    .foregroundStyle(BrandColor.danger)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.vertical, 24)
        }
        .background(BrandColor.paper)
        .alert("End the study?", isPresented: $confirmsEnd) {
            Button("End", role: .destructive) { runner.endEarly() }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("This task and the ones after it are marked skipped.")
        }
    }

    private var elapsed: String {
        guard let start = runner.taskStartedAt else { return "–" }
        return Self.clock(Int(Date().timeIntervalSince(start)))
    }

    static func clock(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .achooTypography(BrandType.section)
                .monospacedDigit()
                .foregroundStyle(BrandColor.ink)
            Text(label)
                .achooTypography(BrandType.guidance)
                .foregroundStyle(BrandColor.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(BrandColor.quiet, in: RoundedRectangle(cornerRadius: BrandRadius.selector))
    }
}

/// After the last task: each result, and the heatmap export.
private struct StudySummary: View {
    @Environment(OnboardingModel.self) private var model
    private var runner: StudyRunner { StudyRunner.shared }
    @State private var exportError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let done = runner.results.filter { $0.outcome == .completed || $0.outcome == .withHelp }.count
            Text("Study done · \(runner.participant)")
                .achooTypography(BrandType.strong)
                .foregroundStyle(BrandColor.accentDeep)
            Text("\(done) of \(runner.results.count) completed")
                .achooTypography(BrandType.hero)
                .foregroundStyle(BrandColor.ink)
                .padding(.top, 8)

            VStack(spacing: 0) {
                ForEach(runner.results) { result in
                    HStack(spacing: 12) {
                        Image(systemName: result.outcome.symbol)
                            .font(.system(size: 18))
                            .foregroundStyle(result.outcome == .notCompleted ? BrandColor.danger : BrandColor.accentDeep)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(result.task.title)
                                .achooTypography(BrandType.medium)
                                .foregroundStyle(BrandColor.ink)
                            Text(result.outcome.label)
                                .achooTypography(BrandType.guidance)
                                .foregroundStyle(BrandColor.muted)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(ModeratorPanel.clock(result.seconds))
                                .achooTypography(BrandType.medium)
                                .monospacedDigit()
                            Text(result.touches == 1 ? "1 touch" : "\(result.touches) touches")
                                .achooTypography(BrandType.guidance)
                                .foregroundStyle(BrandColor.muted)
                        }
                    }
                    .padding(.vertical, 12)
                    if result.id != runner.results.last?.id {
                        Divider()
                    }
                }
            }
            .padding(.horizontal, 16)
            .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card))
            .overlay(RoundedRectangle(cornerRadius: BrandRadius.card).stroke(BrandColor.cardBorder))
            .padding(.top, 24)

            Spacer()

            if let exportError {
                Text(exportError)
                    .achooTypography(BrandType.guidance)
                    .foregroundStyle(BrandColor.danger)
                    .padding(.bottom, 8)
            }
            VStack(spacing: 10) {
                AchooAction("Export the heatmap") {
                    do {
                        StudyOverlay.shared.share(try HeatmapExport.make(log: model.log))
                    } catch {
                        exportError = "The heatmap viewer is missing from the app."
                    }
                }
                AchooAction("Finish", style: .outline) { runner.close() }
            }
        }
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(BrandColor.paper)
    }
}

// MARK: - Setting a study up

/// From the state controller: who, which tasks, heatmap on or off.
struct StudySetupScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var participant = ""
    @State private var chosen: Set<StudyTask> = Set(StudyTask.allCases)
    @State private var recordsTouches = TapRecorder.isOn

    var body: some View {
        List {
            Section {
                TextField("P01", text: $participant)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
            } header: {
                Text("Participant").textCase(nil)
            }

            Section {
                ForEach(StudyTask.allCases) { task in
                    Toggle(isOn: Binding(
                        get: { chosen.contains(task) },
                        set: { on in if on { chosen.insert(task) } else { chosen.remove(task) } }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(task.title)
                            Text(task.scenario)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Tasks, in this order").textCase(nil)
            } footer: {
                Text("Each task starts the app in the right place with the sample person. Add a medication starts from a fresh setup.")
            }

            Section {
                Toggle("Record touches for the heatmap", isOn: $recordsTouches)
                    .onChange(of: recordsTouches) { _, on in TapRecorder.isOn = on }
            } footer: {
                Text("Touches are tagged with their task, so the heatmap can show one task at a time.")
            }

            Section {
                Button("Start the study") {
                    let tasks = StudyTask.allCases.filter { chosen.contains($0) }
                    let id = participant.trimmingCharacters(in: .whitespaces)
                    model.isDebugMenuPresented = false
                    StudyRunner.shared.start(tasks, participant: id.isEmpty ? model.log.participantID : id, model: model)
                }
                .disabled(chosen.isEmpty)
                .accessibilityIdentifier("study.begin")
            } footer: {
                Text("Hand the phone over on the first task card. To mark a task, long-press the task tab on the right edge (or the \"Task 1 of 4\" line on a card).")
            }
        }
        .navigationTitle("Run a study")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { participant = model.log.participantID }
    }
}
