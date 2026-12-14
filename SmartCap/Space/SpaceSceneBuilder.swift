import SceneKit
import UIKit

/// The white maquette (Part 7, section 1): one matte white material, with
/// faces told apart by light. Edges are barely darker than the faces they
/// border, so they read as a change of shade, not as drawn lines.
enum SpaceColours {
    static let floor = UIColor.white
    static let floorLine = UIColor(white: 0.9, alpha: 1)
    static let wall = UIColor(white: 0.96, alpha: 1)
    static let wallLine = UIColor(white: 0.86, alpha: 1)
    static let furniture = UIColor.white
    static let furnitureLine = UIColor(white: 0.82, alpha: 1)
}

/// A material that draws a crisp outline around every face it covers. The outline
/// keeps the same thickness on screen however far the camera zooms.
@MainActor
final class EdgedMaterial {
    let material = SCNMaterial()
    /// The everyday outline thickness per face, in points. Two faces meet at an
    /// edge, so an inner edge reads as twice this.
    let baseEdgePoints: CGFloat

    private var edgePoints: CGFloat
    private var displayScale: CGFloat = 3
    private let baseEdge: UIColor
    private var isOutlineOnly = false

    // Written in Metal's shading language, which is what SceneKit compiles on iOS.
    // Distances are measured in pixels, so lines keep their thickness at any zoom.
    private static let shader = """
    #pragma arguments
    float edgeWidth;
    float3 edgeColor;
    float dashAmount;
    float outlineOnly;
    float tintAmount;
    float3 tintColor;

    #pragma body
    float2 edgeUV = _surface.diffuseTexcoord;
    float2 edgePixel = max(fwidth(edgeUV), float2(0.000001, 0.000001));
    float2 edgeStep = edgePixel * edgeWidth;
    float2 edgeNear = smoothstep(edgeStep * 0.5, edgeStep * 1.5, edgeUV);
    float2 edgeFar = smoothstep(edgeStep * 0.5, edgeStep * 1.5, float2(1.0, 1.0) - edgeUV);
    float edgeAmount = 1.0 - edgeNear.x * edgeNear.y * edgeFar.x * edgeFar.y;

    float2 dashInset = min(edgeUV, float2(1.0, 1.0) - edgeUV) / edgePixel;
    float dashDistance = min(dashInset.x, dashInset.y);
    float dashAlong = dashInset.x < dashInset.y ? edgeUV.y / edgePixel.y : edgeUV.x / edgePixel.x;
    float dashStart = edgeWidth * 3.0 + 4.0;
    float dashBand = smoothstep(dashStart, dashStart + 1.0, dashDistance) * (1.0 - smoothstep(dashStart + 3.0, dashStart + 4.0, dashDistance));
    float dashOn = step(0.5, fract(dashAlong / 16.0));
    float3 dashedColor = mix(_output.color.rgb, float3(0.42, 0.42, 0.42) * _output.color.a, dashBand * dashOn * dashAmount);

    // A tint keeps the shading: white surfaces take the colour, greys a darker one.
    float3 tintedColor = dashedColor * mix(float3(1.0, 1.0, 1.0), tintColor, tintAmount);
    // Outline only: the fill is thrown away, so just the edges are drawn and
    // whatever is behind shows through.
    if (outlineOnly > 0.5 && edgeAmount < 0.5) {
        discard_fragment();
    }
    _output.color.rgb = mix(tintedColor, edgeColor * _output.color.a, max(edgeAmount, outlineOnly));
    """

    init(fill: UIColor, edge: UIColor, edgePoints: CGFloat) {
        baseEdgePoints = edgePoints
        self.edgePoints = edgePoints
        baseEdge = edge
        material.lightingModel = .lambert
        material.isDoubleSided = false
        material.shaderModifiers = [.fragment: Self.shader]
        setFill(fill)
        setEdge(edge)
        setDashed(false)
        material.setValue(NSNumber(value: Float(0)), forKey: "outlineOnly")
        setTint(.white, amount: 0)
        updateWidth()
    }

    /// The outline is drawn from texture coordinates, which SceneKit only supplies
    /// when the surface has a texture. So the fill is a tiny solid-colour image.
    func setFill(_ colour: UIColor) {
        material.diffuse.contents = Self.swatch(colour)
    }

    func setEdge(_ colour: UIColor) {
        var white: CGFloat = 0
        colour.getWhite(&white, alpha: nil)
        material.setValue(SCNVector3(Float(white), Float(white), Float(white)), forKey: "edgeColor")
    }

    /// `nil` goes back to the everyday thickness.
    func setEdgePoints(_ points: CGFloat?) {
        edgePoints = points ?? baseEdgePoints
        updateWidth()
    }

