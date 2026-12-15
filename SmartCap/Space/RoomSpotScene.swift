import SceneKit
import SwiftUI
import UIKit

/// One generic room in 3D: a floor, two low walls and a few plain pieces of
/// furniture. Some pieces are surfaces a bottle can sit on; the person taps
/// one to move the bottle there, and the one holding it turns lavender.
/// Rooms are deliberately generic, one per kind, not anyone's home.
///
/// Drawn as line art (non-photorealistic rendering): an isometric
/// orthographic camera, unlit flat fills with no shading or shadow, and an
/// ink line on every edge (the idea of three.js's EdgesGeometry). Each line
/// is a thin rod along the edge, nudged toward the camera so it never sinks
/// into its own faces. The camera is orthographic, so a rod's thickness in
/// the scene is its thickness on screen: every line is the same width.
struct GenericRoom {
    let kind: RoomKind
    fileprivate let pieces: [Piece]
    /// Where a bottle can go, the recommended one first.
    let surfaces: [Surface]

    /// The recommended surface: "nightstand".
    var surfaceName: String { surfaces[0].name }

    struct Surface: Equatable {
        /// "nightstand"
        let name: String
        /// The piece that turns lavender.
        fileprivate let piece: Int
        /// Where the bottle stands, on top of the piece.
        fileprivate let spot: SIMD3<Float>
    }

    fileprivate struct Piece {
        var size: SIMD3<Float>
        /// The centre of the footprint; y is where the piece's bottom sits.
        var at: SIMD3<Float>
    }

    func surface(named name: String?) -> Surface {
        surfaces.first { $0.name == name } ?? surfaces[0]
    }

    static func forKind(_ kind: RoomKind) -> GenericRoom {
        typealias P = Piece
        typealias S = Surface
        switch kind {
        case .bedroom, .dormRoom:
            return GenericRoom(kind: kind, pieces: [
                P(size: [1.1, 0.32, 1.9], at: [-0.75, 0, -0.45]),
                P(size: [1.04, 0.14, 1.84], at: [-0.75, 0.32, -0.45]),
                P(size: [0.75, 0.12, 0.32], at: [-0.75, 0.46, -1.15]),
                P(size: [0.46, 0.55, 0.42], at: [0.1, 0, -1.2]),
                P(size: [0.85, 0.95, 0.5], at: [1.0, 0, -1.2]),
            ], surfaces: [
                S(name: "nightstand", piece: 3, spot: [0.1, 0.55, -1.2]),
                S(name: "dresser", piece: 4, spot: [1.15, 0.95, -1.2]),
            ])
        case .kitchen, .kitchenette, .other:
            return GenericRoom(kind: kind, pieces: [
                P(size: [0.7, 1.6, 0.62], at: [-1.08, 0, -1.12]),
                P(size: [2.0, 0.9, 0.6], at: [0.4, 0, -1.13]),
                P(size: [0.5, 0.02, 0.36], at: [0.0, 0.9, -1.13]),
                P(size: [0.9, 0.75, 0.6], at: [0.2, 0, 0.35]),
            ], surfaces: [
                S(name: "counter", piece: 1, spot: [0.95, 0.9, -1.1]),
                S(name: "table", piece: 3, spot: [0.4, 0.75, 0.35]),
            ])
        case .livingRoom, .commonArea:
            return GenericRoom(kind: kind, pieces: [
                P(size: [2.2, 0.01, 1.6], at: [-0.1, 0, -0.3]),
                P(size: [1.8, 0.4, 0.8], at: [-0.2, 0, -1.05]),
                P(size: [1.8, 0.45, 0.22], at: [-0.2, 0.4, -1.37]),
                P(size: [0.22, 0.25, 0.8], at: [-1.0, 0.4, -1.05]),
                P(size: [0.22, 0.25, 0.8], at: [0.6, 0.4, -1.05]),
                P(size: [0.9, 0.4, 0.55], at: [-0.2, 0, 0.05]),
                P(size: [0.45, 0.55, 0.45], at: [1.05, 0, -1.1]),
            ], surfaces: [
                S(name: "coffee table", piece: 5, spot: [0.05, 0.4, 0.05]),
                S(name: "side table", piece: 6, spot: [1.05, 0.55, -1.1]),
            ])
        case .office:
            return GenericRoom(kind: kind, pieces: [
                P(size: [1.3, 0.75, 0.62], at: [0.2, 0, -1.12]),
                P(size: [0.5, 0.45, 0.5], at: [0.2, 0, -0.35]),
                P(size: [0.5, 0.5, 0.08], at: [0.2, 0.45, -0.12]),
                P(size: [0.4, 1.1, 0.9], at: [-1.2, 0, -0.6]),
            ], surfaces: [
                S(name: "desk", piece: 0, spot: [0.6, 0.75, -1.1]),
                S(name: "shelf", piece: 3, spot: [-1.2, 1.1, -0.45]),
            ])
        case .entryway:
            return GenericRoom(kind: kind, pieces: [
                P(size: [1.1, 0.8, 0.36], at: [0.3, 0, -1.25]),
                P(size: [0.06, 1.25, 0.9], at: [-1.43, 0, -0.2]),
                P(size: [0.9, 0.45, 0.4], at: [-1.1, 0, 0.75]),
            ], surfaces: [
                S(name: "side table", piece: 0, spot: [0.6, 0.8, -1.25]),
                S(name: "bench", piece: 2, spot: [-0.95, 0.45, 0.75]),
            ])
        case .bathroom:
            // Never recommended (steam), but drawn if asked.
            return GenericRoom(kind: kind, pieces: [
                P(size: [0.9, 0.85, 0.5], at: [0.2, 0, -1.2]),
                P(size: [0.45, 0.02, 0.3], at: [0.1, 0.85, -1.2]),
            ], surfaces: [
                S(name: "shelf", piece: 0, spot: [0.5, 0.85, -1.2]),
            ])
        }
    }
}

