import Foundation
import simd

/// A scanned (or premade) home. Units are metres; x runs east, z runs south, y is up.
/// A real RoomPlan scan would be mapped onto this same shape.
struct SpaceModel: Codable, Hashable, Sendable {
    var rooms: [Room]
    var objects: [SpaceObject]

    static let empty = SpaceModel(rooms: [], objects: [])

    func room(_ id: String) -> Room? { rooms.first { $0.id == id } }
    func object(_ id: String) -> SpaceObject? { objects.first { $0.id == id } }
    func objects(in roomID: String) -> [SpaceObject] { objects.filter { $0.roomId == roomID } }
}

struct FloorPoint: Codable, Hashable, Sendable {
    var x: Double
    var z: Double
}

/// A straight run of wall. Doorways are the gaps between segments.
struct WallSegment: Codable, Hashable, Sendable {
    var from: FloorPoint
    var to: FloorPoint
}

struct Room: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var name: String
    var kind: RoomKind
    var floor: [FloorPoint]
    var walls: [WallSegment]

    var centre: FloorPoint {
        guard !floor.isEmpty else { return FloorPoint(x: 0, z: 0) }
        let n = Double(floor.count)
        return FloorPoint(x: floor.map(\.x).reduce(0, +) / n, z: floor.map(\.z).reduce(0, +) / n)
    }
}

/// RoomPlan's object category names, so a real scan can map straight onto these.
enum ObjectKind: String, Codable, Sendable {
    case table, storage, bed, sofa, chair, sink, toilet, bathtub
    case stove, oven, refrigerator, dishwasher, television
}

enum SurfaceFlag: String, Codable, Sendable {
    case nearHeat, humid
}

struct ObjectPosition: Codable, Hashable, Sendable {
    /// Centre of the footprint on the floor.
    var x: Double
    var z: Double
    /// Height of the object's base above the floor.
    var y: Double = 0
}

struct ObjectSize: Codable, Hashable, Sendable {
    var w: Double
    var d: Double
    var h: Double
}

struct SpaceObject: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var roomId: String
    var kind: ObjectKind
    var displayName: String
    var position: ObjectPosition
    var size: ObjectSize
    /// Radians around the vertical axis.
    var rotation: Double = 0
    var isBottleSafe: Bool
    var flags: Set<SurfaceFlag> = []
}

extension SpaceObject {
    /// The middle of the top surface, where a bottle would sit.
    var topCentre: SIMD3<Double> {
        SIMD3(position.x, position.y + size.h, position.z)
    }

    /// "Kitchen table", for VoiceOver and labels.
    var titleName: String {
        displayName.prefix(1).uppercased() + displayName.dropFirst()
    }
}

/// Why a surface isn't a good home for pills. Information, never a block.
struct SurfaceWarning: Equatable, Sendable {
    /// "Steamy", for a list row.
    var label: String
    /// The line under the heading while the bottle is over the surface.
    var note: String
    /// The sentence that names the risk when the person confirms the spot.
    var risk: String
}

extension SpaceObject {
    var warning: SurfaceWarning? {
        if flags.contains(.humid) {
            return SurfaceWarning(
                label: "Gets steamy",
                note: "Bathrooms get steamy, which isn't good for pills. You can still keep it here.",
                risk: "Bathrooms get steamy, and humidity can damage pills over time."
            )
        }
        if flags.contains(.nearHeat) {
            return SurfaceWarning(
                label: "Close to heat",
                note: "This is close to the stove's heat, which isn't good for pills. You can still keep it here.",
                risk: "This is close to the stove, and heat can damage pills over time."
            )
        }
        return nil
    }
}
