import SceneKit
import SwiftUI
import UIKit

/// The cap as a 3D object, built from code: a ridged body, a domed top with a
/// light ring, a speaker grille on one side and a sensor window at the base.
/// Settings turns it, flies the camera to its parts, and drives its light and
/// sound waves.
@MainActor
final class CapScene {
    enum View: String, CaseIterable {
        case defaultView, grilleView, ringView, baseView
    }

    let scene = SCNScene()
    /// What the view looks through. It moves between the four named cameras.
    let cameraNode = SCNNode()

    /// Scene units per metre: the cap is 6 units across.
    private static let scale: Float = 100
    private static let radius: Float = 0.03 * scale
    private static let height: Float = 0.025 * scale

    private let turnNode = SCNNode()
    private let swayNode = SCNNode()
    private let ringNode: SCNNode
    private let ringMaterial = SCNMaterial()
    private let wavesNode = SCNNode()
    private var waveNodes: [SCNNode] = []
    private var cameras: [View: SCNNode] = [:]

    private(set) var view: View = .defaultView
    private var brightness: Double = 0.65
    private var pattern: CapSettings.LightPattern = .pulse
    private var waveScale: Double = 1
    private var isWaving = false
    private var reduceMotion = false
    private var springBack: Task<Void, Never>?
    private var resumeWaves: Task<Void, Never>?

