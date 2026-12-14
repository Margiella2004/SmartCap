import AchooDesignSystem
import SwiftUI
import UIKit

/// H3 and H4. The live camera scan, one room at a time.
///
/// Layout: close at the top left, the instruction pill at the top centre, a
/// column of room dots on the right edge, the camera in the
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
                if !model.confirmedRooms.isEmpty, !scan.isBlockedByCamera {
                    RoomsDock()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 10)
                        .transition(.scale(scale: 0.6, anchor: .bottomLeading).combined(with: .opacity))
                }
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
            }

            if let room = scan.celebratedRoom {
                RoomDoneCard(room: room)
                    .offset(y: -40)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
                    .zIndex(1)
            }

            if case .confirm(let room) = model.scanStage {
                RoomScannedCard(room: room)
                    .transition(.opacity)
                    .zIndex(3)
            }

            if model.scanStage.isAR {
                ARPlacementView()
                    .transition(.opacity)
                    .zIndex(4)
            }

            if model.isScanPaused {
                PausedPanel(onStop: { isConfirmingStop = true })
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .animation(.cap, value: scan.index)
        .animation(.cap, value: scan.isFinished)
        .animation(.cap, value: scan.isAwaitingNext)
        .animation(.cap, value: scan.celebratedRoom)
        .animation(.cap, value: model.isScanPaused)
        .animation(.cap, value: scan.isBlockedByCamera)
        .animation(DS.Motion.springStandard, value: model.scanStage)
        .animation(DS.Motion.springStandard, value: model.confirmedRooms)
        .sheet(isPresented: roomsListBinding) {
            RoomsListSheet().environment(model)
        }
        .sheet(isPresented: routineEditorBinding) {
            RoutineEditorSheet().environment(model)
        }
        .sheet(isPresented: anchorQuestionBinding) {
            AnchorTimeSheet(offersNotNow: true, source: "routine").environment(model)
        }
        .onChange(of: model.scanStage.isAR) { _, isAR in
            // ARKit and the plain camera preview can't both hold the camera.
            if isAR { feed.stop() } else if showsCamera, !model.isScanPaused { feed.start() }
        }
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

    private var roomsListBinding: Binding<Bool> {
        Binding(get: { model.isRoomsListPresented && model.isScanPresented }, set: { model.isRoomsListPresented = $0 })
    }

    private var routineEditorBinding: Binding<Bool> {
        Binding(get: { model.isRoutineEditorPresented && model.isScanPresented }, set: { model.isRoutineEditorPresented = $0 })
    }

    private var anchorQuestionBinding: Binding<Bool> {
        Binding(
            get: { model.isAnchorQuestionPresented && model.isScanPresented && !model.isRoutineEditorPresented },
            set: { model.isAnchorQuestionPresented = $0 }
        )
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
            BrandColor.ink.ignoresSafeArea()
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

    /// Close on the left, the instruction in the middle.
    private var topBar: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                isConfirmingStop = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 1))
                    .frame(width: BrandSize.touch, height: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Stop scanning")

            instructionPill
                .frame(maxWidth: .infinity, minHeight: 45)

            // Balances the close button, so the pill sits in the centre.
            Color.clear.frame(width: BrandSize.touch, height: BrandSize.touch)
        }
        .padding(.top, 4)
    }

    /// The coaching line in a white capsule. While a room is being scanned the
    /// capsule fills with the accent from the left.
    @ViewBuilder
    private var instructionPill: some View {
        let scan = model.scan
        let isFilling = !scan.isAwaitingNext && !scan.isFinished
        if !scan.instruction.isEmpty {
            Text(scan.instruction)
                .achooTypography(BrandType.action)
                .foregroundStyle(BrandColor.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
                .frame(minWidth: 187, minHeight: 45)
                .background {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            BrandColor.card
                            BrandColor.accent
                                .frame(width: proxy.size.width * (isFilling ? scan.roomProgress : 0))
                                .animation(.linear(duration: 0.1), value: scan.roomProgress)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .id(scan.instruction)
                .transition(.asymmetric(
                    insertion: reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity),
                    removal: .opacity
                ))
                .animation(.cap, value: scan.instruction)
                .accessibilityValue(isFilling ? "\(Int(scan.roomProgress * 100)) percent" : "")
        }
    }

    /// "Found Nightstand", under the instruction, as furniture appears in the model.
    @ViewBuilder
    private var detectedObject: some View {
        ZStack {
            if let detected = model.scan.detectedObjectName, !model.scan.isFinished {
                Label("Found \(detected)", systemImage: "cube")
                    .achooTypography(BrandType.badge)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).strokeBorder(.white.opacity(0.22), lineWidth: 1))
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .animation(.cap, value: model.scan.detectedObjectName)
    }

    /// While a room is being scanned: the room list on the left, "Done with
    /// this room" in the middle, and the miniature in a small white card.
    /// Between rooms: one white card with the list, the miniature and "Next".
    @ViewBuilder
    private var bottomCard: some View {
        let scan = model.scan
        let light = Palette.light
        let miniature = ScanMiniSpaceView(
            space: model.scanPreview,
            built: scan.builtRooms,
            currentRoom: scan.isFinished ? nil : scan.currentRoom,
            progress: scan.roomProgress,
            isTurning: !model.isScanPaused && !scan.isFinished,
            summary: scan.isFinished ? "All rooms mapped" : "Mapping \(scan.currentRoom?.name ?? "your space")"
        )

        if scan.isAwaitingNext || scan.isFinished {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 12) {
                    ScanRoomList(scan: scan, status: roomStatus, onDark: false)
                    Spacer(minLength: 0)
                    miniature.frame(width: 126, height: 101)
                }
                .padding(.leading, 9)
                .padding(.trailing, 16)

                if scan.isAwaitingNext, let next = scan.nextRoom {
                    PrimaryButton("Next: \(next.name)") { model.startNextRoom() }
                        .transition(.opacity.combined(with: .offset(y: 8)))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 45)
            .padding(.bottom, 14)
            .overlay(alignment: .topTrailing) {
                if !scan.isFinished {
                    EditPill { model.pauseScan() }
                        .padding(.trailing, 17)
                        .padding(.top, 5)
                }
            }
            .foregroundStyle(light.ink)
            .background(light.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .inverted(false)
            .transition(.opacity.combined(with: .offset(y: 12)))
        } else {
            HStack(alignment: .bottom, spacing: 0) {
                ScanRoomList(scan: scan, status: roomStatus, onDark: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                DoneButton(scan: scan) { model.finishCurrentRoom() }
                    .padding(.bottom, 20)
                miniature
                    .frame(width: 92, height: 62)
                    .frame(width: 107, height: 97)
                    .background(light.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, -3)
            .padding(.bottom, 6)
            .transition(.opacity)
        }
    }

    private var roomStatus: String {
        let scan = model.scan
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
                .achooTypography(BrandType.section)
                .accessibilityAddTraits(.isHeader)
            Text(isRedo
                ? "Scanning needs the camera, so this room hasn't been rescanned. Turn the camera on in Settings, or go back to your space."
                : "Scanning needs the camera, so nothing has been scanned. Turn the camera on in Settings, or skip scanning and we'll suggest a room from your routine.")
                .achooTypography(BrandType.searchLabel)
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
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card))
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
                .foregroundStyle(BrandColor.success)
                .accessibilityHidden(true)
            Text("Done with \(room.phrase)")
                .achooTypography(BrandType.action)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(BrandColor.ink)
        .padding(.horizontal, 26)
        .padding(.vertical, 18)
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 18, y: 6)
        // VoiceOver hears this as an announcement instead.
        .accessibilityHidden(true)
    }
}

