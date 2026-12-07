import SceneKit
import SwiftUI

/// The miniature 3D model of the home. On the scan screen it builds each room as
/// it is scanned; on the completion screen it shows the finished home.
///
/// A room is drawn one of three ways:
/// - pending: a faint, flat blueprint;
/// - being built: an outline only, growing with the scan;
/// - built: solid. The moment it completes it turns blue for about half a second,
///   then fades back to its normal materials. Reduce Motion skips the blue.
struct ScanMiniSpaceView: View {
    let space: SpaceModel
    /// Rooms drawn solid.
    let built: [RoomKind]
    /// The room being built right now, if any.
    let currentRoom: RoomKind?
    /// How far through that room the scan is (0...1).
    let progress: Double
    /// Whether the model turns slowly on the spot.
    let isTurning: Bool
    /// What VoiceOver says the model is showing.
    let summary: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @State private var model: MiniSceneModel?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let model {
                    MiniSCNView(model: model, displayScale: displayScale)
                        .allowsHitTesting(false)
                } else {
                    Color.clear
                }
            }
            .onChange(of: proxy.size, initial: true) { _, size in
                model?.setSize(size)
            }
            .onChange(of: model == nil) {
                model?.setSize(proxy.size)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("3D model of your home")
        .accessibilityValue(summary)
        .onAppear {
            if model == nil {
                model = MiniSceneModel(space: space)
            }
            sync()
        }
        .onDisappear {
            model?.stop()
        }
        .onChange(of: built) { _, _ in sync() }
        .onChange(of: currentRoom) { _, _ in sync() }
        .onChange(of: progress) { _, _ in sync() }
        .onChange(of: isTurning) { _, _ in sync() }
        .onChange(of: reduceMotion) { _, _ in sync() }
    }

    private func sync() {
        model?.update(
            built: built,
            currentRoom: currentRoom,
            progress: progress,
            isTurning: isTurning,
            reduceMotion: reduceMotion
        )
    }
}

private struct MiniSCNView: UIViewRepresentable {
    let model: MiniSceneModel
    let displayScale: CGFloat

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = model.scene
        view.pointOfView = model.cameraNode
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.isUserInteractionEnabled = false
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false
        model.setDisplayScale(displayScale)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        model.setDisplayScale(displayScale)
    }

    static func dismantleUIView(_ view: SCNView, coordinator: ()) {
        view.scene = nil
    }
}

@MainActor
private final class MiniSceneModel {
    let scene = SCNScene()
    let cameraNode = SCNNode()

    private enum Phase {
        case blueprint, building, built
    }

    /// How long a finished room stays blue, and how long it takes to fade back.
    private static let pulseHold = 0.5
    private static let pulseFade = 0.45
    private static let pulseColour = UIColor(red: 0.22, green: 0.5, blue: 0.98, alpha: 1)

    private let space: SpaceModel
    private var visuals: [RoomVisual] = []
    private var materials: [EdgedMaterial] = []
    private var phases: [String: Phase] = [:]
    /// Seconds since each just-finished room turned blue.
    private var pulses: [String: Double] = [:]
    private var viewSize = CGSize(width: 152, height: 124)
    private var yaw: Double = .pi / 4
    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var isTurning = false

    init(space: SpaceModel) {
        self.space = space
        scene.background.contents = UIColor.clear

        // Small on screen, so its outlines are finer still.
        var builder = SpaceSceneBuilder(edgeScale: 0.5)
        for room in space.rooms {
            let visual = builder.makeRoom(room, in: space)
            scene.rootNode.addChildNode(visual.node)
            visuals.append(visual)
        }
        materials = builder.materials

        let lens = SCNCamera()
        lens.usesOrthographicProjection = true
        lens.zNear = 1
        lens.zFar = 120
        cameraNode.camera = lens
        scene.rootNode.addChildNode(cameraNode)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor.white
        ambient.light?.intensity = 780
        scene.rootNode.addChildNode(ambient)

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.color = UIColor.white
        key.light?.intensity = 320
        key.light?.castsShadow = false
        key.eulerAngles = SCNVector3(-0.5, -0.55, 0)
        cameraNode.addChildNode(key)

        applyCamera()
    }

    func setDisplayScale(_ scale: CGFloat) {
        for material in materials {
            material.setDisplayScale(scale)
        }
    }

    func setSize(_ size: CGSize) {
        guard size.width > 0, size.height > 0, size != viewSize else { return }
        viewSize = size
        applyCamera()
    }

    func update(
        built: [RoomKind],
        currentRoom: RoomKind?,
        progress: Double,
        isTurning: Bool,
        reduceMotion: Bool
    ) {
        self.isTurning = isTurning && !reduceMotion
        let builtRooms = Set(built)

        for visual in visuals {
            let id = visual.room.id
            let kind = visual.room.kind
            let phase: Phase = builtRooms.contains(kind) ? .built : (kind == currentRoom ? .building : .blueprint)
            let previous = phases[id]
            phases[id] = phase

            switch phase {
            case .blueprint:
                if previous != .blueprint {
                    setOutline(visual, false)
                    endPulse(visual)
                }
                setRoomBlueprint(visual)
            case .building:
                if previous != .building {
                    setOutline(visual, true)
                    endPulse(visual)
                }
                setRoomBuilding(visual, progress: progress)
            case .built:
                if previous != .built {
                    setOutline(visual, false)
                }
                setRoomBuilt(visual)
                // Completed while we watched: turn it blue for a moment.
                if previous == .building {
                    if reduceMotion {
                        endPulse(visual)
                    } else {
                        pulses[id] = 0
                        setTint(visual, 1)
                    }
                }
            }
        }

        if reduceMotion {
            for visual in visuals where pulses[visual.room.id] != nil {
                endPulse(visual)
            }
        }
        updateLoop()
    }

