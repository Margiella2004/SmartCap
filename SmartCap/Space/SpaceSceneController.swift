import Observation
import QuartzCore
import SceneKit
import SwiftUI

/// The ways of looking at the apartment.
enum ViewAngle: String, CaseIterable, Identifiable, Sendable {
    /// The dollhouse: corner-on, from about 35° above.
    case dollhouse
    /// Straight down, like a floor plan.
    case topDown

    var id: String { rawValue }

    var label: String {
        switch self {
        case .dollhouse: "3D"
        case .topDown: "Top"
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .dollhouse: "3D view"
        case .topDown: "Top-down view"
        }
    }

    /// Radians above the horizon.
    var pitch: Double {
        switch self {
        case .dollhouse: OrthoCamera.defaultPitch
        case .topDown: .pi / 2
        }
    }

    /// The dollhouse looks at a corner. The plan is squared up, long side upright,
    /// which suits a phone.
    var baseYaw: Double {
        switch self {
        case .dollhouse: .pi / 4
        case .topDown: .pi / 2
        }
    }
}

/// Owns the 3D apartment: the scene, the camera, the pill bottle, and every animation.
///
/// Nothing here uses SceneKit's own animations for movement. Each frame, a handful
/// of springs are stepped and the camera, rooms, bottle and published `camera` are
/// updated together, so anything SwiftUI draws on top never drifts from the model.
@MainActor
@Observable
final class SpaceSceneController {
    let space: SpaceModel

    /// Where the camera is right now. SwiftUI reads this to place labels.
    private(set) var camera: OrthoCamera
    private(set) var focusedRoomID: String?
    private(set) var viewAngle = ViewAngle.dollhouse
    /// Quarter turns from the starting view. Any integer; it doesn't wrap.
    private(set) var quarterTurns = 0

    @ObservationIgnored let scene = SCNScene()
    @ObservationIgnored let cameraNode = SCNNode()

    /// Reduce Motion: the camera cuts to its new framing, and the bottle moves
    /// without its rise, lean, hover bob or landing bounce.
    @ObservationIgnored var reduceMotion = false

    // MARK: Tuning

    /// How tall a room is treated as when framing it.
    @ObservationIgnored private let framingHeight = 1.0
    @ObservationIgnored private let dimmedOpacity = 0.15
    @ObservationIgnored private let flatWalls = 0.04
    @ObservationIgnored private let liftScale = 1.02
    /// A drag this wide turns the model a full quarter turn.
    @ObservationIgnored private let dragWidthPerQuarterTurn = 0.72

    // MARK: Camera springs

    @ObservationIgnored private var yaw = Spring(Double.pi / 4, response: 0.45, damping: 0.8)
    @ObservationIgnored private var pitch = Spring(OrthoCamera.defaultPitch, response: 0.5, damping: 0.86)
    @ObservationIgnored private var focusX = Spring(0, response: 0.5, damping: 0.84)
    @ObservationIgnored private var focusY = Spring(0, response: 0.5, damping: 0.84)
    @ObservationIgnored private var focusZ = Spring(0, response: 0.5, damping: 0.84)
    @ObservationIgnored private var anchorX = Spring(0, response: 0.5, damping: 0.84)
    @ObservationIgnored private var anchorY = Spring(0, response: 0.5, damping: 0.84)
    @ObservationIgnored private var zoom = Spring(30, response: 0.5, damping: 0.84)

    private struct RoomState {
        var visual: RoomVisual
        var lift = Spring(1, response: 0.25, damping: 0.7)
        var opacity = Spring(1, response: 0.35, damping: 1)
        var walls = Spring(1, response: 0.4, damping: 0.8)
        var rise = Spring(1, response: 0.55, damping: 0.68)
    }

    @ObservationIgnored private var rooms: [RoomState] = []
    @ObservationIgnored private var materials: [EdgedMaterial] = []

    // MARK: Bottle

