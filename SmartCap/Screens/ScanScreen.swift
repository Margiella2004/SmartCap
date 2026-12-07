import SwiftUI
import UIKit

/// H3 and H4. The live camera scan, one room at a time.
///
/// Layout: close at the top left, the instruction pill at the top centre, pause at
/// the top right, a column of room dots on the right edge, the camera in the
/// middle, and the miniature model in a rounded card at the bottom. The card
/// names the current room and carries "Done with this room" and "Next".
struct ScanScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    @State private var feed = CameraFeed()
    @State private var sensors = ScanSensorMonitor()
    @State private var showsCamera = false
    @State private var isConfirmingStop = false

    var body: some View {
        let scan = model.scan
        let isScanning = !model.isScanPaused && !scan.isFinished && !scan.isAwaitingNext && !scan.isBlockedByCamera

        ZStack {
            background

            if isScanning {
                ScanReticleOverlay(
                    tiltX: reduceMotion ? 0 : sensors.tiltX,
                    tiltY: reduceMotion ? 0 : sensors.tiltY,
                    isPaused: model.isScanPaused,
                    reduceMotion: reduceMotion
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }

            scrims

            VStack(spacing: 0) {
                topBar
                detectedObject
                Spacer(minLength: 0)
                if !scan.isBlockedByCamera {
                    bottomCard
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 8)

            if scan.isBlockedByCamera {
                // No camera, no scan: nothing progresses until this is settled.
                CameraDeniedCard(isRedo: scan.isRedo) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                .padding(.horizontal, Metrics.margin)
                .transition(.opacity)
            } else {
                RoomProgressDots(scan: scan)
                    .padding(.trailing, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    .allowsHitTesting(false)
            }

            if let room = scan.celebratedRoom {
                RoomDoneCard(room: room)
                    .offset(y: -40)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
                    .zIndex(1)
            }

            if model.isScanPaused {
                PausedPanel(room: scan.currentRoom)
                    .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                    .zIndex(2)
            }
        }
        .animation(.cap, value: scan.index)
        .animation(.cap, value: scan.isFinished)
        .animation(.cap, value: scan.isAwaitingNext)
        .animation(.cap, value: scan.celebratedRoom)
        .animation(.cap, value: model.isScanPaused)
        .animation(.cap, value: scan.isBlockedByCamera)
        .inverted()
        .preferredColorScheme(.dark)
        .alert("Stop scanning?", isPresented: $isConfirmingStop) {
            Button("Keep scanning", role: .cancel) {}
            Button("Stop") { model.cancelScan() }
        }
        .onAppear {
            model.log.record("screen_view", ["screen": "scanning"])
            refreshCameraState()
            if !model.isScanPaused {
                sensors.start()
            }
        }
        .onDisappear {
            feed.stop()
            sensors.stop()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                model.pauseScan()
            } else if phase == .active {
                refreshCameraState()
            }
        }
        .onChange(of: model.debug.simulateCameraDenied) {
            refreshCameraState()
        }
        .onChange(of: model.isScanPaused) { _, isPaused in
            if isPaused {
                if showsCamera { feed.stop() }
                sensors.stop()
            } else {
                if showsCamera { feed.start() }
                sensors.start()
            }
        }
        .onChange(of: scan.instruction) { _, text in
            // A finished room announces itself and the next step together, below.
            if !text.isEmpty, model.scan.celebratedRoom == nil {
                AccessibilityNotification.Announcement(text).post()
            }
        }
        .onChange(of: scan.celebratedRoom) { _, room in
            if let room {
                AccessibilityNotification.Announcement("Done with \(room.phrase). \(model.scan.instruction)").post()
            }
        }
        .task(id: liveLoopKey) {
            guard model.usesLiveScanSensors, !model.isScanPaused, !model.scan.isFinished else { return }
            var lastTick = Date()
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(33)) } catch { return }
                let now = Date()
                let dt = min(max(now.timeIntervalSince(lastTick), 0.01), 0.1)
                lastTick = now
                model.stepLiveScan(motion: sensors.motionState, isTooDark: feed.isTooDark, dt: dt)
            }
        }
    }

    private var liveLoopKey: String {
        "\(model.isScanPresented)-\(model.isScanPaused)-\(model.usesLiveScanSensors)-\(model.scan.isFinished)"
    }

    private func refreshCameraState() {
        // Holds the scan still if access is denied, and restarts the room if it has come back.
        model.refreshCameraAccess()
        let authorized = CameraFeed.isAuthorized && !model.scan.isBlockedByCamera
        showsCamera = authorized
        if authorized, !model.isScanPaused {
            feed.start()
        } else if !authorized {
            feed.stop()
        }
    }

    // MARK: Layers

    @ViewBuilder
    private var background: some View {
        if showsCamera {
            CameraPreview(feed: feed)
                .ignoresSafeArea()
                .accessibilityHidden(true)
        } else {
            Color(white: 0.16).ignoresSafeArea()
        }
    }

    /// Darkens the top and bottom so white controls stay readable over any room.
    private var scrims: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 200)
            Spacer(minLength: 0)
            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                .frame(height: 320)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    /// Close on the left, the instruction in the middle, pause on the right.
    private var topBar: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                isConfirmingStop = true
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(RoundIconButtonStyle())
            .accessibilityLabel("Stop scanning")

            instructionPill
                .frame(maxWidth: .infinity, minHeight: 48)

            Button {
                model.pauseScan()
            } label: {
                Image(systemName: "pause.fill")
            }
            .buttonStyle(RoundIconButtonStyle())
            .disabled(model.scan.isFinished || model.scan.isBlockedByCamera)
            .opacity(model.scan.isFinished || model.scan.isBlockedByCamera ? 0.4 : 1)
            .accessibilityLabel("Pause scanning")
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private var instructionPill: some View {
        if !model.scan.instruction.isEmpty {
            Text(model.scan.instruction)
                .font(.body.weight(.medium))
                .foregroundStyle(.black)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .id(model.scan.instruction)
                .transition(.asymmetric(
                    insertion: reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity),
                    removal: .opacity
                ))
                .animation(.cap, value: model.scan.instruction)
        }
    }

    /// "Found Nightstand", under the instruction, as furniture appears in the model.
    @ViewBuilder
    private var detectedObject: some View {
        ZStack {
            if let detected = model.scan.detectedObjectName, !model.scan.isFinished {
                Label("Found \(detected)", systemImage: "cube")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.55), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .animation(.cap, value: model.scan.detectedObjectName)
    }

    /// The rounded card at the bottom: the current room's name, the miniature
    /// model, and the one action that applies right now.
    private var bottomCard: some View {
        let scan = model.scan
        let light = Palette.light

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(scan.currentRoom?.name ?? "Your space")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Text(roomStatus)
                    .font(.footnote)
                    .foregroundStyle(light.secondary)
                    .contentTransition(.opacity)
            }
            .accessibilityElement(children: .combine)

            HStack(alignment: .center, spacing: 12) {
                ScanMiniSpaceView(
                    space: model.scanPreview,
                    built: scan.builtRooms,
                    currentRoom: scan.isFinished ? nil : scan.currentRoom,
                    progress: scan.roomProgress,
                    isTurning: !model.isScanPaused && !scan.isFinished,
                    summary: scan.isFinished ? "All rooms mapped" : "Mapping \(scan.currentRoom?.name ?? "your space")"
                )
                .frame(maxWidth: .infinity)
                .frame(height: 118)

                if !scan.isAwaitingNext && !scan.isFinished {
                    DoneButton(scan: scan) {
                        model.finishCurrentRoom()
                    }
                    .transition(.opacity)
                }
            }

            if scan.isAwaitingNext, let next = scan.nextRoom {
                PrimaryButton("Next: \(next.name)") { model.startNextRoom() }
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
        .padding(16)
        .foregroundStyle(light.ink)
        .background(light.paper, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .inverted(false)
    }

    private var roomStatus: String {
        let scan = model.scan
        if scan.isFinished || scan.isAwaitingNext { return "Done" }
        if scan.isRedo { return "Rescanning" }
        return "Room \(scan.index + 1) of \(scan.rooms.count)"
    }
}

/// Camera access is denied. The scan can't run, so this is the only thing to act
/// on: turn the camera on in Settings, or skip scanning and get a room suggested
/// from the routine instead.
private struct CameraDeniedCard: View {
    @Environment(OnboardingModel.self) private var model
    let isRedo: Bool
    let openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Camera access is off")
                .font(.system(.title2, weight: .light))
                .accessibilityAddTraits(.isHeader)
            Text(isRedo
                ? "Scanning needs the camera, so this room hasn't been rescanned. Turn the camera on in Settings, or go back to your space."
                : "Scanning needs the camera, so nothing has been scanned. Turn the camera on in Settings, or skip scanning and we'll suggest a room from your routine.")
                .font(.body)
                .padding(.top, 10)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 4) {
                PrimaryButton("Open Settings", action: openSettings)
                if isRedo {
                    LinkButton("Back to my space") { model.cancelScan() }
                } else {
                    LinkButton("Skip scanning") { model.skipScanAfterCameraDenied() }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 22)
        }
        .padding(22)
        .foregroundStyle(Palette.light.ink)
        .background(Palette.light.paper, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .inverted(false)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

/// The small card over the camera when a room is finished: a tick and
/// "Done with the bedroom". It shows for about a second and a half.
private struct RoomDoneCard: View {
    let room: RoomKind

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34))
                .accessibilityHidden(true)
            Text("Done with \(room.phrase)")
                .font(.body.weight(.medium))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.black)
        .padding(.horizontal, 26)
        .padding(.vertical, 18)
        .background(.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 18, y: 6)
        // VoiceOver hears this as an announcement instead.
        .accessibilityHidden(true)
    }
}

