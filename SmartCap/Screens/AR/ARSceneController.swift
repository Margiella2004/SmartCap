import ARKit
import RealityKit
import SwiftUI
import UIKit

enum ARSupport {
    /// False in the Simulator and on devices without world tracking.
    static var isAvailable: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        ARWorldTrackingConfiguration.isSupported
        #endif
    }
}

/// The real ARKit scene behind "Place your routine" and "Your dose in AR":
/// horizontal planes, a raycast from the screen centre, pins and the bottle.
/// The rules about what gets placed live on `OnboardingModel`.
@MainActor
final class ARSceneController {
    let view: ARView

    /// Where the screen centre's ray meets a horizontal surface, if it does.
    private(set) var hit: simd_float4x4?
    private(set) var isTableHeight = true
    private var lastPin: simd_float4x4?
    private var pinEntities: [AnchorEntity] = []
    private var bottle: AnchorEntity?
    private var bottleBody: ModelEntity?
    private var bottleCap: ModelEntity?
    private var ring: ModelEntity?
    private var isMoving = false
    private var isRunning = false
    private var breath: Float = 0

    init() {
        view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.renderOptions.insert(.disableMotionBlur)
    }

    func start() {
        guard !isRunning, ARSupport.isAvailable else { return }
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal]
        view.session.run(configuration, options: [])
        isRunning = true
    }

    func stop() {
        guard isRunning else { return }
        view.session.pause()
        isRunning = false
    }

    /// Call about 20 times a second: follows the surface under the screen
    /// centre, and carries the bottle while it is being moved.
    func tick(dt: Float) {
        guard isRunning else { return }
        let centre = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        hit = view.raycast(from: centre, allowing: .estimatedPlane, alignment: .horizontal).first?.worldTransform

        // Table or counter height: 0.4 to 1.3 m above the lowest plane seen.
        if let hit, let frame = view.session.currentFrame {
            let planes = frame.anchors.compactMap { $0 as? ARPlaneAnchor }
            let floor = planes.map { $0.transform.columns.3.y }.min()
            if let floor, planes.count > 1 {
                let height = hit.columns.3.y - floor
                isTableHeight = height > 0.4 && height < 1.3
            } else {
                isTableHeight = true
            }
        }

        if isMoving, let hit, let bottle {
            var target = SIMD3<Float>(hit.columns.3.x, hit.columns.3.y + 0.06, hit.columns.3.z)
            let current = bottle.position(relativeTo: nil)
            target = current + (target - current) * min(dt / 0.25, 1)
            bottle.setPosition(target, relativeTo: nil)
            setBottleOpacity(isTableHeight ? 0.7 : 0.4)
        } else if bottleBody != nil, !isSolid {
            // Breathing while it waits: 15% to 30% over two seconds.
            breath += dt
            let phase = (sin(breath * .pi) + 1) / 2
            setBottleOpacity(0.35 + 0.2 * phase)
            ring?.scale = SIMD3(repeating: 1 + 0.5 * (breath.truncatingRemainder(dividingBy: 2) / 2))
        }
    }

    private var isSolid = false

    // MARK: Pins

    /// Drops a small white marker with the activity's name at the reticle.
    @discardableResult
    func dropPin(named name: String) -> Bool {
        guard let hit else { return false }
        lastPin = hit
        let anchor = AnchorEntity(world: hit)
        let white = SimpleMaterial(color: .white, isMetallic: false)
        let post = ModelEntity(mesh: .generateCylinder(height: 0.05, radius: 0.012), materials: [white])
        post.position.y = 0.025
        anchor.addChild(post)

        let text = ModelEntity(
            mesh: .generateText(
                name, extrusionDepth: 0.001, font: .systemFont(ofSize: 0.03, weight: .medium),
                containerFrame: .zero, alignment: .center, lineBreakMode: .byTruncatingTail
            ),
            materials: [UnlitMaterial(color: .white)]
        )
        let width = text.visualBounds(relativeTo: nil).extents.x
        text.position = SIMD3(-width / 2, 0.07, 0)
        let label = Entity()
        label.addChild(text)
        label.orientation = facingCamera(from: hit)
        anchor.addChild(label)

        // A short settle bounce.
        anchor.scale = SIMD3(repeating: 0.8)
        view.scene.addAnchor(anchor)
        var settled = anchor.transform
        settled.scale = SIMD3(repeating: 1)
        anchor.move(to: settled, relativeTo: anchor.parent, duration: 0.3, timingFunction: .easeOut)
        pinEntities.append(anchor)
        return true
    }

    /// Turns to face the camera, staying upright.
    private func facingCamera(from transform: simd_float4x4) -> simd_quatf {
        let camera = view.cameraTransform.translation
        let position = SIMD3<Float>(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
        let direction = camera - position
        let yaw = atan2(direction.x, direction.z)
        let world = simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0))
        // The anchor already carries the plane's rotation: undo it.
        return simd_quatf(transform).inverse * world
    }

    // MARK: The bottle

    /// The hollow ghost, 18 cm to the camera's right of the last pin, or at
    /// the reticle when nothing was pinned.
    func showGhost() {
        removeBottle()
        guard var transform = lastPin ?? hit else { return }
        if lastPin != nil {
            var right = view.cameraTransform.matrix.columns.0
            right.y = 0
            let length = simd_length(SIMD3(right.x, right.y, right.z))
            if length > 0.001 {
                transform.columns.3.x += right.x / length * 0.18
                transform.columns.3.z += right.z / length * 0.18
            }
        }
        var flat = matrix_identity_float4x4
        flat.columns.3 = transform.columns.3

        let anchor = AnchorEntity(world: flat)
        let body = ModelEntity(mesh: .generateCylinder(height: 0.065, radius: 0.02), materials: [ghostMaterial(0.35)])
        body.position.y = 0.0325
        let cap = ModelEntity(mesh: .generateCylinder(height: 0.015, radius: 0.021), materials: [ghostMaterial(0.5)])
        cap.position.y = 0.0725
        let ring = ModelEntity(mesh: .generateCylinder(height: 0.001, radius: 0.035), materials: [ghostMaterial(0.25)])
        ring.position.y = 0.0005
        anchor.addChild(body)
        anchor.addChild(cap)
        anchor.addChild(ring)

        // Falls 15 cm into place.
        anchor.position.y += 0.15
        view.scene.addAnchor(anchor)
        var landed = anchor.transform
        landed.translation.y -= 0.15
        anchor.move(to: landed, relativeTo: nil, duration: 0.45, timingFunction: .easeOut)

        bottle = anchor
        bottleBody = body
        bottleCap = cap
        self.ring = ring
        isSolid = false
        isMoving = false
        breath = 0
    }

    func liftGhost() {
        guard bottle != nil else {
            showGhost()
            isMoving = true
            return
        }
        isMoving = true
        ring?.isEnabled = false
    }

    /// Sets the bottle down where the reticle is.
    func dropGhost() {
        isMoving = false
        guard let bottle, let hit else { return }
        bottle.move(
            to: Transform(translation: SIMD3(hit.columns.3.x, hit.columns.3.y, hit.columns.3.z)),
            relativeTo: nil, duration: 0.25, timingFunction: .easeOut
        )
        ring?.isEnabled = true
    }

    /// "Keep it here": the ghost becomes the real white body and dark cap.
    func fillGhost() {
        isSolid = true
        isMoving = false
        bottleBody?.model?.materials = [SimpleMaterial(color: .white, isMetallic: false)]
        bottleCap?.model?.materials = [SimpleMaterial(color: UIColor(white: 0.1, alpha: 1), isMetallic: false)]
        ring?.isEnabled = false
    }

    func removeBottle() {
        if let bottle { view.scene.removeAnchor(bottle) }
        bottle = nil
        bottleBody = nil
        bottleCap = nil
        ring = nil
        isMoving = false
    }

    func removePins() {
        pinEntities.forEach { view.scene.removeAnchor($0) }
        pinEntities = []
        lastPin = nil
    }

    private func setBottleOpacity(_ value: Float) {
        guard !isSolid else { return }
        bottleBody?.model?.materials = [ghostMaterial(value)]
    }

    private func ghostMaterial(_ opacity: Float) -> UnlitMaterial {
        var material = UnlitMaterial(color: .white)
        material.blending = .transparent(opacity: .init(floatLiteral: opacity))
        return material
    }
}

/// Hosts the controller's `ARView`.
struct ARSceneView: UIViewRepresentable {
    let controller: ARSceneController

    func makeUIView(context: Context) -> ARView { controller.view }
    func updateUIView(_ view: ARView, context: Context) {}
}