    @ObservationIgnored private let bottle = BottleRig()
    /// The point on the surface under the bottle, in metres.
    @ObservationIgnored private var bottleX = Spring(0, response: 0.22, damping: 0.8)
    @ObservationIgnored private var bottleY = Spring(0, response: 0.22, damping: 0.8)
    @ObservationIgnored private var bottleZ = Spring(0, response: 0.22, damping: 0.8)
    /// Height above that surface, in bottle heights.
    @ObservationIgnored private var bottleHover = Spring(0, response: 0.26, damping: 0.78)
    /// The landing bounce.
    @ObservationIgnored private var bottleSettle = Spring(1, response: 0.3, damping: 0.45)
    /// The lean into the direction of travel, smoothed.
    @ObservationIgnored private var bottleLean = SIMD2<Double>(0, 0)
    /// The surface the bottle rests on when nobody is holding it. Observed, so
    /// labels can step out of its way.
    private(set) var bottleObjectID: String?
    @ObservationIgnored private var isBottleInHand = false
    /// The bottle is off every surface, waiting in its tray at the bottom of the screen.
    @ObservationIgnored private var isBottleInTray = false
    /// Where the tray is in the view. The bottle stands on the floor plane under
    /// this point, so it stays put on screen however the camera moves.
    @ObservationIgnored private var trayPoint: CGPoint?
    /// False while the bottle is still gliding back to the tray.
    @ObservationIgnored private var isTrayDocked = true

    // MARK: Targets

    /// Bottle-safe surfaces are lit up as places to drop.
    @ObservationIgnored private var showsTargets = false
    /// The target the carried bottle is snapped to.
    @ObservationIgnored private var snappedObjectID: String?
    /// A room the carried bottle is being held over, brought up out of the dimness.
    @ObservationIgnored private var hoverRoomID: String?
    /// When set, this is the only surface lit up: the recommended spot.
    @ObservationIgnored private var highlightedObjectID: String?
    /// Seconds since the targets appeared, for their slow "breathing".
    @ObservationIgnored private var breath = 0.0

    // MARK: Viewport

    @ObservationIgnored private var viewSize = CGSize(width: 390, height: 844)
    @ObservationIgnored private var overviewRect = CGRect(x: 20, y: 200, width: 350, height: 420)
    @ObservationIgnored private var focusRect = CGRect(x: 20, y: 120, width: 350, height: 420)
    @ObservationIgnored private var hasViewport = false
    @ObservationIgnored private var isDragging = false

    @ObservationIgnored private var displayLink: CADisplayLink?
    @ObservationIgnored private var lastTimestamp: CFTimeInterval?

    init(space: SpaceModel) {
        self.space = space
        camera = OrthoCamera(
            yaw: .pi / 4, pitch: OrthoCamera.defaultPitch, focus: .zero,
            anchor: CGPoint(x: 195, y: 422), pointsPerMetre: 30, viewSize: CGSize(width: 390, height: 844)
        )
        buildScene()
        retarget(animated: false)
        apply()
    }

    // MARK: Scene

    private func buildScene() {
        scene.background.contents = UIColor.white

        var builder = SpaceSceneBuilder()
        for room in space.rooms {
            let visual = builder.makeRoom(room, in: space)
            scene.rootNode.addChildNode(visual.node)
            rooms.append(RoomState(visual: visual))
        }
        materials = builder.materials

        bottle.node.isHidden = true
        scene.rootNode.addChildNode(bottle.node)

        let lens = SCNCamera()
        lens.usesOrthographicProjection = true
        lens.zNear = 1
        lens.zFar = 120
        // No screen-space ambient occlusion: it put a speckled halo around the
        // bottle. Depth comes from the soft shading and the outlines.
        cameraNode.camera = lens
        scene.rootNode.addChildNode(cameraNode)

        // Soft, even light with no cast shadows. The key light rides with the
        // camera, so the shading looks the same from every side.
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor.white
        ambient.light?.intensity = 760
        scene.rootNode.addChildNode(ambient)

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.color = UIColor.white
        key.light?.intensity = 330
        key.light?.castsShadow = false
        key.eulerAngles = SCNVector3(-0.5, -0.55, 0)
        cameraNode.addChildNode(key)
    }

