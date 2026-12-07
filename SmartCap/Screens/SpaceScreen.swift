import SwiftUI

/// The 3D space: the apartment as a dollhouse or a top-down plan, for choosing a
/// spot other than the recommended one. The bottle starts off every surface, in a
/// tray at the bottom. Swipe to turn the model, tap a room to look closer, and
/// drag the bottle (or tap a surface) to say where it should live.
struct SpaceScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var controller: SpaceSceneController?
    @State private var session: BottleSession?

    var body: some View {
        Group {
            if let controller, let session {
                SpaceCanvas(controller: controller, session: session)
            } else {
                Color.white.ignoresSafeArea()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            guard controller == nil else {
                controller?.resume()
                return
            }
            model.ensureSpace()
            let controller = SpaceSceneController(space: model.space ?? model.scanPreview)
            controller.reduceMotion = reduceMotion
            controller.setFocus(roomID: model.focusedRoomID, animated: false)
            if let spot = model.chosenSpot {
                controller.restBottle(on: spot.id, animated: false)
            } else {
                // Nothing chosen yet: the bottle waits in its tray.
                controller.restBottleInTray(animated: false)
            }
            self.controller = controller
            session = BottleSession(model: model, controller: controller)
        }
        .onDisappear {
            session?.reset()
            controller?.stop()
        }
    }
}