enum RoomPalette {
    /// Every line in the drawing.
    static let ink = UIColor(white: 0.12, alpha: 1)

    /// The furniture holding the bottle.
    static let chosen = UIColor(red: 0.84, green: 0.76, blue: 1.0, alpha: 1)
    /// The small dot on the other surfaces: "you can put it here".
    static let dot = UIColor(red: 0x9C / 255, green: 0x63 / 255, blue: 1, alpha: 0.75)
    static let amber = UIColor(red: 0.97, green: 0.62, blue: 0.20, alpha: 1)
    static let purple = UIColor(red: 0x9C / 255, green: 0x63 / 255, blue: 1, alpha: 1)
}

/// The built room: what moves when the person picks another surface.
@MainActor
final class RoomSpotRig {
    let scene = SCNScene()
    let camera = SCNNode()
    private let room: GenericRoom
    private let holder = SCNNode()
    private var pieceMaterials: [SCNMaterial] = []
    private var dots: [String: SCNNode] = [:]
    private(set) var selected: String?
    private let reduceMotion: Bool

    init(room: GenericRoom, reduceMotion: Bool) {
        self.room = room
        self.reduceMotion = reduceMotion
        build()
    }

    /// The surface under a point in the view, if any.
    func surface(at point: CGPoint, in view: SCNView) -> String? {
        let hits = view.hitTest(point, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
        for hit in hits {
            var node: SCNNode? = hit.node
            while let current = node {
                if let name = current.name, name.hasPrefix("surface:") {
                    return String(name.dropFirst("surface:".count))
                }
                node = current.parent
            }
        }
        return nil
    }

    /// Moves the bottle to a surface and fills it; the others go back to white.
    func select(_ name: String, animated: Bool) {
        guard name != selected else { return }
        selected = name
        let surface = room.surface(named: name)
        for (index, material) in pieceMaterials.enumerated() {
            let isChosen = room.surfaces.contains { $0.piece == index && $0.name == name }
            material.diffuse.contents = isChosen ? RoomPalette.chosen : UIColor.white
        }
        for (dotName, dot) in dots { dot.isHidden = dotName == name }

        let target = SCNVector3(surface.spot.x, surface.spot.y, surface.spot.z)
        guard animated, !reduceMotion else {
            holder.removeAllActions()
            holder.position = target
            return
        }
        // A little hop across the room.
        let start = holder.position
        let lift = Float(0.45)
        let duration = 0.42
        let hop = SCNAction.customAction(duration: duration) { node, elapsed in
            let t = Float(elapsed / duration)
            let eased = t * t * (3 - 2 * t)
            let x = start.x + (target.x - start.x) * eased
            let z = start.z + (target.z - start.z) * eased
            let base = start.y + (target.y - start.y) * eased
            node.position = SCNVector3(x, base + 4 * t * (1 - t) * lift, z)
        }
        holder.removeAllActions()
        holder.runAction(hop)
    }

    private func build() {
        let root = SCNNode()
        scene.rootNode.addChildNode(root)

        root.addChildNode(RoomSpotSceneBuilder.box([3.0, 0.1, 3.0], at: [0, -0.1, 0]).node)
        root.addChildNode(RoomSpotSceneBuilder.box([3.0, 1.4, 0.1], at: [0, 0, -1.55]).node)
        root.addChildNode(RoomSpotSceneBuilder.box([0.1, 1.4, 3.0], at: [-1.55, 0, 0]).node)

        for (index, piece) in room.pieces.enumerated() {
            let (node, material) = RoomSpotSceneBuilder.box(piece.size, at: piece.at)
            if let surface = room.surfaces.first(where: { $0.piece == index }) {
                node.name = "surface:\(surface.name)"
            }
            root.addChildNode(node)
            pieceMaterials.append(material)
        }

        // A dot on every free surface, hidden on the one holding the bottle.
        for surface in room.surfaces where room.surfaces.count > 1 {
            let dot = SCNNode(geometry: SCNCylinder(radius: 0.085, height: 0.01))
            dot.geometry?.firstMaterial = RoomSpotSceneBuilder.flat(RoomPalette.dot)
            dot.simdPosition = surface.spot + [0, 0.008, 0]
            dot.renderingOrder = 50
            dot.name = "surface:\(surface.name)"
            root.addChildNode(dot)
            dots[surface.name] = dot
            if !reduceMotion {
                let grow = SCNAction.scale(to: 1.25, duration: 0.9)
                grow.timingMode = .easeInEaseOut
                let shrink = SCNAction.scale(to: 1.0, duration: 0.9)
                shrink.timingMode = .easeInEaseOut
                dot.runAction(.repeatForever(.sequence([grow, shrink])))
            }
        }

        root.addChildNode(holder)
        let bottle = PillBottleModel.make()
        let size = Float(PillBottleModel.scale)
        bottle.scale = SCNVector3(size, size, size)
        holder.addChildNode(bottle)

        if !reduceMotion {
            let up = SCNAction.moveBy(x: 0, y: 0.02, z: 0, duration: 1.1)
            up.timingMode = .easeInEaseOut
            bottle.runAction(.repeatForever(.sequence([up, up.reversed()])))
            // A slow sway so the room reads as 3D, never a full turn.
            let sway = SCNAction.sequence([
                .rotateBy(x: 0, y: 0.22, z: 0, duration: 3.5),
                .rotateBy(x: 0, y: -0.22, z: 0, duration: 3.5),
            ])
            sway.timingMode = .easeInEaseOut
            root.runAction(.repeatForever(sway))
            root.eulerAngles.y = -0.11
        }

        // Isometric: orthographic, looking down the cube's diagonal at 35.26°.
        // Unlit materials, so no lights and no shadows.
        let lens = SCNCamera()
        lens.usesOrthographicProjection = true
        lens.orthographicScale = 2.4
        lens.zNear = 0.1
        lens.zFar = 50
        camera.camera = lens
        camera.position = SCNVector3(5, 5, 5)
        camera.look(at: SCNVector3(-0.05, 0.4, -0.05))
        scene.rootNode.addChildNode(camera)
    }
}

@MainActor
enum RoomSpotSceneBuilder {
    /// Every line's thickness in scene units: about 0.6 pt on screen.
    static let line: CGFloat = 0.0085
    /// How far lines come toward the camera, so they sit on their faces.
    static let lift: Float = 0.04