    func setDisplayScale(_ scale: CGFloat) {
        for material in materials {
            material.setDisplayScale(scale)
        }
    }

    // MARK: Viewport and framing

    /// Tells the controller how big the view is and where the model should sit:
    /// `overview` for the whole apartment, `focus` for a single room.
    func setViewport(size: CGSize, overview: CGRect, focus: CGRect) {
        guard size.width > 0, size.height > 0 else { return }
        guard size != viewSize || overview != overviewRect || focus != focusRect || !hasViewport else { return }
        viewSize = size
        overviewRect = overview
        focusRect = focus
        // A layout change is a correction, not something the person did, so the
        // camera jumps to the new framing unless it is already on the move.
        retarget(animated: hasViewport && !isSettled)
        hasViewport = true
        apply()
    }

    private var targetYaw: Double {
        viewAngle.baseYaw + Double(quarterTurns) * .pi / 2
    }

    private func framingPoints(for room: Room) -> [SIMD3<Double>] {
        room.floor.flatMap { corner in
            [SIMD3(corner.x, 0, corner.z), SIMD3(corner.x, framingHeight, corner.z)]
        }
    }

    private func targetCamera() -> OrthoCamera {
        if let id = focusedRoomID, let room = space.room(id) {
            return .fitting(
                framingPoints(for: room), yaw: targetYaw, pitch: viewAngle.pitch, in: focusRect, viewSize: viewSize
            )
        }
        return .fitting(
            space.rooms.flatMap(framingPoints), yaw: targetYaw, pitch: viewAngle.pitch, in: overviewRect, viewSize: viewSize
        )
    }

    private func retarget(animated: Bool) {
        let animated = animated && !reduceMotion
        let target = targetCamera()
        func move(_ spring: inout Spring, to goal: Double) {
            if animated {
                spring.target = goal
            } else {
                spring.snap(to: goal)
            }
        }
        move(&yaw, to: target.yaw)
        move(&pitch, to: target.pitch)
        move(&focusX, to: target.focus.x)
        move(&focusY, to: target.focus.y)
        move(&focusZ, to: target.focus.z)
        move(&anchorX, to: target.anchor.x)
        move(&anchorY, to: target.anchor.y)
        move(&zoom, to: target.pointsPerMetre)
        wake()
    }

    // MARK: Perspective and rotation

    /// Swings the camera between the dollhouse and the top-down plan.
    func setViewAngle(_ angle: ViewAngle) {
        guard angle != viewAngle else { return }
        viewAngle = angle
        yaw.response = 0.5
        retarget(animated: true)
    }

    /// Turns the model a quarter turn at a time. Positive steps move the content left.
    func rotate(by steps: Int) {
        guard steps != 0 else { return }
        quarterTurns += steps
        yaw.response = 0.45
        retarget(animated: true)
    }

    /// Follows a horizontal drag: the model turns with the finger.
    func dragRotation(translation: CGFloat) {
        isDragging = true
        let quarter = Double.pi / 2
        let offset = -Double(translation) / (Double(viewSize.width) * dragWidthPerQuarterTurn) * quarter
        let goal = targetYaw + min(max(offset, -quarter), quarter)
        if reduceMotion {
            // The model still follows the finger, but directly, with no spring.
            yaw.snap(to: goal)
        } else {
            yaw.response = 0.14
            yaw.target = goal
        }
        wake()
    }

    /// Ends a drag. Returns the quarter turns it committed to: zero means it snapped back.
    @discardableResult
    func endRotation(translation: CGFloat, predicted: CGFloat) -> Int {
        isDragging = false
        var steps = 0
        if abs(translation) > 56 || abs(predicted) > 170 {
            steps = (abs(translation) > 56 ? translation : predicted) > 0 ? -1 : 1
        }
        quarterTurns += steps
        yaw.response = 0.45
        retarget(animated: true)
        return steps
    }

    // MARK: Rooms