/// One dot per room, in a column on the right edge: filled when done, ringed for
/// the room being scanned, faint for the rooms still to come.
private struct RoomProgressDots: View {
    let scan: ScanState

    private enum Status {
        case done, current, upcoming
    }

    var body: some View {
        VStack(spacing: 10) {
            ForEach(scan.rooms) { room in
                dot(status(of: room))
                    .frame(width: 14, height: 14)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .background(.black.opacity(0.45), in: Capsule())
        .animation(.cap, value: scan.completed)
        .animation(.cap, value: scan.index)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rooms")
        .accessibilityValue(summary)
    }

    private func status(of room: RoomKind) -> Status {
        if scan.completed.contains(room) { return .done }
        return !scan.isFinished && scan.currentRoom == room ? .current : .upcoming
    }

    @ViewBuilder
    private func dot(_ status: Status) -> some View {
        switch status {
        case .done:
            Circle().fill(.white).frame(width: 10, height: 10)
        case .current:
            ZStack {
                Circle().strokeBorder(.white, lineWidth: 2)
                Circle().fill(.white).frame(width: 6, height: 6)
            }
        case .upcoming:
            Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1.5).frame(width: 10, height: 10)
        }
    }

    private var summary: String {
        scan.rooms.map { room in
            switch status(of: room) {
            case .done: "\(room.name), done"
            case .current: "\(room.name), scanning now"
            case .upcoming: "\(room.name), coming up"
            }
        }
        .joined(separator: ". ")
    }
}

/// Subtle corner brackets and slow vertical scan beam around the perimeter, keeping
/// the center camera feed unobstructed.
private struct ScanReticleOverlay: View {
    let tiltX: Double
    let tiltY: Double
    let isPaused: Bool
    let reduceMotion: Bool

