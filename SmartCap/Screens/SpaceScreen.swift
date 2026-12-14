import AchooDesignSystem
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
                BrandColor.paper.ignoresSafeArea()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: model.spaceRevision) {
            // "Fix your model" changed the furniture: build the scene again.
            session?.reset()
            controller?.stop()
            controller = nil
            session = nil
            build()
        }
        .onAppear {
            guard controller == nil else {
                controller?.resume()
                return
            }
            build()
        }
        .onDisappear {
            session?.reset()
            controller?.stop()
        }
    }

    private func build() {
        do {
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
    /// The room whose routine tag is open, if one is.
    @State private var openTag: RoomKind?
    @State private var isConfirmingWarning = false
    /// "Keep it here anyway" was tapped: go ahead once the sheet has closed.
    @State private var keepsWarnedSpot = false
    @State private var isFixingModel = false
    /// Where the bottle was before the last placement, while "Undo" shows.
    @State private var undo: (spot: String?, id: UUID)?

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

                RoomLabels(controller: controller, isHidden: isFocused || session.isCarrying, openTag: $openTag)
                    .ignoresSafeArea()

                EditorMarkers(controller: controller, isHidden: session.isCarrying) { objectID in
                    controller.restBottle(on: objectID, animated: true)
                    model.useSuggestedSpot()
                }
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
        .onChange(of: model.chosenSpotID) { old, new in
            // "Undo" stays for 4 seconds after each placement.
            guard new != nil, old != new else { return }
            let mark = UUID()
            undo = (old, mark)
            Task { @MainActor in
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
                if undo?.id == mark { undo = nil }
            }
        }
        .onChange(of: model.reorderSuggestion?.id) { _, id in
            if id != nil { model.log.record("reorder_suggestion_shown") }
        }
        .onChange(of: model.focusedRoomID) { _, roomID in
            session.focusDidChange(to: roomID)
            openTag = nil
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
        .sheet(isPresented: $isFixingModel) {
            FixModelSheet().environment(model)
        }
        .alert("Your spot changed. Pick a new one?", isPresented: Binding(
            get: { model.spotChangedPrompt }, set: { model.spotChangedPrompt = $0 }
        )) {
            Button("OK") {}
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
                .overlay(alignment: .topLeading) { unassignedTag }
                .overlay(alignment: .bottom) { hintPill.allowsHitTesting(false) }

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
                .achooTypography(BrandType.medium)
                .multilineTextAlignment(.center)
                .foregroundStyle(hint.isCorrection ? BrandColor.warningInk : palette.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(hint.isCorrection ? BrandColor.warning : palette.card, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).strokeBorder(palette.hairline, lineWidth: 1))
                .padding(.bottom, 4)
                .id(hint.text)
                .transition(.opacity)
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                // Back only inside a room, or when this was opened from somewhere to go back to.
                if isFocused || model.path.count > 1 {
                    Button {
                        if isFocused {
                            model.unfocusRoom()
                        } else if model.path.contains(.spot) {
                            model.backToRecommendation()
                        } else {
                            model.path.removeLast()
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .buttonStyle(RoundIconButtonStyle())
                    .accessibilityLabel(isFocused ? "Back to all rooms" : "Back")
                }

                Spacer()
                if !isFocused {
                    Button { isFixingModel = true } label: { Image(systemName: "wrench.adjustable") }
                        .buttonStyle(RoundIconButtonStyle())
                        .accessibilityLabel("Fix your model")
                }
                ViewAngleSwitcher(selection: controller.viewAngle) { angle in
                    controller.setViewAngle(angle)
                    Haptics.play(.rotate)
                    model.log.record("view_angle", ["angle": angle.rawValue])
                }
            }
            .frame(minHeight: 48)

            Text(session.title)
                .achooTypography(BrandType.welcome)
                .contentTransition(.opacity)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 14)

            Text(session.note)
                .achooTypography(BrandType.body)
                .foregroundStyle(palette.secondary)
                .contentTransition(.opacity)
                .lineLimit(4)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            if !session.isCarrying, let entry = model.reorderSuggestion {
                Button {
                    model.takeDoseAfter(entry)
                } label: {
                    Text("Take your dose after \(AnchorCopy.gerund(for: entry.name)) instead?")
                        .achooTypography(BrandType.lead)
                        .underline()
                        .foregroundStyle(palette.ink)
                        .multilineTextAlignment(.leading)
                        .frame(minHeight: BrandSize.touch, alignment: .leading)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if !session.isCarrying, model.setup.dosePosition != nil {
                RoutineRibbon()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if !session.isCarrying, let name = model.suggestedSpotName {
                Button("Use our suggestion: the \(name)") {
                    if let id = model.spotSuggestion?.objectId {
                        controller.restBottle(on: id, animated: true)
                        model.useSuggestedSpot()
                    }
                }
                .buttonStyle(CapsuleChoiceStyle(isFilled: false))
                .transition(.opacity)
            }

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
                PrimaryButton("Save spot") {
                    // A spot with a heat or humidity warning is confirmed twice.
                    if model.chosenSpotWarning != nil {
                        isConfirmingWarning = true
                    } else {
                        model.confirmBottleSpot()
                    }
                }
                .disabled(model.chosenSpotID == nil)

                if let undo, !session.isCarrying {
                    LinkButton("Undo") {
                        if let spot = undo.spot {
                            controller.restBottle(on: spot, animated: true)
                            model.setBottleSpot(spot)
                        } else {
                            controller.restBottleInTray(animated: true)
                            model.chosenSpotID = nil
                        }
                        Haptics.play(.returnToTray)
                        model.log.record("bottle_undo")
                        self.undo = nil
                    }
                    .transition(.opacity)
                } else {
                    rescanControl
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Activities with no room have no room to hang their tag on, so it sits in
    /// the corner of the overview.
    @ViewBuilder
    private var unassignedTag: some View {
        if !isFocused, !session.isCarrying,
           let group = model.routineGroups.first(where: { $0.room == .other }) {
            RoutineTag(
                room: .other, name: RoomKind.other.groupTitle, items: group.items,
                isOpen: openTag == .other,
                onToggle: { openTag = openTag == .other ? nil : .other },
                onOpenRoom: nil
            )
            .padding(.top, 4)
            .transition(.opacity)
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
                    .achooTypography(BrandType.searchLabel)
                    .foregroundStyle(palette.ink)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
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
        openTag = nil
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
                    .achooTypography(BrandType.welcome)
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                Text(warning.risk)
                    .achooTypography(BrandType.searchLabel)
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
        .presentationCornerRadius(0)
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
                        .achooTypography(BrandType.medium)
                        .foregroundStyle(palette.ink)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 40)
                        .background(isSelected ? palette.selection : Color.clear, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(angle.accessibilityLabel)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(palette.card, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).strokeBorder(palette.hairline, lineWidth: 1))
        .animation(.cap, value: selection)
    }
}

/// The tag floating above each room. It follows the model as the camera moves and
/// always faces the viewer. A room with activities reads "2 routines · Bedroom";
/// tapping it opens the tag in place to show them.
private struct RoomLabels: View {
    @Environment(OnboardingModel.self) private var model
    let controller: SpaceSceneController
    let isHidden: Bool
    @Binding var openTag: RoomKind?

    var body: some View {
        let camera = controller.camera
        let groups = model.routineGroups
        // Where the bottle stands, so a tag never sits on top of it.
        let bottle = controller.bottleObjectID
            .flatMap { controller.space.object($0) }
            .map { camera.project($0.topCentre) }

        GeometryReader { proxy in
            ZStack {
                ForEach(controller.space.rooms) { room in
                    let point = camera.project(SIMD3(room.centre.x, 1.15, room.centre.z))
                    let isOpen = openTag == room.kind
                    let coversBottle = !isOpen
                        && (bottle.map { abs($0.x - point.x) < 60 && abs($0.y - 22 - point.y) < 44 } ?? false)
                    RoutineTag(
                        room: room.kind, name: room.name,
                        items: groups.first { $0.room == room.kind }?.items ?? [],
                        isOpen: isOpen,
                        onToggle: { openTag = isOpen ? nil : room.kind },
                        onOpenRoom: {
                            openTag = nil
                            model.focusRoom(room.id)
                        }
                    )
                    .opacity(coversBottle ? 0 : 1)
                    .allowsHitTesting(!coversBottle)
                    .accessibilityHidden(coversBottle)
                    // An open tag is wider, so it is kept inside the screen.
                    .position(
                        x: isOpen ? min(max(point.x, 136), max(proxy.size.width - 136, 136)) : point.x,
                        y: isOpen ? min(max(point.y, 250), max(proxy.size.height - 330, 250)) : point.y
                    )
                    .zIndex(isOpen ? 1 : 0)
                }
            }
        }
        .opacity(isHidden ? 0 : 1)
        .allowsHitTesting(!isHidden)
        .accessibilityHidden(isHidden)
        .animation(.cap, value: isHidden)
        .animation(.cap, value: openTag)
    }
}

/// One room's tag. Closed, it is a small label: "2 routines · Bedroom", or just
/// the room's name if nothing happens there. Open, it lists the room's
/// activities; the pencil turns them into checkboxes, so the ticked ones can be
/// moved to another room or removed.
private struct RoutineTag: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.palette) private var palette

    let room: RoomKind
    let name: String
    let items: [RoutineItem]
    let isOpen: Bool
    let onToggle: () -> Void
    /// Zooms into the room. `nil` for the unassigned tag, which has no room.
    let onOpenRoom: (() -> Void)?

    @State private var isEditing = false
    @State private var selection: Set<UUID> = []

    private var title: String {
        items.isEmpty ? name : RoutineGroup(room: room, items: items).summary
    }

    var body: some View {
        Group {
            if isOpen, !items.isEmpty {
                card
            } else {
                tag
            }
        }
        .onChange(of: isOpen) {
            isEditing = false
            selection = []
        }
        .onChange(of: items.isEmpty) { _, isEmpty in
            // Everything was moved out or removed: close up.
            if isEmpty, isOpen { onToggle() }
        }
    }

    private var tag: some View {
        Button {
            if items.isEmpty {
                onOpenRoom?()
            } else {
                onToggle()
                Haptics.play(.select)
            }
        } label: {
            Text(title)
                .achooTypography(BrandType.metadata)
                .foregroundStyle(palette.ink)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(palette.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                        .strokeBorder(palette.ink.opacity(0.18), lineWidth: 1)
                )
                .fixedSize()
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(title)
        .accessibilityHint(items.isEmpty ? "Opens this room" : "Shows the activities in this room")
        .accessibilityAction(named: "Open room") { onOpenRoom?() }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 2) {
                Text(name)
                    .achooTypography(BrandType.strong)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                iconButton(isEditing ? "checkmark" : "pencil", label: isEditing ? "Done editing" : "Edit activities") {
                    isEditing.toggle()
                    selection = []
                    Haptics.play(.select)
                }
                iconButton("xmark", label: "Close", action: onToggle)
            }

            ForEach(items) { item in
                Rectangle().fill(palette.hairline).frame(height: 1)
                row(item)
            }

            Rectangle().fill(palette.hairline).frame(height: 1)
            footer
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 4)
        .frame(width: 248)
        .foregroundStyle(palette.ink)
        .background(palette.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                .strokeBorder(palette.ink, lineWidth: 1)
        )
        .animation(.cap, value: isEditing)
    }

    private func iconButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .achooTypography(BrandType.badge)
                .frame(width: 40, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func row(_ item: RoutineItem) -> some View {
        if isEditing {
            let isSelected = selection.contains(item.id)
            Button {
                if isSelected {
                    selection.remove(item.id)
                } else {
                    selection.insert(item.id)
                }
                Haptics.play(.select)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .accessibilityHidden(true)
                    Text(item.name)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .achooTypography(BrandType.body)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityHint("Select to move or remove")
        } else {
            Text(item.name)
                .achooTypography(BrandType.body)
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if isEditing {
            HStack(spacing: 8) {
                Menu {
                    ForEach(RoomKind.assignable.filter { $0 != room }) { other in
                        Button(other.name) { move(to: other) }
                    }
                    if room != .other {
                        Button(RoomKind.other.groupTitle) { move(to: .other) }
                    }
                } label: {
                    Text("Move to")
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Move selected activities to another room")
                Spacer(minLength: 8)
                Button("Remove") {
                    model.removeActivities(selection)
                    selection = []
                    Haptics.play(.drop)
                }
                .frame(minHeight: 44)
                .padding(.trailing, 8)
                .buttonStyle(.plain)
                .accessibilityLabel("Remove selected activities")
            }
            .achooTypography(BrandType.medium)
            .foregroundStyle(selection.isEmpty ? palette.disabled : palette.ink)
            .disabled(selection.isEmpty)
        } else if let onOpenRoom {
            Button("Open room", action: onOpenRoom)
                .achooTypography(BrandType.medium)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
        }
    }

    private func move(to other: RoomKind) {
        model.moveActivities(selection, to: other)
        selection = []
        Haptics.play(.drop)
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

/// The markers that stand on the furniture inside a room (Part 8.4): each
/// pinned activity as a small capsule, and the suggested spot as a hollow bottle.
private struct EditorMarkers: View {
    @Environment(OnboardingModel.self) private var model
    let controller: SpaceSceneController
    let isHidden: Bool
    let onUseSuggestion: (String) -> Void

    var body: some View {
        let camera = controller.camera
        let space = controller.space
        let roomID = model.focusedRoomID
        let anchorId = model.timeAnchorEntry?.id
        let time = model.setup.scheduleAnchor?.usualTime.text
        // Several activities can share one surface: they stack upward.
        let pinned = model.setup.activities.compactMap { entry -> (RoutineEntry, SpaceObject)? in
            guard let object = model.pins[entry.id].flatMap({ space.object($0) }), object.roomId == roomID else { return nil }
            return (entry, object)
        }

        ZStack {
            ForEach(Array(pinned.enumerated()), id: \.element.0.id) { index, item in
                let earlier = pinned[..<index].filter { $0.1.id == item.1.id }.count
                let point = camera.project(item.1.topCentre + SIMD3(0, 0.04, 0))
                VStack(spacing: 0) {
                    HStack(spacing: 4) {
                        Image(systemName: item.0.icon).font(.system(size: 11)).accessibilityHidden(true)
                        Text(item.0.id == anchorId && time != nil ? "\(item.0.name) · \(time ?? "")" : item.0.name)
                            .achooTypography(BrandType.metadata)
                    }
                    .foregroundStyle(DS.Colour.ink)
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).strokeBorder(BrandColor.cardBorder) }
                    Rectangle().fill(DS.Colour.ink).frame(width: 1, height: 8)
                }
                .opacity(model.setup.stalePinNote == nil ? 1 : 0.5)
                // Clear of the bottle when it stands on the same surface.
                .position(
                    x: point.x,
                    y: point.y - 16 - CGFloat(earlier) * 26 - (controller.bottleObjectID == item.1.id ? 34 : 0)
                )
                .allowsHitTesting(false)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(item.0.name), on the \(item.1.displayName)")
            }

            // No spot saved yet: a hollow bottle on the suggested surface. Tap it to place the bottle there.
            if model.chosenSpotID == nil, let id = model.spotSuggestion?.objectId,
               let object = space.object(id), object.roomId == roomID {
                let point = camera.project(object.topCentre)
                Button { onUseSuggestion(id) } label: {
                    VStack(spacing: 1) {
                        RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(DS.Colour.ink, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                            .frame(width: 12, height: 5)
                        RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(DS.Colour.ink, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                            .frame(width: 18, height: 24)
                    }
                    .frame(width: BrandSize.touch, height: BrandSize.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .position(x: point.x, y: point.y - 16)
                .accessibilityLabel("Suggested spot: the \(object.displayName). Places your bottle here")
            }
        }
        .opacity(isHidden || roomID == nil ? 0 : 1)
        .allowsHitTesting(!isHidden && roomID != nil)
        .animation(.cap, value: isHidden)
        .animation(.cap, value: roomID)
    }
}
