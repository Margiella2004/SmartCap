import SceneKit
import UIKit

/// The pill bottle as a real object in the scene: a white body with a label band
/// and a black cap, a soft shadow on whatever is below it, and a dotted line
/// dropping from the bottle to that shadow so its place in the room is clear.
///
/// The rig is modelled one unit tall. The controller scales it every frame so the
/// bottle stays the same size on screen however far the camera zooms.
@MainActor
final class BottleRig {
    /// Sits on the surface under the bottle.
    let node = SCNNode()

    /// How high the bottle floats while it is carried, in bottle heights.
    static let carryHover = 1.15
    /// A small lift while it is held just over a surface it has snapped to.
    static let heldHover = 0.14

    private let lift = SCNNode()
    private let bottle = SCNNode()
    private let shadow = SCNNode()
    private var dots: [SCNNode] = []

    private static let dotSpacing = 0.15
    private static let firstDot = 0.1

    init() {
        buildShadow()
        buildDots()
        buildBottle()
        update(hover: 0, tilt: simd_quatf(angle: 0, axis: SIMD3(0, 1, 0)), settle: 1)
    }

    /// `hover` is the height above the surface in bottle heights, `tilt` leans the
    /// bottle into its direction of travel, and `settle` is the landing bounce.
    func update(hover: Double, tilt: simd_quatf, settle: Double) {
        let hover = max(hover, 0)
        lift.position = SCNVector3(0, hover, 0)
        bottle.simdOrientation = tilt
        bottle.scale = SCNVector3(settle, settle, settle)

        // The higher the bottle, the wider and fainter its shadow.
        let rise = min(hover / Self.carryHover, 1)
        let spread = 0.85 + 0.4 * rise
        shadow.scale = SCNVector3(spread, spread, spread)
        // Never fully opaque: that keeps it in the blended pass, where it stays soft.
        shadow.opacity = CGFloat(0.96 - 0.4 * rise)

        // Only the dots between the shadow and the bottle's base show.
        for (index, dot) in dots.enumerated() {
            let height = Self.firstDot + Double(index) * Self.dotSpacing
            dot.isHidden = height > hover - 0.07
        }
    }

    // MARK: Parts

    private func buildBottle() {
        node.addChildNode(lift)
        lift.addChildNode(bottle)

        // A slightly larger black shell drawn inside-out gives the white body a
        // crisp outline from every side.
        // It stops just short of the base, so it never fights the surface it stands on.
        let shell = SCNCylinder(radius: 0.268, height: 0.71)
        shell.firstMaterial = Self.flat(.black)
        shell.firstMaterial?.cullMode = .front
        bottle.addChildNode(Self.part(shell, y: 0.375))

        let body = SCNCylinder(radius: 0.24, height: 0.72)
        body.firstMaterial = Self.shaded(.white)
        bottle.addChildNode(Self.part(body, y: 0.36))

        let label = SCNCylinder(radius: 0.244, height: 0.28)
        label.firstMaterial = Self.shaded(UIColor(white: 0.8, alpha: 1))
        bottle.addChildNode(Self.part(label, y: 0.37))

        let cap = SCNCylinder(radius: 0.275, height: 0.27)
        cap.firstMaterial = Self.flat(.black)
        bottle.addChildNode(Self.part(cap, y: 0.855))

        // The cap's light, seen from above.
        let light = SCNCylinder(radius: 0.075, height: 0.012)
        light.firstMaterial = Self.flat(UIColor(white: 0.82, alpha: 1))
        bottle.addChildNode(Self.part(light, y: 0.992))
    }

    private func buildShadow() {
        let plane = SCNPlane(width: 1.15, height: 1.15)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = Self.shadowImage
        material.isDoubleSided = true
        // Drawn over the surface without fighting it for depth.
        material.writesToDepthBuffer = false
        plane.firstMaterial = material
        shadow.geometry = plane
        shadow.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        shadow.position = SCNVector3(0, 0.015, 0)
        shadow.renderingOrder = 10
        node.addChildNode(shadow)
    }

    private func buildDots() {
        for index in 0..<10 {
            let sphere = SCNSphere(radius: 0.032)
            sphere.firstMaterial = Self.flat(.black)
            let dot = SCNNode(geometry: sphere)
            dot.position = SCNVector3(0, Self.firstDot + Double(index) * Self.dotSpacing, 0)
            node.addChildNode(dot)
            dots.append(dot)
        }
    }

    private static func part(_ geometry: SCNGeometry, y: Double) -> SCNNode {
        let node = SCNNode(geometry: geometry)
        node.position = SCNVector3(0, y, 0)
        return node
    }

    private static func shaded(_ colour: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .lambert
        material.diffuse.contents = colour
        return material
    }

    private static func flat(_ colour: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = colour
        return material
    }

    /// A soft round shadow: dark in the middle, fading to nothing at the edge.
    private static let shadowImage: UIImage = {
        let size = CGSize(width: 128, height: 128)
        return UIGraphicsImageRenderer(size: size).image { context in
            let colours = [
                UIColor(white: 0, alpha: 0.5).cgColor,
                UIColor(white: 0, alpha: 0.24).cgColor,
                UIColor(white: 0, alpha: 0).cgColor,
            ] as CFArray
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colours, locations: [0, 0.5, 1]
            ) else { return }
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            context.cgContext.drawRadialGradient(
                gradient, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: size.width / 2, options: []
            )
        }
    }()
}