    /// Frames one room and quietens the others, or `nil` for the whole apartment.
    func setFocus(roomID: String?, animated: Bool = true) {
        let animated = animated && !reduceMotion
        focusedRoomID = roomID
        hoverRoomID = nil
        for index in rooms.indices {
            let isQuiet = roomID != nil && rooms[index].visual.room.id != roomID
            let opacity = isQuiet ? dimmedOpacity : 1
            let walls = isQuiet ? flatWalls : 1
            if animated {
                rooms[index].opacity.target = opacity
                rooms[index].walls.target = walls
            } else {
                rooms[index].opacity.snap(to: opacity)
                rooms[index].walls.snap(to: walls)
            }
        }
        retarget(animated: animated)
        if showsTargets {
            restyleObjects(duration: 0.18)
        }
        if !animated { apply() }
    }

    /// While the bottle is carried over a neighbouring room, that room comes
    /// forward, to show the view is about to move there.
    func setHoverRoom(_ roomID: String?) {
        guard roomID != hoverRoomID, focusedRoomID != nil else { return }
        hoverRoomID = roomID
        for index in rooms.indices where rooms[index].visual.room.id != focusedRoomID {
            let opacity = rooms[index].visual.room.id == roomID ? 0.6 : dimmedOpacity
            if reduceMotion {
                rooms[index].opacity.snap(to: opacity)
            } else {
                rooms[index].opacity.target = opacity
            }
        }
        wake()
    }

    /// The room under a finger lifts slightly.
    func setPressedRoom(_ roomID: String?) {
        for index in rooms.indices {
            let lift = rooms[index].visual.room.id == roomID ? liftScale : 1
            if reduceMotion {
                rooms[index].lift.snap(to: lift)
            } else {
                rooms[index].lift.target = lift
            }
        }
        wake()
    }

    /// Flattens the apartment, or just one room, then lets it rise back into place.
    /// One room is how a rescan shows that it did something.
    func playRise(roomID: String? = nil, delay: Double = 0.15) {
        guard !reduceMotion else { return }
        var order = 0
        for index in rooms.indices where roomID == nil || rooms[index].visual.room.id == roomID {
            rooms[index].rise.snap(to: 0)
            rooms[index].rise.target = 1
            rooms[index].rise.delay = delay + Double(order) * 0.09
            order += 1
        }
        apply()
        wake()
    }

    // MARK: The bottle

    /// How tall the bottle is drawn, in points. It stays readable when zoomed out
    /// and doesn't balloon when zoomed in.
    private func bottlePoints(at pointsPerMetre: Double) -> Double {
        min(max(pointsPerMetre * 0.62, 30), 46)
    }

    /// Stands the bottle on a surface. Animated, it glides there and lands with a bounce.
    func restBottle(on objectID: String, animated: Bool) {
        guard let object = space.object(objectID) else { return }
        bottleObjectID = objectID
        isBottleInHand = false
        isBottleInTray = false
        bottle.node.isHidden = false
        let top = object.topCentre
        if animated && !reduceMotion {
            setBottleResponse(0.36)
            bottleX.target = top.x
            bottleY.target = top.y
            bottleZ.target = top.z
            bottleHover.target = 0
            // Squash a little, then spring back: the landing.
            bottleSettle.value = 0.9
            bottleSettle.target = 1
        } else {
            bottleX.snap(to: top.x)
            bottleY.snap(to: top.y)
            bottleZ.snap(to: top.z)
            bottleHover.snap(to: 0)
            bottleSettle.snap(to: 1)
            apply()
        }
        wake()
    }

    /// Takes the bottle off every surface and stands it in its tray. Animated, it
    /// glides back there: the way a drop that missed is returned.
    func restBottleInTray(animated: Bool) {
        bottleObjectID = nil
        isBottleInHand = false
        isBottleInTray = true
        bottle.node.isHidden = trayPoint == nil
        if animated && !reduceMotion {
            isTrayDocked = false
            setBottleResponse(0.36)
            bottleHover.target = 0
            bottleSettle.value = 0.9
            bottleSettle.target = 1
        } else {
            isTrayDocked = true
            bottleHover.snap(to: 0)
            bottleSettle.snap(to: 1)
        }
        apply()
        wake()
    }