    /// The ink for every line: unlit, nudged toward the camera.
    static let ink: SCNMaterial = {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = RoomPalette.ink
        material.shaderModifiers = [.geometry: """
        float4 viewPosition = scn_node.modelViewTransform * _geometry.position;
        viewPosition.z += \(lift);
        _geometry.position = scn_node.inverseModelViewTransform * viewPosition;
        """]
        return material
    }()

    /// A flat white box, no bevel, with an ink line on all twelve edges.
    static func box(_ size: SIMD3<Float>, at: SIMD3<Float>) -> (node: SCNNode, material: SCNMaterial) {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = UIColor.white
        let geometry = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: 0)
        geometry.firstMaterial = material
        let node = SCNNode(geometry: geometry)
        node.simdPosition = [at.x, at.y + size.y / 2, at.z]

        let half = size / 2
        for a in [Float(-1), 1] {
            for b in [Float(-1), 1] {
                node.addChildNode(edge(length: size.x, along: .x, at: [0, a * half.y, b * half.z]))
                node.addChildNode(edge(length: size.y, along: .y, at: [a * half.x, 0, b * half.z]))
                node.addChildNode(edge(length: size.z, along: .z, at: [a * half.x, b * half.y, 0]))
            }
        }
        return (node, material)
    }

    enum Axis { case x, y, z }

    /// One line: a thin rod centred on the edge.
    static func edge(length: Float, along axis: Axis, at position: SIMD3<Float>) -> SCNNode {
        let rod = SCNCylinder(radius: line / 2, height: CGFloat(length) + line)
        rod.radialSegmentCount = 6
        rod.firstMaterial = ink
        let node = SCNNode(geometry: rod)
        node.simdPosition = position
        switch axis {
        case .x: node.eulerAngles.z = .pi / 2
        case .y: break
        case .z: node.eulerAngles.x = .pi / 2
        }
        return node
    }