    /// Flat is one even tone on every face, with no shading: "solid white".
    func setFlat(_ isFlat: Bool) {
        material.lightingModel = isFlat ? .constant : .lambert
    }

    /// A dotted outline just inside the edge: the landing zone on a surface.
    func setDashed(_ isDashed: Bool) {
        material.setValue(NSNumber(value: isDashed ? Float(1) : Float(0)), forKey: "dashAmount")
    }

    func setDisplayScale(_ scale: CGFloat) {
        displayScale = scale
        updateWidth()
    }

    /// Draws the edges and nothing else: a wireframe, for something still being built.
    /// The edges go dark so they read without a fill behind them, and stay hairlines.
    func setOutlineOnly(_ isOutline: Bool) {
        guard isOutline != isOutlineOnly else { return }
        isOutlineOnly = isOutline
        material.setValue(NSNumber(value: isOutline ? Float(1) : Float(0)), forKey: "outlineOnly")
        setEdge(isOutline ? UIColor(white: 0.3, alpha: 1) : baseEdge)
        updateWidth()
    }

    /// Washes the fill with a colour. `amount` runs from 0 (none) to 1 (full).
    func setTint(_ colour: UIColor, amount: CGFloat) {
        var red: CGFloat = 1
        var green: CGFloat = 1
        var blue: CGFloat = 1
        colour.getRed(&red, green: &green, blue: &blue, alpha: nil)
        material.setValue(SCNVector3(Float(red), Float(green), Float(blue)), forKey: "tintColor")
        material.setValue(NSNumber(value: Float(min(max(amount, 0), 1))), forKey: "tintAmount")
    }

    private func updateWidth() {
        let points = isOutlineOnly ? max(edgePoints, 0.3) : edgePoints
        material.setValue(NSNumber(value: Float(points * displayScale)), forKey: "edgeWidth")
    }

    private static var swatches: [CGFloat: UIImage] = [:]

    private static func swatch(_ colour: UIColor) -> UIImage {
        var white: CGFloat = 0
        colour.getWhite(&white, alpha: nil)
        if let cached = swatches[white] { return cached }
        let size = CGSize(width: 2, height: 2)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            UIColor(white: white, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        swatches[white] = image
        return image
    }
}

/// The nodes that make up one piece of furniture.
@MainActor
struct ObjectVisual {
    let object: SpaceObject
    let node: SCNNode
    /// Sides and extra shapes.
    let body: EdgedMaterial
    /// The top face of the main surface, where a bottle would sit.
    let top: EdgedMaterial
}

/// The nodes that make up one room.
@MainActor
struct RoomVisual {
    let room: Room
    /// Sits at the room's centre, so scaling it lifts the whole room in place.
    let node: SCNNode
    /// Walls and furniture: everything that rises from the floor.
    let raised: SCNNode
    let walls: SCNNode
    var objects: [ObjectVisual]
    /// Every material in the room: floor, walls and furniture.
    let materials: [EdgedMaterial]
}

/// Turns a `SpaceModel` into SceneKit nodes: white floors, low grey walls and
/// white furniture with black edges.
@MainActor
struct SpaceSceneBuilder {
    static let wallHeight = 0.6
    static let wallThickness = 0.1

    private(set) var materials: [EdgedMaterial] = []
    /// Scales every outline. The miniature uses a smaller value than the full
    /// space, so its lines stay hairlines when the model is small.
    var edgeScale: CGFloat = 1

    init(edgeScale: CGFloat = 1) {
        self.edgeScale = edgeScale
    }

    mutating func makeRoom(_ room: Room, in space: SpaceModel) -> RoomVisual {
        let centre = room.centre
        let firstMaterial = materials.count
        let node = SCNNode()
        node.name = "room:\(room.id)"
        node.position = SCNVector3(centre.x, 0, centre.z)

        node.addChildNode(makeFloor(room))

        let raised = SCNNode()
        node.addChildNode(raised)

        let walls = SCNNode()
        let wallMaterial = edged(fill: SpaceColours.wall, edge: SpaceColours.wallLine, points: 0.3)
        for segment in room.walls {
            walls.addChildNode(makeWall(segment, material: wallMaterial, roomCentre: centre))
        }
        raised.addChildNode(walls)

        var objects: [ObjectVisual] = []
        for object in space.objects(in: room.id) {
            let visual = makeObject(object, roomCentre: centre)
            raised.addChildNode(visual.node)
            objects.append(visual)
        }

        return RoomVisual(
            room: room, node: node, raised: raised, walls: walls, objects: objects,
            materials: Array(materials[firstMaterial...])
        )
    }

    // MARK: Pieces