    /// Where the tray is drawn, in the view's coordinates.
    func setTrayPoint(_ point: CGPoint?) {
        guard point != trayPoint else { return }
        trayPoint = point
        guard isBottleInTray else { return }
        bottle.node.isHidden = point == nil
        apply()
        wake()
    }

    /// Keeps a bottle that is in the tray under the tray's point on screen.
    private func followTray(_ camera: OrthoCamera) {
        guard isBottleInTray, let trayPoint, let ground = camera.unproject(trayPoint, toHeight: 0) else { return }
        if isTrayDocked {
            bottleX.snap(to: ground.x)
            bottleY.snap(to: 0)
            bottleZ.snap(to: ground.z)
        } else {
            bottleX.target = ground.x
            bottleY.target = 0
            bottleZ.target = ground.z
            let away = hypot(bottleX.value - ground.x, bottleZ.value - ground.z)
            if away < 0.03, abs(bottleY.value) < 0.03 {
                isTrayDocked = true
            }
        }
    }

    /// Carries the bottle in the air above a point on a surface or the floor.
    func carryBottle(above ground: SIMD3<Double>) {
        isBottleInHand = true
        isBottleInTray = false
        moveBottle(to: ground, hover: BottleRig.carryHover, response: 0.22)
    }

    /// Still in the hand, but pulled onto a surface it has snapped to.
    func holdBottle(over objectID: String) {
        guard let object = space.object(objectID) else { return }
        isBottleInHand = true
        isBottleInTray = false
        moveBottle(to: object.topCentre, hover: BottleRig.heldHover, response: 0.15)
    }

    private func moveBottle(to point: SIMD3<Double>, hover: Double, response: Double) {
        if reduceMotion {
            // Straight to where the finger is, already at its carrying height.
            bottleX.snap(to: point.x)
            bottleY.snap(to: point.y)
            bottleZ.snap(to: point.z)
            bottleHover.snap(to: hover)
            bottleSettle.snap(to: 1)
        } else {
            setBottleResponse(response)
            bottleX.target = point.x
            bottleY.target = point.y
            bottleZ.target = point.z
            bottleHover.target = hover
        }
        wake()
    }

    private func setBottleResponse(_ response: Double) {
        bottleX.response = response
        bottleY.response = response
        bottleZ.response = response
    }

    /// Whether a touch lands on the bottle, with a generous margin.
    func isOnBottle(_ point: CGPoint) -> Bool {
        guard !bottle.node.isHidden else { return false }
        let size = bottlePoints(at: camera.pointsPerMetre)
        let metres = size / camera.pointsPerMetre
        let middle = SIMD3(bottleX.value, bottleY.value + (bottleHover.value + 0.5) * metres, bottleZ.value)
        let centre = camera.project(middle)
        return hypot(point.x - centre.x, point.y - centre.y) < max(size * 0.8, 34)
    }

    /// Where the bottle's spot on the surface appears in the view.
    var bottleGroundPoint: CGPoint {
        camera.project(SIMD3(bottleX.value, bottleY.value, bottleZ.value))
    }

    /// The point on top of whatever is under a place in the view: furniture, or the floor.
    func surface(under point: CGPoint) -> SIMD3<Double> {
        let origin = camera.rayOrigin(through: point)
        if let surface = space.surface(from: origin, direction: -camera.back) {
            return surface.point
        }
        return camera.unproject(point, toHeight: 0) ?? SIMD3(bottleX.value, 0, bottleZ.value)
    }

    // MARK: Targets

    /// Lights up the bottle-safe surfaces as places to drop, and dims the rest.
    /// Inside a room, only that room's surfaces count.
    func setTargetsVisible(_ isVisible: Bool) {
        guard isVisible != showsTargets else { return }
        showsTargets = isVisible
        breath = 0
        restyleObjects(duration: 0.18)
        wake()
    }

    /// The surface under the carried bottle fills black.
    func setSnappedObject(_ objectID: String?) {
        guard objectID != snappedObjectID else { return }
        snappedObjectID = objectID
        restyleObjects(duration: 0.08)
        wake()
    }