private struct SpaceCanvas: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let controller: SpaceSceneController
    let session: BottleSession

    /// What the finger on the model is doing.
    private enum Touch {
        /// Carrying the bottle.
        case bottle
        /// On the model: pressing a room, or about to turn it.
        case model(roomID: String?, isTurning: Bool)
    }

    @State private var touch: Touch?
    /// The bottom of the heading and the top of the controls, measured in the
    /// window. The model is framed in whatever is left between them.
    @State private var headingBottom: CGFloat = 0
    @State private var controlsTop: CGFloat = 0
    /// Where each "move to this room" chip is, in the window.
    @State private var chipFrames: [String: CGRect] = [:]
    @State private var isChoosingFromList = false
    @State private var isConfirmingWarning = false
    /// "Keep it here anyway" was tapped: go ahead once the sheet has closed.
    @State private var keepsWarnedSpot = false

    private var isFocused: Bool { model.focusedRoomID != nil }

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let full = CGSize(
                width: proxy.size.width + insets.leading + insets.trailing,
                height: proxy.size.height + insets.top + insets.bottom
            )

            ZStack {
                SpaceSceneView(controller: controller)
                    .ignoresSafeArea()

                // The model's touch surface: carry the bottle, press a room, or swipe to turn.
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .gesture(touchGesture)
                    .simultaneousGesture(pinchGesture)
                    .accessibilityHidden(true)

                RoomLabels(controller: controller, isHidden: isFocused || session.isCarrying)
                    .ignoresSafeArea()

                if model.debug.showSnapRadii {
                    SnapRadii(session: session)
                        .ignoresSafeArea()
                }

                chrome
            }
            // The safe area and the measured text can arrive a moment after the size, so watch them all.
            .onChange(of: [full.width, full.height, insets.top, insets.bottom, headingBottom, controlsTop], initial: true) {
                controller.setViewport(size: full, overview: stage(in: full, insets: insets), focus: stage(in: full, insets: insets).insetBy(dx: 10, dy: 0))
            }
        }
        .foregroundStyle(palette.ink)
        .onChange(of: model.focusedRoomID) { _, roomID in
            session.focusDidChange(to: roomID)
            updateDropZones()
        }
        .onChange(of: chipFrames) {
            updateDropZones()
        }
        .onChange(of: reduceMotion, initial: true) { _, isReduced in
            controller.reduceMotion = isReduced
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { session.reset() }
        }
        .onChange(of: model.rescannedRoomID) { _, roomID in
            // Back from rescanning a room: replay its build here too.
            guard let roomID else { return }
            controller.playRise(roomID: roomID, delay: 0.45)
            model.rescannedRoomID = nil
        }
        .sheet(isPresented: $isChoosingFromList) {
            SurfaceListSheet(surfaces: controller.allSurfaces, rooms: controller.space.rooms, chosenID: model.chosenSpotID) { objectID in
                isChoosingFromList = false
                session.sendFromList(objectID)
            }
        }
        .sheet(isPresented: $isConfirmingWarning, onDismiss: {
            if keepsWarnedSpot {
                keepsWarnedSpot = false
                model.confirmBottleSpot()
            }
        }) {
            if let spot = model.chosenSpot, let warning = spot.warning {
                WarnedSpotSheet(surfaceName: spot.displayName, warning: warning) {
                    isConfirmingWarning = false
                } onKeep: {
                    keepsWarnedSpot = true
                    isConfirmingWarning = false
                }
            }
        }
    }

    /// The tip for where the person is, until they have done it once. A correction
    /// after a missed tap or drop takes its place for a moment.
    private var hint: (text: String, isCorrection: Bool)? {
        if let feedback = session.feedback { return (feedback, true) }
        if session.isCarrying { return nil }
        if isFocused {
            return model.placementTips.hasPlacedBottle ? nil : ("Tap a surface or drag the bottle", false)
        }
        return model.placementTips.hasOpenedRoom ? nil : ("Tap a room", false)
    }

    /// Where the model sits: between the heading and the controls, however tall
    /// the text has made them. Before anything is measured, it falls back to the
    /// space a default-sized layout leaves.
    private func stage(in full: CGSize, insets: EdgeInsets) -> CGRect {
        let top = (headingBottom > 0 ? headingBottom : insets.top + 170) + 8
        let bottom = (controlsTop > 0 ? controlsTop : full.height - insets.bottom - 196) - 8
        return CGRect(x: 16, y: top, width: full.width - 32, height: max(bottom - top, 120))
    }

    private func updateDropZones() {
        session.setDropZones(chipFrames.filter { $0.key != model.focusedRoomID })
    }

    // MARK: Chrome

    private var chrome: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .global).maxY
                } action: { headingBottom = $0 }

            // The model shows through here.
            Color.clear
                .frame(maxWidth: .infinity, minHeight: 120, maxHeight: .infinity)
                .overlay(alignment: .trailing) { roomChips }
                .overlay(alignment: .bottom) { hintPill }
                .allowsHitTesting(false)

            controls
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .global).minY
                } action: { controlsTop = $0 }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // The very largest text sizes would leave no room for the model at all.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .animation(.cap, value: isFocused)
        .animation(.cap, value: session.title)
        .animation(.cap, value: session.note)
        .animation(.cap, value: session.isCarrying)
        .animation(.cap, value: model.chosenSpotID)
        .animation(.cap, value: hint?.text)
    }

    @ViewBuilder
    private var hintPill: some View {
        if let hint {
            Text(hint.text)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(hint.isCorrection ? palette.paper : palette.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(hint.isCorrection ? palette.ink : palette.paper, in: Capsule())
                .overlay(Capsule().strokeBorder(hint.isCorrection ? palette.ink : palette.hairline, lineWidth: 1))
                .padding(.bottom, 4)
                .id(hint.text)
                .transition(.opacity)
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Button {
                    if isFocused {
                        model.unfocusRoom()
                    } else {
                        model.backToRecommendation()
                    }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(RoundIconButtonStyle())
                .accessibilityLabel(isFocused ? "Back to all rooms" : "Back to our suggestion")

                Spacer()
                ViewAngleSwitcher(selection: controller.viewAngle) { angle in
                    controller.setViewAngle(angle)
                    Haptics.play(.rotate)
                    model.log.record("view_angle", ["angle": angle.rawValue])
                }
            }
            .frame(minHeight: 48)

            Text(session.title)
                .font(.system(.title, weight: .light))
                .contentTransition(.opacity)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 14)

            Text(session.note)
                .font(.subheadline)
                .foregroundStyle(palette.secondary)
                .contentTransition(.opacity)
                .lineLimit(4)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(alignment: .bottom) {
                turnButton(steps: -1)
                Spacer(minLength: 8)
                if model.chosenSpotID == nil {
                    BottleTray()
                        .onGeometryChange(for: CGRect.self) { proxy in
                            proxy.frame(in: .global)
                        } action: { frame in
                            // The bottle stands a little above the tray's bottom edge.
                            controller.setTrayPoint(CGPoint(x: frame.midX, y: frame.maxY - 14))
                        }
                        .transition(.opacity)
                    Spacer(minLength: 8)
                }
                turnButton(steps: 1)
            }

            VStack(spacing: 4) {
                PrimaryButton("Keep it here") {
                    // A spot with a heat or humidity warning is confirmed twice.
                    if model.chosenSpotWarning != nil {
                        isConfirmingWarning = true
                    } else {
                        model.confirmBottleSpot()
                    }
                }
                .disabled(model.chosenSpotID == nil)

                // Side by side where they fit, stacked where they don't.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) {
                        rescanControl
                        listButton
                    }
                    VStack(spacing: 0) {
                        rescanControl
                        listButton
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// While the bottle is being carried inside a room, the other rooms line up on
    /// the right edge. Holding the bottle over one for half a second moves there.
    @ViewBuilder
    private var roomChips: some View {
        if isFocused, session.isCarrying {
            VStack(alignment: .trailing, spacing: 8) {
                Text("Hold over a room to move there")
                    .font(.caption)
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 130, alignment: .trailing)
                ForEach(controller.space.rooms.filter { $0.id != model.focusedRoomID }) { room in
                    RoomDropChip(
                        name: room.name,
                        isHovered: session.hoverRoomID == room.id,
                        fillDuration: reduceMotion ? 0 : BottleSession.roomHoverDelay
                    )
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .global)
                    } action: { frame in
                        chipFrames[room.id] = frame
                    }
                }
            }
            .transition(.opacity)
            .accessibilityHidden(true)
        }
    }

    /// Rescanning replays the scan for one room, then comes back here. Inside a
    /// room it is that room; in the overview, a menu of the rooms.
    @ViewBuilder
    private var rescanControl: some View {
        if let roomID = model.focusedRoomID {
            LinkButton("Rescan this room") { model.rescanRoom(roomID) }
        } else {
            Menu {
                ForEach(model.scanRooms) { room in
                    Button(room.name) { model.startScan(redoing: room) }
                }
            } label: {
                Text("Rescan a room")
                    .font(.body)
                    .foregroundStyle(palette.ink)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }

    /// The way to choose a surface without touching the 3D model, which VoiceOver can't reach.
    private var listButton: some View {
        LinkButton("Choose from a list") { isChoosingFromList = true }
            .accessibilityHint("Lists every table and shelf by room")
    }

    private func turnButton(steps: Int) -> some View {
        Button {
            controller.rotate(by: steps)
            didTurn(by: steps)
        } label: {
            Image(systemName: steps < 0 ? "arrow.counterclockwise" : "arrow.clockwise")
        }
        .buttonStyle(RoundIconButtonStyle())
        .accessibilityLabel(steps < 0 ? "Turn left" : "Turn right")
    }

    // MARK: Touch

    private var touchGesture: some Gesture {
        // Global coordinates match the scene view, which fills the whole screen.
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { value in
                if touch == nil {
                    touch = began(at: value.startLocation)
                }
                switch touch {
                case .bottle:
                    session.move(to: value.location)
                case .model(_, let isTurning):
                    let across = abs(value.translation.width)
                    let down = abs(value.translation.height)
                    var turning = isTurning
                    if !turning, max(across, down) > 12 {
                        // The finger moved: this is no longer a tap on a room.
                        controller.setPressedRoom(nil)
                        turning = across > down
                        touch = .model(roomID: nil, isTurning: turning)
                    }
                    if turning {
                        controller.dragRotation(translation: value.translation.width)
                    }
                case nil:
                    break
                }
            }
            .onEnded { value in
                defer {
                    touch = nil
                    controller.setPressedRoom(nil)
                }
                switch touch {
                case .bottle:
                    session.end()
                case .model(let roomID, let isTurning):
                    if isTurning {
                        let steps = controller.endRotation(
                            translation: value.translation.width,
                            predicted: value.predictedEndTranslation.width
                        )
                        if steps != 0 { didTurn(by: steps) }
                    } else if let roomID {
                        model.focusRoom(roomID)
                    } else if isFocused, max(abs(value.translation.width), abs(value.translation.height)) <= 12 {
                        // Inside a room, a tap on a table or shelf sends the bottle there.
                        session.send(to: controller.hit(at: value.startLocation)?.objectID)
                    }
                case nil:
                    break
                }
            }
    }

    /// Works out what a new touch is on: the bottle first, then a room.
    private func began(at point: CGPoint) -> Touch {
        if session.begin(at: point) {
            return .bottle
        }
        // In the overview, the room under the finger lifts, ready to open.
        if !isFocused, let hit = controller.hit(at: point) {
            controller.setPressedRoom(hit.roomID)
            Haptics.play(.roomTap)
            return .model(roomID: hit.roomID, isTurning: false)
        }
        return .model(roomID: nil, isTurning: false)
    }

    /// Pinching in while inside a room goes back out to the whole apartment.
    private var pinchGesture: some Gesture {
        MagnifyGesture()
            .onEnded { value in
                if isFocused, !session.isCarrying, value.magnification < 0.85 {
                    model.unfocusRoom()
                }
            }
    }

    private func didTurn(by steps: Int) {
        Haptics.play(.rotate)
        model.log.record("space_rotated", ["steps": String(steps), "room": model.focusedRoomID ?? "overview"])
    }
}

/// Every surface the bottle can go on, grouped by room, with any warning spelled
/// out. Choosing one places the bottle the same way a tap on the model does.
private struct SurfaceListSheet: View {
    @Environment(\.dismiss) private var dismiss
    let surfaces: [SpaceObject]
    let rooms: [Room]
    let chosenID: String?
    let onSelect: (String) -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(rooms.filter { room in surfaces.contains { $0.roomId == room.id } }) { room in
                    Section(room.name) {
                        ForEach(surfaces.filter { $0.roomId == room.id }) { surface in
                            row(surface)
                        }
                    }
                }
            }
            .navigationTitle("Choose a spot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .tint(.black)
        .preferredColorScheme(.light)
    }

    private func row(_ surface: SpaceObject) -> some View {
        let isChosen = surface.id == chosenID

        return Button {
            onSelect(surface.id)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(surface.titleName)
                        .font(.body)
                        .foregroundStyle(Color.black)
                    if let warning = surface.warning {
                        Label(warning.label, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(Palette.light.secondary)
                    }
                }
                Spacer(minLength: 8)
                if isChosen {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.black)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(surface.titleName)
        .accessibilityValue([surface.warning?.label, isChosen ? "The bottle is here" : nil].compactMap(\.self).joined(separator: ". "))
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }
}

/// Asked before keeping the bottle somewhere with a heat or humidity warning.
/// Picking another spot is the main choice; keeping it anyway is still allowed.
private struct WarnedSpotSheet: View {
    let surfaceName: String
    let warning: SurfaceWarning
    let onPickAnother: () -> Void
    let onKeep: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Keep it on the \(surfaceName)?")
                    .font(.system(.title, weight: .light))
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                Text(warning.risk)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 36)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton("Pick another spot", action: onPickAnother)
                LinkButton("Keep it here anyway", action: onKeep)
            }
        }
        .foregroundStyle(Palette.light.ink)
        .background(Palette.light.paper.ignoresSafeArea())
        .inverted(false)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// Where the bottle waits before it has been put anywhere: a dashed outline at