    init() {
        scene.background.contents = UIColor.clear

        let white = Self.matte(UIColor(white: 0.97, alpha: 1))
        let dark = Self.matte(UIColor(white: 0.16, alpha: 1))

        // Body, with 24 grip ridges around the side.
        let body = SCNCylinder(radius: CGFloat(Self.radius), height: CGFloat(Self.height))
        body.radialSegmentCount = 72
        body.materials = [white]
        swayNode.addChildNode(SCNNode(geometry: body))

        for index in 0..<24 {
            let angle = Float(index) / 24 * 2 * .pi
            // Leave the grille and the sensor window clear.
            let degrees = angle * 180 / .pi
            if degrees < 26 || degrees > 334 || (250...290).contains(degrees) { continue }
            let ridge = SCNBox(width: 0.26, height: CGFloat(Self.height * 0.8), length: 0.15 * 2, chamferRadius: 0.05)
            ridge.materials = [white]
            let node = SCNNode(geometry: ridge)
            node.position = SCNVector3(sin(angle) * Self.radius, 0, cos(angle) * Self.radius)
            node.eulerAngles.y = angle
            swayNode.addChildNode(node)
        }

        // Top: a slightly domed disc.
        let dome = SCNSphere(radius: CGFloat(Self.radius))
        dome.segmentCount = 72
        dome.materials = [white]
        let domeNode = SCNNode(geometry: dome)
        domeNode.scale = SCNVector3(1, 0.1, 1)
        domeNode.position.y = Self.height / 2
        swayNode.addChildNode(domeNode)

        // Light ring on the top surface.
        let ring = SCNTorus(ringRadius: CGFloat(0.022 * Self.scale), pipeRadius: CGFloat(0.0015 * Self.scale))
        ring.ringSegmentCount = 96
        ringMaterial.lightingModel = .physicallyBased
        ringMaterial.diffuse.contents = UIColor(white: 0.7, alpha: 1)
        ringMaterial.roughness.contents = 0.8
        ringMaterial.metalness.contents = 0
        ringMaterial.emission.contents = UIColor.white
        ringMaterial.emission.intensity = 0
        ring.materials = [ringMaterial]
        ringNode = SCNNode(geometry: ring)
        // A shallow groove under the ring, so it reads against the white top.
        let groove = SCNTorus(ringRadius: CGFloat(0.022 * Self.scale), pipeRadius: CGFloat(0.0026 * Self.scale))
        groove.ringSegmentCount = 96
        groove.materials = [Self.matte(UIColor(white: 0.62, alpha: 1))]
        let grooveNode = SCNNode(geometry: groove)
        grooveNode.position.y = Self.height / 2 + 0.13
        swayNode.addChildNode(grooveNode)
        ringNode.position.y = Self.height / 2 + 0.25
        swayNode.addChildNode(ringNode)

        // Speaker grille: 4 rows of 6 holes on the front.
        for row in 0..<4 {
            for column in 0..<6 {
                let hole = SCNCylinder(radius: 0.085, height: 0.16)
                hole.materials = [dark]
                let node = SCNNode(geometry: hole)
                let angle = (Float(column) - 2.5) * 0.115
                let y = (Float(row) - 1.5) * 0.36
                let reach = Self.radius - 0.0008 * Self.scale
                node.position = SCNVector3(sin(angle) * reach, y, cos(angle) * reach)
                node.eulerAngles = SCNVector3(Float.pi / 2, angle, 0)
                swayNode.addChildNode(node)
            }
        }

        // Sensor window at the base, on the cap's left side.
        let window = SCNBox(width: 1.0, height: 0.34, length: 0.12, chamferRadius: 0.06)
        window.materials = [dark]
        let windowNode = SCNNode(geometry: window)
        windowNode.position = SCNVector3(-Self.radius, -Self.height / 2 + 0.36, 0)
        windowNode.eulerAngles.y = -.pi / 2
        swayNode.addChildNode(windowNode)

        turnNode.addChildNode(swayNode)
        scene.rootNode.addChildNode(turnNode)

        // A faint shadow disc under the cap.
        let shadow = SCNPlane(width: CGFloat(Self.radius * 3.2), height: CGFloat(Self.radius * 3.2))
        let shadowMaterial = SCNMaterial()
        shadowMaterial.lightingModel = .constant
        shadowMaterial.diffuse.contents = Self.shadowImage()
        shadowMaterial.writesToDepthBuffer = false
        shadow.materials = [shadowMaterial]
        let shadowNode = SCNNode(geometry: shadow)
        shadowNode.eulerAngles.x = -.pi / 2
        shadowNode.position.y = -Self.height / 2 - 0.02
        scene.rootNode.addChildNode(shadowNode)

        // Sound waves: arcs either side of the grille, facing out of it.
        wavesNode.position = SCNVector3(0, 0, Self.radius + 0.25)
        wavesNode.isHidden = true
        swayNode.addChildNode(wavesNode)
        for index in 0..<3 {
            let wave = Self.waveNode(radius: 1.25 + CGFloat(index) * 0.42)
            wave.opacity = 0
            wavesNode.addChildNode(wave)
            waveNodes.append(wave)
        }

        // One soft key light from the upper left, plus ambient.
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 620
        key.light?.color = UIColor.white
        key.light?.castsShadow = true
        key.light?.shadowRadius = 10
        key.light?.shadowSampleCount = 16
        key.light?.shadowColor = UIColor(white: 0, alpha: 0.18)
        key.eulerAngles = SCNVector3(-0.95, -0.7, 0)
        scene.rootNode.addChildNode(key)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 400
        ambient.light?.color = UIColor.white
        scene.rootNode.addChildNode(ambient)

        // The four named cameras.
        addCamera(.defaultView, at: SCNVector3(0, 7.4, 12.8), lookingAt: SCNVector3(0, 0.1, 0), fieldOfView: 30)
        addCamera(.grilleView, at: SCNVector3(0, 0.3, 11), lookingAt: SCNVector3(0, 0, 3), fieldOfView: 30)
        addCamera(.ringView, at: SCNVector3(0, 12.2, 7.0), lookingAt: SCNVector3(0, 1.0, 0), fieldOfView: 30)
        addCamera(.baseView, at: SCNVector3(-9.4, -0.2, 2.2), lookingAt: SCNVector3(-3, -0.8, 0), fieldOfView: 26)

        cameraNode.camera = SCNCamera()
        cameraNode.camera?.zNear = 0.1
        cameraNode.camera?.zFar = 100
        scene.rootNode.addChildNode(cameraNode)
        place(cameraNode, like: .defaultView)

        applyLight()
    }

    // MARK: Building blocks

    private static func matte(_ colour: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = colour
        material.roughness.contents = 0.8
        material.metalness.contents = 0
        return material
    }

    private static func shadowImage() -> UIImage {
        let size = CGSize(width: 128, height: 128)
        return UIGraphicsImageRenderer(size: size).image { context in
            let colours = [UIColor(white: 0, alpha: 0.16).cgColor, UIColor(white: 0, alpha: 0).cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colours, locations: [0.35, 1])
            else { return }
            let centre = CGPoint(x: 64, y: 64)
            context.cgContext.drawRadialGradient(
                gradient, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: 64, options: []
            )
        }
    }