    /// The surfaces a bottle can go on right now.
    var targetObjects: [SpaceObject] {
        space.objects.filter { $0.isBottleSafe && isInScope($0.roomId) }
    }

    /// A still picture of one spot: its room framed, the surface lit up, and the
    /// bottle standing on it. For the recommendation and the final instruction.
    func showSpot(_ objectID: String) {
        guard let object = space.object(objectID) else { return }
        highlightedObjectID = objectID
        setFocus(roomID: object.roomId, animated: false)
        restBottle(on: objectID, animated: false)
        showsTargets = true
        restyleObjects(duration: 0)
        wake()
    }

    private func isInScope(_ roomID: String) -> Bool {
        focusedRoomID == nil || focusedRoomID == roomID
    }

    private func isTarget(_ object: SpaceObject) -> Bool {
        if let highlightedObjectID {
            return showsTargets && object.id == highlightedObjectID
        }
        return showsTargets && object.isBottleSafe && isInScope(object.roomId)
    }

    private func restyleObjects(duration: Double) {
        // Fades only: nothing here moves, so anything drawn on top stays in step.
        SCNTransaction.begin()
        SCNTransaction.animationDuration = duration
        for room in rooms {
            let dims = showsTargets && isInScope(room.visual.room.id)
            room.visual.walls.opacity = dims ? 0.4 : 1
            for visual in room.visual.objects {
                let lit = isTarget(visual.object)
                let isSnapped = lit && visual.object.id == snappedObjectID
                // Everything that isn't a target dims to 30%.
                visual.node.opacity = dims && !lit ? 0.3 : 1
                // Targets: solid white with a 2pt black outline.
                visual.body.setEdgePoints(lit ? 0.6 : nil)
                visual.top.setEdgePoints(lit ? 0.6 : nil)
                visual.body.setFlat(lit)
                visual.top.setFlat(lit)
                visual.top.setDashed(lit && !isSnapped)
                visual.top.setFill(isSnapped ? .black : SpaceColours.furniture)
                if !lit {
                    visual.node.scale = SCNVector3(1, 1, 1)
                }
            }
        }
        SCNTransaction.commit()
    }

    /// What is under a point in the view.
    func hit(at point: CGPoint) -> SpaceHit? {
        space.hit(from: camera.rayOrigin(through: point), direction: -camera.back)
    }

    // MARK: Frame loop

