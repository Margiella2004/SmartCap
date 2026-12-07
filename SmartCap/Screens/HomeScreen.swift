import SwiftUI
import UIKit

/// The daily bottle card and the simulated contactless interaction.
struct HomeScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @State private var showsCheckIn = false
    @State private var opensCheckInAfterDose = false
    @State private var checkInSource = "home"
    @State private var showsRefillSheet = false
    @State private var showsRefillFromDoseSheet = false
    @State private var showsPairingSheet = false
    @State private var isHolding = false
    @State private var holdProgress: CGFloat = 0
    @State private var showShortTapNudge = false
    @State private var nudgeShakeOffset: CGFloat = 0
    @State private var nudgeTask: Task<Void, Never>?
    @State private var now = Date()

    private let holdDuration: TimeInterval = 0.65
    private var takenToday: Bool { model.hasRecordedDose(on: now) }
    private var motion: Animation? { reduceMotion ? nil : .cap }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(now, format: .dateTime.weekday(.wide).month().day())
                        .font(.subheadline).foregroundStyle(palette.secondary)
                    Text("Your daily moment")
                        .font(.screenTitle).accessibilityAddTraits(.isHeader)
                    Text(takenToday ? "Your dose is recorded for today." : "A small step in your everyday routine.")
                        .foregroundStyle(palette.secondary)
                }

                bottleCard

                if takenToday {
                    VStack(spacing: 4) {
                        PrimaryButton("Check in with your mood") {
                            checkInSource = "home"
                            showsCheckIn = true
                        }
                        LinkButton("Undo today's dose") {
                            withAnimation(motion) {
                                model.undoTodaysDose(at: now)
                            }
                        }
                    }
                } else if showShortTapNudge {
                    Text("Touch and hold a moment to simulate a tap.")
                        .font(.footnote)
                        .foregroundStyle(palette.ink)
                        .transition(.opacity)
                } else {
                    Text(holdHintText)
                        .font(.footnote).foregroundStyle(palette.secondary)
                }

                if model.cap == nil {
                    pairCapCard
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.vertical, 28)
        }
        .background(palette.paper.ignoresSafeArea())
        .foregroundStyle(palette.ink)
        .toolbar {
            if PrototypeControls.isAvailable {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { model.isDebugMenuPresented = true } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .accessibilityLabel("Prototype controls")
                }
            }
        }
        .sheet(isPresented: bottleSheetBinding, onDismiss: {
            // Wait for the dose sheet to close before presenting the check-in.
            guard opensCheckInAfterDose else { return }
            opensCheckInAfterDose = false
            checkInSource = "dose_detected"
            showsCheckIn = true
        }) {
            doseSheet
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .overlay(alignment: .topTrailing) {
                    if PrototypeControls.isAvailable {
                        Button("Controls") { model.isDebugMenuPresented = true }
                            .font(.caption)
                            .padding(16)
                    }
                }
                .sheet(isPresented: Binding(
                    get: { model.isDebugMenuPresented },
                    set: { model.isDebugMenuPresented = $0 }
                ), onDismiss: model.applyPendingPrototypeScenario) {
                    DebugMenu().environment(model)
                }
        }
        .sheet(isPresented: $showsRefillSheet) {
            RefillPillCountSheet(
                initialCount: model.pillCount,
                onSave: { newCount in
                    model.updatePillCount(newCount)
                    showsRefillSheet = false
                },
                onCancel: { showsRefillSheet = false }
            )
        }
        .sheet(isPresented: $showsPairingSheet) {
            NavigationStack {
                PairingScreen(
                    onComplete: {
                        showsPairingSheet = false
                        model.savePairedCapFromHome()
                    },
                    onSkip: {
                        showsPairingSheet = false
                    }
                )
                .inverted(true)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") {
                            model.cancelPairing()
                            showsPairingSheet = false
                        }
                    }
                }
            }
            .tint(.white)
            .preferredColorScheme(.dark)
            .environment(model)
        }
        .fullScreenCover(isPresented: $showsCheckIn) {
            CheckInScreen(source: checkInSource)
                .environment(model)
        }
        .onChange(of: scenePhase) { _, value in
            if value == .active { now = Date() }
        }
        .onChange(of: model.bottlePhase) { _, phase in
            if phase == .unlocked {
                let text = model.isManualBottleEntry ? "Log today's dose" : "Bottle unlocked"
                AccessibilityNotification.Announcement(text).post()
            }
        }
        .task {
            while !Task.isCancelled {
                now = Date()
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
            }
        }
    }

    private var bottleSheetBinding: Binding<Bool> {
        Binding(
            get: { model.bottlePhase != nil },
            set: { if !$0 { model.dismissBottleSheet() } }
        )
    }

    private var holdHintText: String {
        if model.cap == nil {
            return "Touch and hold the bottle to log today's dose."
        }
        return "Touch and hold the bottle to try the tap interaction."
    }

    private var bottleCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Label(
                    takenToday ? "Taken today" : (model.cap == nil ? "Your medication" : "Smart cap ready"),
                    systemImage: takenToday ? "checkmark.circle" : (model.cap == nil ? "pills" : "wave.3.right")
                )
                .font(.subheadline)
                Spacer()
                Text(model.doseTime.name).font(.caption).foregroundStyle(palette.secondary)
            }

            HStack(spacing: 18) {
                CapArt(light: isHolding ? .pulsing(period: holdDuration) : .steady)
                    .frame(width: 72, height: 108)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 8) {
                    Text(model.medication?.name ?? "Your medication")
                        .font(.title2.weight(.medium))
                    if let brand = model.medication?.brand {
                        Text(brand).foregroundStyle(palette.secondary)
                    }
                    HStack(spacing: 10) {
                        Text("\(model.pillCount) pills left")
                            .font(.subheadline).foregroundStyle(palette.secondary)
                            .contentTransition(.numericText())

                        Button {
                            showsRefillSheet = true
                        } label: {
                            Text(model.pillCount <= 5 ? "Refill" : "Edit")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(palette.ink)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(palette.paper, in: Capsule())
                                .overlay(Capsule().strokeBorder(palette.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Update pill count")
                    }
                }
                Spacer(minLength: 0)
            }

            if let date = model.lastDoseTakenAt, takenToday {
                Text("Recorded at \(date.formatted(date: .omitted, time: .shortened))")
                    .font(.footnote).foregroundStyle(palette.secondary)
            } else if isHolding {
                Text("Holding…")
                    .font(.footnote).foregroundStyle(palette.secondary)
            }
        }
        .padding(22)
        .background(palette.fill, in: RoundedRectangle(cornerRadius: 28))
        .overlay(alignment: .bottom) {
            if isHolding {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(palette.ink)
                        .frame(width: proxy.size.width * holdProgress, height: 2)
                }
                .frame(height: 2)
                .clipShape(RoundedRectangle(cornerRadius: 28))
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 28)
                .strokeBorder(isHolding ? palette.ink : palette.hairline, lineWidth: isHolding ? 1.5 : 1)
        )
        .scaleEffect(isHolding && !reduceMotion ? 0.98 : 1)
        .offset(x: nudgeShakeOffset)
        .animation(motion, value: isHolding)
        .contentShape(RoundedRectangle(cornerRadius: 28))
        .onLongPressGesture(
            minimumDuration: holdDuration,
            perform: { simulateTap() },
            onPressingChanged: { pressing in
                handlePressingChanged(pressing)
            }
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.bottle")
        .accessibilityHint("Touch and hold to simulate tapping the smart cap")
        .accessibilityAction(named: "Simulate bottle tap") { simulateTap() }
    }

    private var pairCapCard: some View {
        Card {
            HStack(spacing: 16) {
                CapArt(style: .capOnly, light: .pulsing(period: 2))
                    .frame(width: 52, height: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pair your smart cap")
                        .font(.body.weight(.medium))
                    HelperText("Connect your cap when you have it nearby.")
                }
                Spacer(minLength: 8)
                Button("Pair") {
                    model.pairingPhase = .ready
                    showsPairingSheet = true
                }
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .foregroundStyle(palette.paper)
                .background(palette.ink, in: Capsule())
            }
        }
    }

    private var doseSheet: some View {
        let phase = model.bottlePhase
        let isBusy = phase == .identifying || phase == .unlocking

        return ScrollView {
            VStack(spacing: 22) {
                Text(sheetTitle(for: phase))
                    .font(.screenTitle).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 36)

                ZStack {
                    if isBusy {
                        OrbitRing(mode: .orbiting)
                            .frame(width: 210, height: 210)
                    } else if phase == .unlocked && !model.isManualBottleEntry {
                        OrbitRing(mode: .closed)
                            .frame(width: 210, height: 210)
                    }

                    CapArt(
                        light: capLight(for: phase),
                        capLift: (phase == .unlocked && !model.isManualBottleEntry) ? 24 : 0
                    )
                    .frame(width: 150, height: 190)
                }
                .animation(motion, value: phase)
                .accessibilityHidden(true)

                VStack(spacing: 8) {
                    Text(model.medication?.name ?? "Your medication").font(.title2)

                    switch phase {
                    case .taken:
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 32))
                            .symbolEffect(.bounce, value: phase)
                        if let date = model.lastDoseTakenAt {
                            let prefix = model.isManualBottleEntry ? "Recorded at" : "Cap closed · Recorded at"
                            Text("\(prefix) \(date.formatted(date: .omitted, time: .shortened))")
                                .font(.subheadline).foregroundStyle(palette.secondary)
                        }
                    case .failed(let reason):
                        Text(failureMessage(for: reason))
                            .foregroundStyle(palette.secondary)
                            .multilineTextAlignment(.center)
                    case .identifying:
                        Text("Checking for your smart cap.")
                            .foregroundStyle(palette.secondary).multilineTextAlignment(.center)
                    case .unlocking:
                        Text("Connecting to your smart cap.")
                            .foregroundStyle(palette.secondary).multilineTextAlignment(.center)
                    case .unlocked:
                        Text(unlockedSubtitle)
                            .foregroundStyle(palette.secondary).multilineTextAlignment(.center)
                    case nil:
                        EmptyView()
                    }

                    Text("\(model.pillCount) pills left")
                        .foregroundStyle(palette.secondary)
                        .contentTransition(.numericText(countsDown: true))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            FooterBar {
                switch phase {
                case .taken:
                    PrimaryButton("Check in with your mood") {
                        opensCheckInAfterDose = true
                        model.dismissBottleSheet()
                    }
                    LinkButton("Done") { model.dismissBottleSheet() }
                    LinkButton("Undo today's dose") {
                        withAnimation(motion) {
                            model.undoTodaysDose(at: now)
                        }
                    }

                case .unlocked:
                    PrimaryButton("I took it") { confirmDose() }
                        .disabled(model.pillCount == 0)
                    if model.pillCount == 0 {
                        LinkButton("Update pill count") {
                            showsRefillFromDoseSheet = true
                        }
                        Text("No pills remaining. Update your bottle count before recording a dose.")
                            .font(.footnote).foregroundStyle(palette.secondary)
                            .multilineTextAlignment(.center)
                    } else {
                        LinkButton("Not now") { model.dismissBottleSheet() }
                    }

                case .failed(let reason):
                    if reason == .bluetoothOff {
                        PrimaryButton("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        }
                    } else {
                        PrimaryButton("Try again") { model.retryBottleUnlock() }
                    }
                    LinkButton("Log dose manually") {
                        withAnimation(motion) {
                            model.switchToManualDoseEntry()
                        }
                    }
                    LinkButton("Cancel") { model.dismissBottleSheet() }

                case .identifying, .unlocking:
                    ProgressView().tint(palette.ink).padding()
                    LinkButton("Cancel") { model.dismissBottleSheet() }

                case nil:
                    EmptyView()
                }
            }
        }
        .background(palette.paper.ignoresSafeArea())
        .foregroundStyle(palette.ink)
        .sheet(isPresented: $showsRefillFromDoseSheet) {
            RefillPillCountSheet(
                initialCount: model.pillCount,
                onSave: { newCount in
                    model.updatePillCount(newCount)
                    showsRefillFromDoseSheet = false
                },
                onCancel: { showsRefillFromDoseSheet = false }
            )
        }
    }

    // MARK: Sheet helpers

    private func sheetTitle(for phase: OnboardingModel.BottlePhase?) -> String {
        switch phase {
        case .identifying: "Detecting cap…"
        case .unlocking: "Unlocking…"
        case .unlocked: model.isManualBottleEntry ? "Log today's dose" : "Bottle unlocked"
        case .failed(let reason): reason == .bluetoothOff ? "Bluetooth is off" : "Can't find your cap"
        case .taken: "Medication taken"
        case nil: ""
        }
    }

    private func capLight(for phase: OnboardingModel.BottlePhase?) -> CapArt.Light {
        switch phase {
        case .identifying, .unlocking: .pulsing(period: 0.7)
        case .unlocked, .taken: .steady
        case .failed, nil: .off
        }
    }

    private var unlockedSubtitle: String {
        if model.isManualBottleEntry {
            return "Confirm below once you've taken your medication."
        }
        return "Take your medication, then close the cap and confirm below."
    }

    private func failureMessage(for reason: CapUnlockFailure) -> String {
        switch reason {
        case .bluetoothOff:
            "Turn on Bluetooth to unlock your smart cap, or log this dose manually."
        case .notFound, .timedOut:
            "Bring your phone close to the cap and try again, or log this dose manually."
        }
    }

    // MARK: Interactions

    private func handlePressingChanged(_ pressing: Bool) {
        if pressing {
            guard model.bottlePhase == nil else { return }
            isHolding = true
            showShortTapNudge = false
            holdProgress = 0
            Haptics.play(.capTapStart)
            if !reduceMotion {
                withAnimation(.linear(duration: holdDuration)) {
                    holdProgress = 1
                }
            } else {
                holdProgress = 1
            }
        } else if isHolding {
            isHolding = false
            holdProgress = 0
            if model.bottlePhase == nil {
                triggerShortTapNudge()
            }
        }
    }

    private func triggerShortTapNudge() {
        Haptics.play(.nudge)
        withAnimation(motion) {
            showShortTapNudge = true
        }
        if !reduceMotion {
            Task { @MainActor in
                withAnimation(.spring(response: 0.14, dampingFraction: 0.35)) { nudgeShakeOffset = -6 }
                try? await Task.sleep(for: .milliseconds(90))
                withAnimation(.spring(response: 0.14, dampingFraction: 0.45)) { nudgeShakeOffset = 0 }
            }
        }
        nudgeTask?.cancel()
        nudgeTask = Task { @MainActor in
            do { try await Task.sleep(for: .seconds(2.5)) } catch { return }
            withAnimation(motion) {
                showShortTapNudge = false
            }
        }
    }

    private func simulateTap() {
        guard model.bottlePhase == nil else { return }
        now = Date()
        isHolding = false
        holdProgress = 0
        showShortTapNudge = false
        model.triggerBottleTap(source: "long_press", at: now)
    }

    private func confirmDose() {
        now = Date()
        var didConfirm = false
        withAnimation(motion) {
            didConfirm = model.confirmDoseFromSheet(at: now)
        }
        if didConfirm {
            opensCheckInAfterDose = true
            model.dismissBottleSheet()
        }
    }
}

private struct RefillPillCountSheet: View {
    @Environment(\.palette) private var palette
    @State private var count: Int
    let onSave: (Int) -> Void
    let onCancel: () -> Void

    init(initialCount: Int, onSave: @escaping (Int) -> Void, onCancel: @escaping () -> Void) {
        self._count = State(initialValue: initialCount)
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Pills in the bottle")
                .font(.screenTitle)
                .padding(.top, 12)

            HStack {
                Text("Remaining count")
                    .font(.body)
                Spacer(minLength: 12)
                CountStepper(value: $count, range: 0...180, label: "Pills in the bottle")
            }

            HelperText("Update this when you refill your bottle or adjust your count.")

            Spacer(minLength: 0)

            VStack(spacing: 4) {
                PrimaryButton("Save") { onSave(count) }
                LinkButton("Cancel", action: onCancel)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 24)
        .padding(.bottom, 12)
        .foregroundStyle(palette.ink)
        .background(palette.paper.ignoresSafeArea())
        .presentationDetents([.height(340), .medium])
        .presentationDragIndicator(.visible)
    }
}