    private mutating func edged(fill: UIColor, edge: UIColor, points: CGFloat) -> EdgedMaterial {
        let material = EdgedMaterial(fill: fill, edge: edge, edgePoints: points * edgeScale)
        materials.append(material)
        return material
    }

    /// A white slab with the room's boundary as a thin grey line. Rooms are drawn
    /// as the rectangle around their floor polygon, which is exact for the premade
    /// apartment.
    private mutating func makeFloor(_ room: Room) -> SCNNode {
        let xs = room.floor.map(\.x)
        let zs = room.floor.map(\.z)
        let width = (xs.max() ?? 1) - (xs.min() ?? 0)
        let depth = (zs.max() ?? 1) - (zs.min() ?? 0)
        let material = edged(fill: SpaceColours.floor, edge: SpaceColours.floorLine, points: 0.4)
        let node = Self.box(width: width, height: 0.04, depth: depth, materials: [material.material])
        node.position = SCNVector3(0, -0.02, 0)
        return node
    }

    private func makeWall(_ segment: WallSegment, material: EdgedMaterial, roomCentre: FloorPoint) -> SCNNode {
        let dx = segment.to.x - segment.from.x
        let dz = segment.to.z - segment.from.z
        let length = (dx * dx + dz * dz).squareRoot()
        let node = Self.box(
            // A little extra length closes the corners where two walls meet.
            width: length + Self.wallThickness,
            height: Self.wallHeight,
            depth: Self.wallThickness,
            materials: [material.material]
        )
        node.position = SCNVector3(
            (segment.from.x + segment.to.x) / 2 - roomCentre.x,
            Self.wallHeight / 2,
            (segment.from.z + segment.to.z) / 2 - roomCentre.z
        )
        node.eulerAngles.y = Float(-atan2(dz, dx))
        return node
    }

    private mutating func makeObject(_ object: SpaceObject, roomCentre: FloorPoint) -> ObjectVisual {
        let body = edged(fill: SpaceColours.furniture, edge: SpaceColours.furnitureLine, points: 0.3)
        let top = edged(fill: SpaceColours.furniture, edge: SpaceColours.furnitureLine, points: 0.3)
        let node = SCNNode()
        node.name = "object:\(object.id)"
        node.position = SCNVector3(object.position.x - roomCentre.x, object.position.y, object.position.z - roomCentre.z)
        node.eulerAngles.y = Float(object.rotation)

        let w = object.size.w
        let d = object.size.d
        let h = object.size.h
        // SceneKit orders a box's materials: front, right, back, left, top, bottom.
        let surface = [body.material, body.material, body.material, body.material, top.material, body.material]

        func add(_ width: Double, _ height: Double, _ depth: Double, x: Double = 0, y: Double, z: Double = 0, isSurface: Bool = false) {
            let part = Self.box(width: width, height: height, depth: depth, materials: isSurface ? surface : [body.material])
            part.position = SCNVector3(x, y, z)
            node.addChildNode(part)
        }

        switch object.kind {
        case .table:
            // A slab on four legs.
            let slab = min(0.06, h * 0.2)
            let leg = min(0.07, min(w, d) * 0.18)
            add(w, slab, d, y: h - slab / 2, isSurface: true)
            for sx in [-1.0, 1.0] {
                for sz in [-1.0, 1.0] {
                    add(leg, h - slab, leg, x: sx * (w / 2 - leg), y: (h - slab) / 2, z: sz * (d / 2 - leg))
                }
            }
        case .bed:
            // A mattress, a headboard, and two pillows at the head.
            add(w, h, d, y: h / 2, isSurface: true)
            add(w, h + 0.4, 0.08, y: (h + 0.4) / 2, z: -d / 2 + 0.04)
            for sx in [-1.0, 1.0] {
                add(w * 0.38, 0.12, 0.42, x: sx * w * 0.23, y: h + 0.06, z: -d / 2 + 0.36)
            }
        case .sofa:
            // A seat, a backrest along the back, and two arms.
            let arm = 0.18
            add(w, h, d, y: h / 2, isSurface: true)
            add(w, h + 0.4, 0.22, y: (h + 0.4) / 2, z: d / 2 - 0.11)
            for sx in [-1.0, 1.0] {
                add(arm, h + 0.2, d - 0.22, x: sx * (w / 2 - arm / 2), y: (h + 0.2) / 2, z: -0.11)
            }
        default:
            add(w, h, d, y: h / 2, isSurface: true)
        }

        return ObjectVisual(object: object, node: node, body: body, top: top)
    }

    private static func box(width: Double, height: Double, depth: Double, materials: [SCNMaterial]) -> SCNNode {
        let geometry = SCNBox(width: width, height: height, length: depth, chamferRadius: 0)
        geometry.materials = materials
        return SCNNode(geometry: geometry)
    }
}