    /// Starts the frame loop if anything has somewhere to go.
    private func wake() {
        if displayLink == nil {
            let link = CADisplayLink(target: DisplayLinkTarget(self), selector: #selector(DisplayLinkTarget.tick(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
        displayLink?.isPaused = false
    }

    /// Picks the frame loop back up when the view returns.
    func resume() {
        wake()
    }

    /// Stops the frame loop for good, when the view goes away.
    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        lastTimestamp = nil
    }

    fileprivate func tick(_ link: CADisplayLink) {
        let dt = min(max(link.targetTimestamp - (lastTimestamp ?? link.timestamp), 1.0 / 240), 1.0 / 20)
        lastTimestamp = link.targetTimestamp

        yaw.step(dt)
        pitch.step(dt)
        focusX.step(dt)
        focusY.step(dt)
        focusZ.step(dt)
        anchorX.step(dt)
        anchorY.step(dt)
        zoom.step(dt)
        for index in rooms.indices {
            rooms[index].lift.step(dt)
            rooms[index].opacity.step(dt)
            rooms[index].walls.step(dt)
            rooms[index].rise.step(dt)
        }

        bottleX.step(dt)
        bottleY.step(dt)
        bottleZ.step(dt)
        bottleHover.step(dt)
        bottleSettle.step(dt)
        // Lean into the direction of travel, up to 8°, easing in and out.
        if reduceMotion {
            bottleLean = .zero
        } else {
            let wanted = SIMD2(bottleX.velocity, bottleZ.velocity) * 0.07
            bottleLean += (wanted - bottleLean) * min(dt * 10, 1)
        }

        if showsTargets {
            breath += dt
        }

        apply()

        if isSettled {
            link.isPaused = true
            lastTimestamp = nil
        }
    }

    private var isSettled: Bool {
        // Targets keep breathing, so the loop keeps running while they show.
        guard !isDragging, !showsTargets else { return false }
        let springs = [
            yaw, pitch, focusX, focusY, focusZ, anchorX, anchorY, zoom,
            bottleX, bottleY, bottleZ, bottleHover, bottleSettle,
        ]
        return springs.allSatisfy(\.isSettled)
            && simd_length(bottleLean) < 0.001
            && rooms.allSatisfy { room in
                room.lift.isSettled && room.opacity.isSettled && room.walls.isSettled && room.rise.isSettled
            }
    }

    /// Pushes the springs' current values into the scene and publishes the camera.
    private func apply() {
        let current = OrthoCamera(
            yaw: yaw.value,
            pitch: pitch.value,
            focus: SIMD3(focusX.value, focusY.value, focusZ.value),
            anchor: CGPoint(x: anchorX.value, y: anchorY.value),
            pointsPerMetre: max(zoom.value, 1),
            viewSize: viewSize
        )
        cameraNode.simdTransform = current.transform
        cameraNode.camera?.orthographicScale = current.orthographicScale
        followTray(current)

        for room in rooms {
            let lift = Float(room.lift.value)
            room.visual.node.scale = SCNVector3(lift, lift, lift)
            room.visual.node.opacity = CGFloat(min(max(room.opacity.value, 0), 1))
            room.visual.walls.scale = SCNVector3(1, Float(max(room.walls.value, 0.01)), 1)
            room.visual.raised.scale = SCNVector3(1, Float(max(room.rise.value, 0.005)), 1)
        }

        if showsTargets {
            // A gentle 1.0 to 1.02 swell, so the targets read as places to drop.
            // Reduce Motion holds them still.
            let swell = reduceMotion ? Float(1) : Float(1 + 0.01 * (1 - cos(2 * .pi * breath / 1.8)))
            for room in rooms {
                for visual in room.visual.objects where isTarget(visual.object) {
                    let scale = visual.object.id == snappedObjectID && !reduceMotion ? 1.02 : swell
                    visual.node.scale = SCNVector3(scale, scale, scale)
                }
            }
        }

        applyBottle(pointsPerMetre: current.pointsPerMetre)

        if current != camera {
            camera = current
        }
    }

    private func applyBottle(pointsPerMetre: Double) {
        guard !bottle.node.isHidden else { return }
        let metres = Float(bottlePoints(at: pointsPerMetre) / pointsPerMetre)
        bottle.node.simdPosition = SIMD3(Float(bottleX.value), Float(bottleY.value), Float(bottleZ.value))
        bottle.node.simdScale = SIMD3(metres, metres, metres)

        // Lean the top of the bottle towards where it is going.
        var tilt = simd_quatf(angle: 0, axis: SIMD3(0, 1, 0))
        let amount = min(simd_length(bottleLean), 8 * .pi / 180)
        if amount > 0.0005 {
            let direction = simd_normalize(bottleLean)
            tilt = simd_quatf(angle: Float(amount), axis: SIMD3(Float(direction.y), 0, Float(-direction.x)))
        }
        bottle.update(hover: bottleHover.value, tilt: tilt, settle: bottleSettle.value)

        // At rest in a room that has faded back, the bottle fades with it.
        var opacity = 1.0
        if !isBottleInHand, let objectID = bottleObjectID, let object = space.object(objectID),
           let room = rooms.first(where: { $0.visual.room.id == object.roomId }) {
            opacity = max(room.opacity.value, 0.28)
        }
        bottle.node.opacity = CGFloat(opacity)
    }
}

/// Keeps the display link from holding the controller alive. When the controller
/// goes away, the link stops itself.
@MainActor
private final class DisplayLinkTarget: NSObject {
    private weak var controller: SpaceSceneController?

    init(_ controller: SpaceSceneController) {
        self.controller = controller
    }

    @objc func tick(_ link: CADisplayLink) {
        guard let controller else {
            link.invalidate()
            return
        }
        controller.tick(link)
    }
}