    var body: some View {
        GeometryReader { proxy in
            let insetX: CGFloat = 24
            let topY = proxy.safeAreaInsets.top + 110
            let bottomY = proxy.size.height - proxy.safeAreaInsets.bottom - 290
            let box = CGRect(
                x: insetX + CGFloat(tiltX * 8),
                y: topY + CGFloat(tiltY * 8),
                width: max(proxy.size.width - insetX * 2, 40),
                height: max(bottomY - topY, 80)
            )

            ZStack {
                CornerBrackets(rect: box, length: 20)
                    .stroke(Color.white.opacity(0.42), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))

                if !reduceMotion {
                    TimelineView(.animation(paused: isPaused)) { timeline in
                        let cycle = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.8) / 2.8
                        let y = box.minY + box.height * CGFloat(0.5 - 0.5 * cos(cycle * 2 * .pi))
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [.clear, .white.opacity(0.28), .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: box.width - 12, height: 1.5)
                            .position(x: box.midX, y: y)
                    }
                }
            }
        }
    }
}

private struct CornerBrackets: Shape {
    let rect: CGRect
    let length: CGFloat

    func path(in _: CGRect) -> Path {
        var path = Path()
        let l = min(length, rect.width / 3, rect.height / 3)
        // Top-left
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + l))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + l, y: rect.minY))
        // Top-right
        path.move(to: CGPoint(x: rect.maxX - l, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + l))
        // Bottom-left
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - l))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + l, y: rect.maxY))
        // Bottom-right
        path.move(to: CGPoint(x: rect.maxX - l, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - l))
        return path
    }
}