    /// A pair of thin white arcs, each with a slightly larger dark shell behind it.
    private static func waveNode(radius: CGFloat) -> SCNNode {
        func arcs(width: CGFloat, colour: UIColor, depth: CGFloat) -> SCNNode {
            let path = UIBezierPath()
            for (start, end) in [(-0.62, 0.62), (CGFloat.pi - 0.62, CGFloat.pi + 0.62)] {
                let arc = UIBezierPath(arcCenter: .zero, radius: radius, startAngle: start, endAngle: end, clockwise: true)
                let stroked = arc.cgPath.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1)
                path.append(UIBezierPath(cgPath: stroked))
            }
            path.flatness = 0.005
            let shape = SCNShape(path: path, extrusionDepth: depth)
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = colour
            shape.materials = [material]
            return SCNNode(geometry: shape)
        }
        let node = SCNNode()
        let shell = arcs(width: 0.2, colour: UIColor(white: 0.1, alpha: 1), depth: 0.01)
        shell.position.z = -0.02
        node.addChildNode(shell)
        node.addChildNode(arcs(width: 0.11, colour: .white, depth: 0.02))
        return node
    }

    private func addCamera(_ view: View, at position: SCNVector3, lookingAt target: SCNVector3, fieldOfView: CGFloat) {
        let node = SCNNode()
        node.name = view.rawValue
        node.camera = SCNCamera()
        node.camera?.fieldOfView = fieldOfView
        node.position = position
        node.look(at: target)
        scene.rootNode.addChildNode(node)
        cameras[view] = node
    }

    private func place(_ node: SCNNode, like view: View) {
        guard let source = cameras[view] else { return }
        node.position = source.position
        node.orientation = source.orientation
        node.camera?.fieldOfView = source.camera?.fieldOfView ?? 30
    }

    // MARK: Camera and rotation

    /// Flies the camera to one of the four views over 0.6 seconds. Away from the
    /// default view the cap squares up and stops swaying, so the part is in frame.
    func fly(to view: View, animated: Bool = true) {
        guard view != self.view else { return }
        self.view = view
        springBack?.cancel()
        SCNTransaction.begin()
        SCNTransaction.animationDuration = !animated ? 0 : (reduceMotion ? 0.2 : 0.6 * DS.Motion.slowFactor)
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        place(cameraNode, like: view)
        turnNode.eulerAngles.y = 0
        SCNTransaction.commit()
        updateSway()
    }

    /// Dragging turns the cap freely.
    func turn(by radians: Float) {
        springBack?.cancel()
        turnNode.eulerAngles.y += radians
    }

    /// After a drag ends, the cap springs back to its default angle a second later.
    func endTurn() {
        springBack?.cancel()
        springBack = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            guard let self else { return }
            // Take the short way round.
            let turns = (self.turnNode.eulerAngles.y / (2 * .pi)).rounded()
            self.turnNode.eulerAngles.y -= turns * 2 * .pi
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.55 * DS.Motion.slowFactor
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1.05)
            self.turnNode.eulerAngles.y = 0
            SCNTransaction.commit()
        }
    }

    func setReduceMotion(_ isReduced: Bool) {
        reduceMotion = isReduced
        updateSway()
        applyLight()
    }

    /// ±4° over 6 seconds, in the default view only.
    private func updateSway() {
        swayNode.removeAction(forKey: "sway")
        guard view == .defaultView, !reduceMotion else {
            swayNode.runAction(.rotateTo(x: 0, y: 0, z: 0, duration: 0.3), forKey: "sway")
            return
        }
        let angle = CGFloat(4 * Double.pi / 180)
        let out = SCNAction.rotateTo(x: 0, y: angle, z: 0, duration: 3)
        let back = SCNAction.rotateTo(x: 0, y: -angle, z: 0, duration: 3)
        out.timingMode = .easeInEaseOut
        back.timingMode = .easeInEaseOut
        swayNode.runAction(.repeatForever(.sequence([out, back])), forKey: "sway")
    }

    /// Stops everything that animates, when the screen goes away.
    func pause() {
        springBack?.cancel()
        resumeWaves?.cancel()
        swayNode.removeAllActions()
        ringNode.removeAllActions()
        waveNodes.forEach { $0.removeAllActions() }
    }

    func resume() {
        updateSway()
        applyLight()
        if isWaving { loopWaves() }
    }

    // MARK: Light ring

    /// 0...1. The three stops are 0.3, 0.65 and 1.
    func setBrightness(_ value: Double) {
        brightness = min(max(value, 0), 1)
        applyLight()
    }

    func setLightPattern(_ pattern: CapSettings.LightPattern) {
        self.pattern = pattern
        applyLight()
    }

    private func applyLight() {
        ringNode.removeAction(forKey: "light")
        nonisolated(unsafe) let material = ringMaterial
        let bright = CGFloat(brightness)

        // SceneKit calls this from its own render thread while an action runs.
        let set: @Sendable (CGFloat) -> Void = { level in
            material.emission.intensity = bright * 2.4 * level
            material.diffuse.contents = UIColor(white: 0.7 + 0.3 * level * bright, alpha: 1)
        }

        switch pattern {
        case .off:
            set(0)
        case .steady:
            set(1)
        case .pulse where reduceMotion, .breathe where reduceMotion:
            set(1)
        case .pulse:
            // A 0.3 second flash every 1.2 seconds.
            let action = SCNAction.customAction(duration: 1.2) { _, elapsed in
                set(elapsed < 0.3 ? 1 : 0.08)
            }
            ringNode.runAction(.repeatForever(action), forKey: "light")
        case .breathe:
            // Three seconds in and out.
            let action = SCNAction.customAction(duration: 3) { _, elapsed in
                set(0.08 + 0.92 * (0.5 - 0.5 * cos(elapsed / 3 * 2 * .pi)))
            }
            ringNode.runAction(.repeatForever(action), forKey: "light")
        }
    }

    // MARK: Sound waves

    /// Shows the waves and keeps them rolling out of the grille.
    func setWaving(_ isOn: Bool) {
        isWaving = isOn
        resumeWaves?.cancel()
        wavesNode.isHidden = !isOn
        waveNodes.forEach { $0.removeAllActions(); $0.opacity = 0 }
        if isOn { loopWaves() }
    }

    /// 0.6 quiet, 1 normal, 1.4 loud: bigger waves that also come faster.
    func setWaveScale(_ scale: Double) {
        guard abs(scale - waveScale) > 0.01 else { return }
        waveScale = scale
        if isWaving, resumeWaves == nil { loopWaves() }
    }

    private func wave(scale: Double, duration: Double) -> SCNAction {
        let size = CGFloat(waveScale * scale)
        let start = SCNAction.group([.scale(to: size * 0.7, duration: 0), .fadeOpacity(to: 0.95, duration: 0)])
        let grow = SCNAction.group([.scale(to: size * 1.25, duration: duration), .fadeOut(duration: duration)])
        grow.timingMode = .easeOut
        return .sequence([start, grow])
    }

    private func loopWaves() {
        guard !reduceMotion else {
            // Still: one set of arcs, sized to the volume.
            for (index, node) in waveNodes.enumerated() {
                node.removeAllActions()
                node.scale = SCNVector3(Float(waveScale), Float(waveScale), Float(waveScale))
                node.opacity = index == 0 ? 0.9 : 0.5
            }
            return
        }
        // Louder is quicker: 1.1 s quiet, 0.9 s normal, 0.7 s loud.
        let duration = (0.9 - (waveScale - 1) * 0.5) * DS.Motion.slowFactor
        for (index, node) in waveNodes.enumerated() {
            node.removeAllActions()
            node.opacity = 0
            let cycle = SCNAction.sequence([wave(scale: 1, duration: duration), .wait(duration: 0.15)])
            node.runAction(.sequence([.wait(duration: Double(index) * 0.15), .repeatForever(cycle)]))
        }
    }

    /// Plays one tone's rhythm on the waves, then goes back to the steady loop.
    func pulseWaves(_ beats: [TonePlayer.Beat], length: Double) {
        guard isWaving, !reduceMotion else { return }
        resumeWaves?.cancel()
        waveNodes.forEach { $0.removeAllActions(); $0.opacity = 0 }
        for (index, beat) in beats.enumerated() {
            let node = waveNodes[index % waveNodes.count]
            node.runAction(.sequence([
                .wait(duration: beat.start),
                wave(scale: beat.size, duration: max(beat.length, 0.18)),
            ]), forKey: "beat\(index)")
        }
        resumeWaves = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(length + 0.3)) } catch { return }
            self?.resumeWaves = nil
            self?.loopWaves()
        }
    }
}

/// Shows the 3D cap. It renders on demand: only while something is moving.
struct Cap3DView: UIViewRepresentable {
    let cap: CapScene

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = cap.scene
        view.pointOfView = cap.cameraNode
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.rendersContinuously = false
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {}

    static func dismantleUIView(_ view: SCNView, coordinator: ()) {
        view.scene = nil
    }
}