    private func setOutline(_ visual: RoomVisual, _ isOutline: Bool) {
        for material in visual.materials {
            material.setOutlineOnly(isOutline)
        }
    }

    private func setTint(_ visual: RoomVisual, _ amount: Double) {
        for material in visual.materials {
            material.setTint(Self.pulseColour, amount: amount)
        }
    }

    private func endPulse(_ visual: RoomVisual) {
        pulses[visual.room.id] = nil
        setTint(visual, 0)
    }

    private func setRoomBlueprint(_ visual: RoomVisual) {
        visual.node.opacity = 0.16
        visual.raised.scale = SCNVector3(1, 0.004, 1)
        visual.walls.scale = SCNVector3(1, 1, 1)
        for object in visual.objects {
            object.node.scale = SCNVector3(0.01, 0.01, 0.01)
            object.node.opacity = 0
        }
    }

    private func setRoomBuilt(_ visual: RoomVisual) {
        visual.node.opacity = 1
        visual.raised.scale = SCNVector3(1, 1, 1)
        visual.walls.scale = SCNVector3(1, 1, 1)
        for object in visual.objects {
            object.node.scale = SCNVector3(1, 1, 1)
            object.node.opacity = 1
        }
    }

    private func setRoomBuilding(_ visual: RoomVisual, progress: Double) {
        let p = min(max(progress, 0), 1)
        // 0.00...0.25: the floor's outline comes in.
        let floorT = min(max(p / 0.25, 0), 1)
        visual.node.opacity = CGFloat(0.3 + 0.7 * floorT)

        // 0.20...0.58: walls rise from flat to full height.
        let wallRaw = min(max((p - 0.20) / 0.38, 0), 1)
        let wallEase = 1 - pow(1 - wallRaw, 3)
        visual.raised.scale = SCNVector3(1, 1, 1)
        visual.walls.scale = SCNVector3(1, Float(max(wallEase, 0.01)), 1)

        // 0.55...0.95: furniture pops into place one piece at a time.
        let objects = visual.objects
        guard !objects.isEmpty else { return }
        let span = 0.40 / Double(objects.count)
        for (index, object) in objects.enumerated() {
            let start = 0.55 + Double(index) * span
            let raw = min(max((p - start) / max(span, 0.01), 0), 1)
            let eased = 1 - pow(1 - raw, 3)
            let scale = Float(max(eased, 0.01))
            object.node.scale = SCNVector3(scale, scale, scale)
            object.node.opacity = CGFloat(eased)
        }
    }

    private func applyCamera() {
        let points = space.rooms.flatMap { room in
            room.floor.flatMap { [SIMD3($0.x, 0, $0.z), SIMD3($0.x, 1.0, $0.z)] }
        }
        let rect = CGRect(origin: .zero, size: viewSize).insetBy(dx: 10, dy: 12)
        let camera = OrthoCamera.fitting(
            points,
            yaw: yaw,
            pitch: OrthoCamera.defaultPitch,
            in: rect,
            viewSize: viewSize
        )
        cameraNode.simdTransform = camera.transform
        cameraNode.camera?.orthographicScale = camera.orthographicScale
    }

    // MARK: Frame loop

    /// The loop only runs while the model is turning or a room is still blue.
    private func updateLoop() {
        if isTurning || !pulses.isEmpty {
            if displayLink == nil {
                let link = CADisplayLink(target: MiniLinkTarget(self), selector: #selector(MiniLinkTarget.tick(_:)))
                link.add(to: .main, forMode: .common)
                displayLink = link
            }
        } else {
            stop()
        }
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        lastTimestamp = nil
    }

    fileprivate func tick(_ link: CADisplayLink) {
        let dt = min(max(link.targetTimestamp - (lastTimestamp ?? link.timestamp), 1.0 / 120), 1.0 / 20)
        lastTimestamp = link.targetTimestamp

        if isTurning {
            yaw += dt * 0.22
            applyCamera()
        }

        for visual in visuals {
            guard let elapsed = pulses[visual.room.id] else { continue }
            let now = elapsed + dt
            if now >= Self.pulseHold + Self.pulseFade {
                endPulse(visual)
            } else {
                pulses[visual.room.id] = now
                setTint(visual, now < Self.pulseHold ? 1 : 1 - (now - Self.pulseHold) / Self.pulseFade)
            }
        }

        if !isTurning, pulses.isEmpty {
            stop()
        }
    }
}

@MainActor
private final class MiniLinkTarget: NSObject {
    private weak var model: MiniSceneModel?

    init(_ model: MiniSceneModel) {
        self.model = model
    }

    @objc func tick(_ link: CADisplayLink) {
        guard let model else {
            link.invalidate()
            return
        }
        model.tick(link)
    }
}