/// the bottom of the screen. The bottle itself is in the 3D scene, drawn inside it.
private struct BottleTray: View {
    @Environment(\.palette) private var palette

    var body: some View {
        RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
            .strokeBorder(palette.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
            .frame(width: 124, height: 76)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Another room, as a place to carry the bottle to. It fills in while the bottle
/// is held over it; when it is full, the view moves to that room.
private struct RoomDropChip: View {
    @Environment(\.palette) private var palette
    let name: String
    let isHovered: Bool
    let fillDuration: TimeInterval

    var body: some View {
        HStack(spacing: 6) {
            Text(name)
            Image(systemName: "arrow.right")
                .font(.caption.weight(.semibold))
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(isHovered ? palette.paper : palette.ink)
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(isHovered ? palette.ink : palette.paper, in: Capsule())
        .overlay(Capsule().strokeBorder(palette.ink, style: StrokeStyle(lineWidth: 1.5, dash: isHovered ? [] : [4, 4])))
        .fixedSize()
        .animation(isHovered ? .linear(duration: fillDuration) : .cap, value: isHovered)
    }
}

/// The choice of views in the top-right corner: the 3D dollhouse or the top-down plan.
private struct ViewAngleSwitcher: View {
    @Environment(\.palette) private var palette
    let selection: ViewAngle
    let onSelect: (ViewAngle) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(ViewAngle.allCases) { angle in
                let isSelected = angle == selection
                Button {
                    onSelect(angle)
                } label: {
                    Text(angle.label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(isSelected ? palette.paper : palette.ink)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 40)
                        .background(isSelected ? palette.ink : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(angle.accessibilityLabel)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(palette.paper, in: Capsule())
        .overlay(Capsule().strokeBorder(palette.hairline, lineWidth: 1))
        .animation(.cap, value: selection)
    }
}

/// The floating label above each room. It follows the model as the camera moves
/// and always faces the viewer.
private struct RoomLabels: View {
    @Environment(OnboardingModel.self) private var model
    let controller: SpaceSceneController
    let isHidden: Bool

    var body: some View {
        let camera = controller.camera
        // Where the bottle stands, so a label never sits on top of it.
        let bottle = controller.bottleObjectID
            .flatMap { controller.space.object($0) }
            .map { camera.project($0.topCentre) }

        ZStack {
            ForEach(controller.space.rooms) { room in
                let point = camera.project(SIMD3(room.centre.x, 1.15, room.centre.z))
                let coversBottle = bottle.map { abs($0.x - point.x) < 60 && abs($0.y - 22 - point.y) < 44 } ?? false
                RoomLabel(name: room.name) {
                    model.focusRoom(room.id)
                }
                .opacity(coversBottle ? 0 : 1)
                .allowsHitTesting(!coversBottle)
                .accessibilityHidden(coversBottle)
                .position(point)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .opacity(isHidden ? 0 : 1)
        .allowsHitTesting(!isHidden)
        .accessibilityHidden(isHidden)
        .animation(.cap, value: isHidden)
    }
}

private struct RoomLabel: View {
    @Environment(\.palette) private var palette
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(name)
                .font(.footnote)
                .foregroundStyle(palette.ink)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(palette.paper, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(palette.ink.opacity(0.18), lineWidth: 1)
                )
                .fixedSize()
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(name)
        .accessibilityHint("Opens this room")
    }
}

/// Debug: the circle around each surface that the bottle snaps into.
private struct SnapRadii: View {
    let session: BottleSession

    var body: some View {
        let radius = session.snapRadius

        ZStack {
            ForEach(session.targets(), id: \.id) { target in
                Circle()
                    .strokeBorder(Color(white: 0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    .frame(width: radius * 2, height: radius * 2)
                    .position(target.point)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