/// "Done with this room", beside the model. A ring fills while the room is being
/// scanned; the button wakes up when the room looks good.
private struct DoneButton: View {
    let scan: ScanState
    let action: () -> Void

    var body: some View {
        let light = Palette.light

        VStack(spacing: 6) {
            Button(action: action) {
                ZStack {
                    Circle().fill(scan.canFinishRoom ? light.ink : light.paper)
                    Circle().strokeBorder(light.hairline, lineWidth: 3)
                    Circle()
                        .trim(from: 0, to: scan.roomProgress)
                        .stroke(light.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(1.5)
                        .animation(.linear(duration: 0.08), value: scan.roomProgress)
                    Image(systemName: "checkmark")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(scan.canFinishRoom ? light.paper : light.disabled)
                }
                .frame(width: 60, height: 60)
                .contentShape(Circle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .disabled(!scan.canFinishRoom)
            .scaleEffect(scan.canFinishRoom ? 1 : 0.92)
            .animation(.cap, value: scan.canFinishRoom)
            .accessibilityLabel("Done with this room")

            Text("Done with this room")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(scan.canFinishRoom ? light.ink : light.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
        .frame(width: 84)
    }
}

/// H4. A bottom sheet over the frozen, dimmed scan.
private struct PausedPanel: View {
    @Environment(OnboardingModel.self) private var model
    let room: RoomKind?

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.6)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                Text("Scan paused")
                    .font(.screenTitle)
                    .accessibilityAddTraits(.isHeader)
                // Scan progress lives in memory only, so this doesn't promise more than that.
                Text("\(model.scan.isAwaitingNext ? "You finished" : "You were scanning") \(room?.phrase ?? "your space"). Finished rooms are kept for this session, until you close the app.")
                    .font(.body)
                    .padding(.top, 12)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 4) {
                    PrimaryButton("Resume where I left off") { model.resumeScan(restartingRoom: false) }
                    LinkButton("Restart this room") { model.resumeScan(restartingRoom: true) }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 28)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 32)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Palette.light.ink)
            .background(
                Palette.light.paper,
                in: UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
            )
            .background(alignment: .bottom) {
                // Carries the white down under the home indicator.
                Palette.light.paper
                    .frame(height: 80)
                    .offset(y: 60)
            }
            .inverted(false)
        }
        .accessibilityAddTraits(.isModal)
    }
}
