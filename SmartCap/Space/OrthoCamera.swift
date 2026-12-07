import CoreGraphics
import simd

/// The dollhouse camera, as plain maths. An orthographic view from `pitch` above
/// the horizon, turned `yaw` around the vertical axis.
///
/// Everything that needs to know where a 3D point lands on screen (labels, taps,
/// and later the snap targets) asks this, so it never depends on the renderer.
struct OrthoCamera: Equatable, Sendable {
    /// Radians around the vertical axis. Zero looks north from the south side.
    var yaw: Double
    /// Radians above the horizon.
    var pitch: Double
    /// A point in the world, in metres...
    var focus: SIMD3<Double>
    /// ...and where that point sits in the view, in points.
    var anchor: CGPoint
    var pointsPerMetre: Double
    var viewSize: CGSize

    static let defaultPitch = 35.0 * .pi / 180

    /// Screen-right, in the world.
    var right: SIMD3<Double> {
        SIMD3(cos(yaw), 0, -sin(yaw))
    }

    /// Screen-up, in the world.
    var up: SIMD3<Double> {
        SIMD3(-sin(yaw) * sin(pitch), cos(pitch), -cos(yaw) * sin(pitch))
    }

    /// From the scene towards the camera.
    var back: SIMD3<Double> {
        SIMD3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
    }

    func project(_ point: SIMD3<Double>) -> CGPoint {
        let offset = point - focus
        return CGPoint(
            x: Double(anchor.x) + simd_dot(offset, right) * pointsPerMetre,
            y: Double(anchor.y) - simd_dot(offset, up) * pointsPerMetre
        )
    }

    /// A point on the line of sight through a screen point, far back towards the camera.
    func rayOrigin(through point: CGPoint) -> SIMD3<Double> {
        let across = Double(point.x - anchor.x) / pointsPerMetre
        let upward = -Double(point.y - anchor.y) / pointsPerMetre
        return focus + across * right + upward * up + 100 * back
    }

    /// Where the line of sight through a screen point meets the horizontal plane at `height`.
    func unproject(_ point: CGPoint, toHeight height: Double) -> SIMD3<Double>? {
        let origin = rayOrigin(through: point)
        let direction = -back
        guard abs(direction.y) > 1e-6 else { return nil }
        return origin + ((height - origin.y) / direction.y) * direction
    }

    /// The camera that frames `points` inside `rect`, centred, as large as will fit.
    static func fitting(
        _ points: [SIMD3<Double>],
        yaw: Double,
        pitch: Double = defaultPitch,
        in rect: CGRect,
        viewSize: CGSize
    ) -> OrthoCamera {
        var low = points.first ?? .zero
        var high = low
        for point in points {
            low = simd_min(low, point)
            high = simd_max(high, point)
        }
        var camera = OrthoCamera(
            yaw: yaw,
            pitch: pitch,
            focus: (low + high) / 2,
            anchor: CGPoint(x: rect.midX, y: rect.midY),
            pointsPerMetre: 1,
            viewSize: viewSize
        )
        var halfWidth = 0.001
        var halfHeight = 0.001
        for point in points {
            let offset = point - camera.focus
            halfWidth = max(halfWidth, abs(simd_dot(offset, camera.right)))
            halfHeight = max(halfHeight, abs(simd_dot(offset, camera.up)))
        }
        camera.pointsPerMetre = min(Double(rect.width) / (2 * halfWidth), Double(rect.height) / (2 * halfHeight))
        return camera
    }

    // MARK: For the renderer

    /// SceneKit's orthographic scale: half the height of the view, in metres.
    var orthographicScale: Double {
        Double(viewSize.height) / 2 / pointsPerMetre
    }

    /// The camera node's transform: x is screen-right, y is screen-up, and it looks down -z.
    var transform: simd_float4x4 {
        let across = Double(viewSize.width / 2 - anchor.x) / pointsPerMetre
        let down = Double(viewSize.height / 2 - anchor.y) / pointsPerMetre
        let centre = focus + across * right - down * up
        let position = centre + 40 * back
        return simd_float4x4(columns: (
            SIMD4<Float>(SIMD3<Float>(right), 0),
            SIMD4<Float>(SIMD3<Float>(up), 0),
            SIMD4<Float>(SIMD3<Float>(back), 0),
            SIMD4<Float>(SIMD3<Float>(position), 1)
        ))
    }
}

// MARK: Picking

/// What a tap on the model landed on.
struct SpaceHit: Equatable, Sendable {
    var roomID: String
    /// The piece of furniture under the tap, if there is one.
    var objectID: String?
}