    static func flat(_ colour: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = colour
        material.writesToDepthBuffer = false
        return material
    }
}

/// A chunky pill bottle in the same line art: a flat amber body and white
/// child-proof cap (the outline pass inks their edges), ink ridges round the
/// cap and SmartCap's purple light on top. No label. One unit tall.
enum PillBottleModel {
    /// How big the bottle is drawn in the room.
    static let scale: CGFloat = 0.36

    @MainActor
    static func make() -> SCNNode {
        let bottle = SCNNode()

        // The bottle is drawn at this scale, so lines are thickened to match.
        let line = RoomSpotSceneBuilder.line / scale

        func cylinder(radius: CGFloat, height: CGFloat, y: Float, fill: UIColor, rims: [Float]) {
            let shape = SCNCylinder(radius: radius, height: height)
            shape.firstMaterial = flat(fill)
            let node = SCNNode(geometry: shape)
            node.position = SCNVector3(0, y, 0)
            bottle.addChildNode(node)

            // The outline down the sides: an inverted hull, one line wide.
            let hull = SCNCylinder(radius: radius + line, height: height + line * 2)
            let back = flat(RoomPalette.ink)
            back.cullMode = .front
            hull.firstMaterial = back
            let outline = SCNNode(geometry: hull)
            outline.position = node.position
            bottle.addChildNode(outline)

            // The rims round the top and bottom, as rings of the same line.
            for rim in rims {
                let ring = SCNTorus(ringRadius: radius, pipeRadius: line / 2)
                ring.pipeSegmentCount = 6
                ring.ringSegmentCount = 48
                ring.firstMaterial = RoomSpotSceneBuilder.ink
                let node = SCNNode(geometry: ring)
                node.position = SCNVector3(0, rim, 0)
                bottle.addChildNode(node)
            }
        }

        cylinder(radius: 0.30, height: 0.74, y: 0.37, fill: RoomPalette.amber, rims: [0])
        cylinder(radius: 0.34, height: 0.24, y: 0.86, fill: .white, rims: [0.74, 0.98])

        // Ridges round the cap, as short ink lines.
        let ridge = SCNBox(width: line, height: 0.15, length: line, chamferRadius: 0)
        ridge.firstMaterial = flat(RoomPalette.ink)
        for index in 0..<16 {
            let angle = Float(index) / 16 * 2 * .pi
            let node = SCNNode(geometry: ridge)
            node.position = SCNVector3(0.342 * cos(angle), 0.86, 0.342 * sin(angle))
            bottle.addChildNode(node)
        }

        // SmartCap's light.
        let light = SCNNode(geometry: SCNCylinder(radius: 0.09, height: 0.01))
        light.geometry?.firstMaterial = flat(RoomPalette.purple)

        light.position = SCNVector3(0, 0.985, 0)
        bottle.addChildNode(light)

        return bottle
    }

    @MainActor
    private static func flat(_ colour: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = colour
        return material
    }
}

/// The scene in SwiftUI, antialiased and on a clear background. Tapping a
/// surface picks it; `selected` moves the bottle there.
struct RoomSpotSceneView: UIViewRepresentable {
    let room: GenericRoom
    let selected: String
    let onSelect: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let rig = RoomSpotRig(room: room, reduceMotion: reduceMotion)
        rig.select(selected, animated: false)
        context.coordinator.rig = rig
        context.coordinator.onSelect = onSelect

        let view = SCNView()
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.isPlaying = true
        view.rendersContinuously = !reduceMotion
        view.allowsCameraControl = false
        view.scene = rig.scene
        view.pointOfView = rig.camera
        view.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:))))
        view.isAccessibilityElement = true
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.onSelect = onSelect
        context.coordinator.rig?.select(selected, animated: true)
        view.accessibilityLabel = "Your \(room.kind.name.lowercased()), with your bottle on the \(selected)"
        view.accessibilityCustomActions = room.surfaces.filter { $0.name != selected }.map { surface in
            UIAccessibilityCustomAction(name: "Put it on the \(surface.name)") { _ in
                onSelect(surface.name)
                return true
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject {
        var rig: RoomSpotRig?
        var onSelect: ((String) -> Void)?

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? SCNView, let rig,
                  let name = rig.surface(at: gesture.location(in: view), in: view),
                  name != rig.selected else { return }
            Haptics.play(.select)
            onSelect?(name)
        }
    }
}