/// "Room 1 of 3" over the rooms in order: the current one bold with a filled
/// dot, finished ones ticked, the rest ringed and quiet.
private struct ScanRoomList: View {
    let scan: ScanState
    let status: String
    let onDark: Bool

    private enum Status { case done, current, upcoming }

    private var ink: Color { onDark ? .white : BrandColor.ink }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(status)
                .achooTypography(BrandType.footnote)
                .foregroundStyle(ink)
                .padding(.bottom, 2)
            ForEach(scan.rooms) { room in
                let state = status(of: room)
                HStack(spacing: 9) {
                    dot(state).frame(width: 9, height: 9)
                    Text(room.name)
                        .achooTypography(state == .current ? BrandType.fieldValue : BrandType.searchLabel)
                        .foregroundStyle(ink.opacity(state == .upcoming ? 0.6 : 1))
                        .lineLimit(1)
                }
            }
        }
        .animation(.cap, value: scan.completed)
        .animation(.cap, value: scan.index)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rooms, \(status)")
        .accessibilityValue(summary)
    }

    private func status(of room: RoomKind) -> Status {
        if !scan.isFinished, scan.currentRoom == room { return .current }
        return scan.completed.contains(room) ? .done : .upcoming
    }

    @ViewBuilder
    private func dot(_ status: Status) -> some View {
        switch status {
        case .current:
            Circle().fill(ink)
        case .done:
            Image(systemName: "checkmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(ink)
        case .upcoming:
            Circle().strokeBorder(ink.opacity(0.6), lineWidth: 1)
        }
    }

    private var summary: String {
        scan.rooms.map { room in
            switch status(of: room) {
            case .done: "\(room.name), done"
            case .current: scan.isAwaitingNext ? "\(room.name), done" : "\(room.name), scanning now"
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

/// "Done with this room": the round accent button under the viewfinder. A
/// ring fills while the room is being scanned; it wakes up when the room looks good.
private struct DoneButton: View {
    let scan: ScanState
    let action: () -> Void

    var body: some View {
        let light = Palette.light

        Button(action: action) {
            ZStack {
                Circle().fill(light.accent.opacity(scan.canFinishRoom ? 1 : 0.35))
                Circle().strokeBorder(.white.opacity(scan.canFinishRoom ? 1 : 0.35), lineWidth: 2)
                if !scan.canFinishRoom {
                    Circle()
                        .trim(from: 0, to: scan.roomProgress)
                        .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(1)
                        .animation(.linear(duration: 0.08), value: scan.roomProgress)
                }
                Image(systemName: "checkmark")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(scan.canFinishRoom ? light.onAccent : .white.opacity(0.7))
            }
            .frame(width: 60, height: 60)
            .contentShape(Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!scan.canFinishRoom)
        .scaleEffect(scan.canFinishRoom ? 1 : 0.92)
        .animation(.cap, value: scan.canFinishRoom)
        .accessibilityLabel("Done with this room")
    }
}

/// H4. The scan, paused: the model so far on paper, and the rooms with where
/// each one stands. "edit" swaps the status for reset and remove.
private struct PausedPanel: View {
    @Environment(OnboardingModel.self) private var model
    let onStop: () -> Void

    @State private var isEditing = false

    private enum Status { case finished, scanning, waiting }

    var body: some View {
        let scan = model.scan

        VStack(spacing: 0) {
            ZStack {
                Text("Scanning paused")
                    .achooTypography(BrandType.action)
                    .foregroundStyle(BrandColor.ink)
                    .frame(minWidth: 187, minHeight: 45)
                    .background(BrandColor.accent.opacity(0.55), in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    Button(action: onStop) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(BrandColor.ink, in: Circle())
                            .frame(width: BrandSize.touch, height: BrandSize.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("Stop scanning")
                    Spacer()
                }
            }
            .padding(.top, 4)

            ScanMiniSpaceView(
                space: model.scanPreview,
                built: scan.builtRooms,
                currentRoom: scan.currentRoom,
                progress: scan.roomProgress,
                isTurning: false,
                summary: "Your space so far"
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, BrandSpace.small)

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Rooms")
                        .achooTypography(BrandType.section)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    EditPill(isEditing: isEditing) {
                        withAnimation(DS.Motion.fadeQuick) { isEditing.toggle() }
                    }
                }
                .padding(.leading, 9)

                ForEach(Array(scan.rooms.enumerated()), id: \.element) { index, room in
                    let state = status(of: room, in: scan)
                    HStack(spacing: 10) {
                        Text(room.name)
                            .achooTypography(state == .waiting ? BrandType.searchLabel : BrandType.fieldValue)
                            .foregroundStyle(state == .waiting ? DS.Colour.inkSecondary : DS.Colour.ink)
                        if !isEditing { chip(state) }
                        Spacer(minLength: BrandSpace.tight)
                        if isEditing {
                            let isCurrent = scan.currentRoom == room
                            rowButton("arrow.clockwise", label: "Scan \(room.name) again", isRed: false) { reset(room) }
                                .disabled(!isCurrent)
                                .opacity(isCurrent ? 1 : 0.4)
                            rowButton("xmark", label: "Remove \(room.name)", isRed: true) { remove(room) }
                                .disabled(isCurrent || scan.rooms.count <= 1)
                                .opacity(isCurrent || scan.rooms.count <= 1 ? 0.4 : 1)
                        } else {
                            mark(state)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: BrandSize.touch)
                    .overlay(alignment: .bottom) {
                        if index < scan.rooms.count - 1 {
                            Rectangle().fill(DS.Colour.line).frame(height: 1)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }

                if !isEditing {
                    PrimaryButton("Resume scanning") { model.resumeScan(restartingRoom: false) }
                        .padding(.top, BrandSpace.small)
                        .padding(.horizontal, 6)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 14)
            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper.ignoresSafeArea())
        .inverted(false)
        .accessibilityAddTraits(.isModal)
    }

    private func status(of room: RoomKind, in scan: ScanState) -> Status {
        if scan.completed.contains(room) { return .finished }
        return scan.currentRoom == room ? .scanning : .waiting
    }

    private func chip(_ status: Status) -> some View {
        let (text, colour): (String, Color) = switch status {
        case .finished: ("Finished", BrandColor.successSurface)
        case .scanning: ("Scanning", Color(red: 0.96, green: 0.92, blue: 0.76))
        case .waiting: ("Yet to do", BrandColor.quiet)
        }
        return Text(text)
            .achooTypography(BrandType.footnote)
            .foregroundStyle(DS.Colour.ink)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(colour, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
    }

    @ViewBuilder
    private func mark(_ status: Status) -> some View {
        switch status {
        case .finished:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(BrandColor.success)
        case .scanning:
            Image(systemName: "largecircle.fill.circle")
                .font(.system(size: 18))
                .foregroundStyle(Color(red: 0.72, green: 0.33, blue: 0.05))
        case .waiting:
            Image(systemName: "circle")
                .font(.system(size: 18))
                .foregroundStyle(DS.Colour.ink)
        }
    }

    private func rowButton(_ symbol: String, label: String, isRed: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isRed ? Color(red: 0.72, green: 0.11, blue: 0.11) : DS.Colour.ink)
                .frame(width: 32, height: 32)
                .background(isRed ? Color(red: 0.99, green: 0.91, blue: 0.9) : BrandColor.quiet, in: Circle())
                .frame(width: 38, height: BrandSize.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// Scans the room in progress again from its start.
    private func reset(_ room: RoomKind) {
        guard model.scan.currentRoom == room else { return }
        isEditing = false
        model.resumeScan(restartingRoom: true)
    }

    /// Takes a room that isn't being scanned out of this scan.
    private func remove(_ room: RoomKind) {
        guard let index = model.scan.rooms.firstIndex(of: room), index != model.scan.index,
              model.scan.rooms.count > 1 else { return }
        withAnimation(DS.Motion.springStandard) {
            model.scan.rooms.remove(at: index)
            model.scan.completed.removeAll { $0 == room }
            if index < model.scan.index { model.scan.index -= 1 }
        }
        model.log.record("scan_room_removed", ["room": room.rawValue])
    }
}