extension SpaceModel {
    /// The first thing a line of sight meets: a piece of furniture, or a room's floor.
    func hit(from origin: SIMD3<Double>, direction: SIMD3<Double>) -> SpaceHit? {
        var nearest: (distance: Double, hit: SpaceHit)?

        for object in objects {
            // Work in the object's own frame, so a turned object is still a plain box.
            let centre = SIMD3(object.position.x, object.position.y + object.size.h / 2, object.position.z)
            let localOrigin = Self.rotate(origin - centre, by: -object.rotation)
            let localDirection = Self.rotate(direction, by: -object.rotation)
            let half = SIMD3(object.size.w / 2, object.size.h / 2, object.size.d / 2)
            if let distance = Self.boxEntry(origin: localOrigin, direction: localDirection, half: half),
               distance < (nearest?.distance ?? .infinity) {
                nearest = (distance, SpaceHit(roomID: object.roomId, objectID: object.id))
            }
        }

        if abs(direction.y) > 1e-6 {
            let distance = -origin.y / direction.y
            let point = origin + distance * direction
            if distance > 0, distance < (nearest?.distance ?? .infinity),
               let room = rooms.first(where: { Self.contains($0.floor, x: point.x, z: point.z) }) {
                nearest = (distance, SpaceHit(roomID: room.id, objectID: nil))
            }
        }

        return nearest?.hit
    }

    func room(containingX x: Double, z: Double) -> Room? {
        rooms.first { Self.contains($0.floor, x: x, z: z) }
    }

    /// Rotation around the vertical axis, matching `SpaceObject.rotation`.
    fileprivate static func rotate(_ vector: SIMD3<Double>, by angle: Double) -> SIMD3<Double> {
        SIMD3(
            vector.x * cos(angle) + vector.z * sin(angle),
            vector.y,
            -vector.x * sin(angle) + vector.z * cos(angle)
        )
    }

    /// Distance along a ray to where it enters a box centred on the origin.
    fileprivate static func boxEntry(origin: SIMD3<Double>, direction: SIMD3<Double>, half: SIMD3<Double>) -> Double? {
        var enter = -Double.infinity
        var exit = Double.infinity
        for axis in 0..<3 {
            if abs(direction[axis]) < 1e-9 {
                if abs(origin[axis]) > half[axis] { return nil }
                continue
            }
            let a = (-half[axis] - origin[axis]) / direction[axis]
            let b = (half[axis] - origin[axis]) / direction[axis]
            enter = max(enter, min(a, b))
            exit = min(exit, max(a, b))
        }
        return enter <= exit && exit > 0 ? max(enter, 0) : nil
    }

    private static func contains(_ polygon: [FloorPoint], x: Double, z: Double) -> Bool {
        var inside = false
        var previous = polygon.count - 1
        for current in polygon.indices {
            let a = polygon[current]
            let b = polygon[previous]
            if (a.z > z) != (b.z > z), x < (b.x - a.x) * (z - a.z) / (b.z - a.z) + a.x {
                inside.toggle()
            }
            previous = current
        }
        return inside
    }
}

// MARK: Surfaces

/// A point on top of whatever a line of sight lands on.
struct SurfacePoint: Equatable, Sendable {
    var point: SIMD3<Double>
    /// The piece of furniture it is on, or `nil` for the floor.
    var objectID: String?
}

extension SpaceModel {
    /// The surface under a line of sight: the top of the first piece of furniture
    /// it meets, or the floor. Looking at the side of a cabinet still lands on its top.
    func surface(from origin: SIMD3<Double>, direction: SIMD3<Double>) -> SurfacePoint? {
        var nearest: (distance: Double, surface: SurfacePoint)?

        for object in objects {
            let centre = SIMD3(object.position.x, object.position.y + object.size.h / 2, object.position.z)
            let localOrigin = Self.rotate(origin - centre, by: -object.rotation)
            let localDirection = Self.rotate(direction, by: -object.rotation)
            let half = SIMD3(object.size.w / 2, object.size.h / 2, object.size.d / 2)
            guard let distance = Self.boxEntry(origin: localOrigin, direction: localDirection, half: half),
                  distance < (nearest?.distance ?? .infinity)
            else { continue }
            // Straight up from where the line of sight entered, onto the top.
            var local = localOrigin + distance * localDirection
            local.x = min(max(local.x, -half.x), half.x)
            local.z = min(max(local.z, -half.z), half.z)
            local.y = half.y
            let point = centre + Self.rotate(local, by: object.rotation)
            nearest = (distance, SurfacePoint(point: point, objectID: object.id))
        }

        if abs(direction.y) > 1e-6 {
            let distance = -origin.y / direction.y
            if distance > 0, distance < (nearest?.distance ?? .infinity) {
                nearest = (distance, SurfacePoint(point: origin + distance * direction, objectID: nil))
            }
        }

        return nearest?.surface
    }
}
