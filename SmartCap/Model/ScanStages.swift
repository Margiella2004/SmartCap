import Foundation

/// What follows a room's scan script (Part 6): confirm the room, pin the
/// routine in AR, and, in the spot anchor's room, place the dose.
enum ScanStage: Equatable, Sendable {
    case scanning
    case confirm(RoomKind)      // H3b
    case arRoutine(RoomKind)    // H3c
    case arDose(RoomKind)       // H3e

    var room: RoomKind? {
        switch self {
        case .scanning: nil
        case .confirm(let room), .arRoutine(let room), .arDose(let room): room
        }
    }

    var isAR: Bool {
        switch self {
        case .arRoutine, .arDose: true
        default: false
        }
    }
}

/// The debug toggle for the furniture strip (H3c-2).
enum FurnitureQuestion: String, CaseIterable, Identifiable, Sendable {
    case always, autoAccept, never
    var id: String { rawValue }
    var label: String {
        switch self {
        case .always: "Always ask"
        case .autoAccept: "Auto-accept"
        case .never: "Never ask"
        }
    }
}

/// "This is the…": matching an AR pin to one object of the premade model.
struct FurnitureStrip: Equatable, Sendable {
    /// `nil` when the strip is for the bottle, not an activity.
    var activityId: UUID?
    var options: [String]
    var selected: String
    /// The default stands by itself after a moment, unless the person chooses.
    var autoAccepts: Bool
    var touched = false
}

struct ARPlacementState: Equatable, Sendable {
    enum Dose: String, Sendable {
        case intro      // "One more thing"
        case ghost      // "Your dose goes here?"
        case moving     // following the reticle
        case dropped    // set down somewhere new, strip showing
        case kept       // solid: "Your bottle's spot"
        case prompt     // "Put your bottle here now?"
    }

    var roomId = ""
    /// This room's activities, in routine order.
    var activityIds: [UUID] = []
    var index = 0
    var placed: [UUID] = []
    var strip: FurnitureStrip?
    /// The reticle is on a detected surface.
    var surfaceFound = false
    /// The surface under the reticle is at table or counter height.
    var surfaceIsTableHeight = true
    var dose: Dose?
    /// The object the bottle is on, or would be.
    var doseObjectId: String?
    var doseMoved = false
    var ghostShownAt: Date?
    /// Bumped to make the scene drop a pin, show the ghost, and so on.
    var pinTick = 0

    var currentActivityId: UUID? {
        activityIds.indices.contains(index) ? activityIds[index] : nil
    }

    var isRoomDone: Bool { !activityIds.isEmpty && activityIds.allSatisfy(placed.contains) }
}
