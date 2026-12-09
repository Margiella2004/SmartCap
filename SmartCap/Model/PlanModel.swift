import Foundation

// The master brief's data model (Part 8.6). Everything the person tells us
// lives in one routine with one dose in it; the schedule, the pins and the
// bottle's spot all hang off that routine.

/// One row of the routine: an activity in a room, or the dose itself.
/// Its order is its position in the routine array.
///
/// The brief calls this `RoutineItem`. The earlier onboarding still owns that
/// name; this replaces it when the new onboarding lands (milestone 3).
struct RoutineEntry: Codable, Hashable, Sendable, Identifiable {
    enum Kind: String, Codable, Sendable {
        case activity, dose
    }

    var id: UUID
    var kind: Kind
    var name: String
    /// A room id in the `SpaceModel`. Empty for the dose.
    var roomId: String
    /// An SF Symbol name.
    var icon: String

    var isDose: Bool { kind == .dose }

    static func activity(_ name: String, in roomId: String, icon: String? = nil, id: UUID = UUID()) -> RoutineEntry {
        RoutineEntry(id: id, kind: .activity, name: name, roomId: roomId, icon: icon ?? ActivityIcon.symbol(for: name))
    }

    static func dose(id: UUID = UUID()) -> RoutineEntry {
        RoutineEntry(id: id, kind: .dose, name: "Your dose", roomId: "", icon: "pills")
    }
}

enum ActivityIcon {
    /// A monochrome SF Symbol for a preset, or a neutral dot for anything else.
    static func symbol(for name: String) -> String {
        switch name.lowercased() {
        case "wake up": "sun.horizon"
        case "brush teeth": "mouth"
        case "shower": "shower"
        case "coffee": "cup.and.saucer"
        case "breakfast", "dinner": "fork.knife"
        case "get dressed": "tshirt"
        case "leave for class/work": "door.left.hand.open"
        case "wash up": "drop"
        case "wind down": "sofa"
        case "read": "book"
        case "go to bed": "bed.double"
        default: "circle.dashed"
        }
    }
}

/// Both anchors, computed from the routine, the pins and the space. Not stored.
struct RoutineAnchors: Equatable, Sendable {
    /// The activity next to the dose: answers "when?".
    var timeAnchorId: UUID
    var relation: ScheduleAnchor.Relation
    /// The first activity, walking outward, with a safe surface: answers "where?".
    var spotAnchorId: UUID?
}

/// An activity pinned to a piece of furniture, in AR or by default.
struct ActivityPin: Codable, Equatable, Sendable, Identifiable {
    enum Source: String, Codable, Sendable {
        case ar, arAutoAccepted, editor, `default`
    }

    var id: UUID = UUID()
    var activityId: UUID
    var roomId: String
    /// The `SpaceModel` object the pin was matched to. It needn't be bottle-safe:
    /// someone can have coffee on the sofa.
    var objectId: String
    /// The AR anchor's transform, column by column (16 values), when there is one.
    var arTransform: [Float]?
    var source: Source = .ar
    /// True after morning ⇄ night, until the person confirms or re-places it.
    var stale = false
    var createdAt = Date()
}

/// Where the bottle lives, once the person has kept or chosen a spot.
struct BottleSpot: Codable, Equatable, Sendable {
    enum Source: String, Codable, Sendable {
        case arGhostAccepted, arMoved, editorGhost, editorDragged, roomSuggestion
    }

    enum Status: String, Codable, Sendable {
        case confirmed, unconfirmed
    }

    var objectId: String
    var roomId: String
    var source: Source
    var spotAnchorActivityId: UUID?
    /// The person kept a surface flagged for heat or steam.
    var flaggedOverride = false
    /// "It's there": the bottle has actually been put on the spot.
    var placedPhysically = false
    var status: Status = .confirmed
    var savedAt = Date()
}

enum SpaceType: Codable, Equatable, Sendable {
    case dorm, apartment, house
    case other(String?)
}

/// Everything `RoutineCoordinator` recomputes from. Persisted as one file.
struct Plan: Codable, Equatable, Sendable {
    var timeOfDay: DoseTimeOfDay = .morning
    var routine: [RoutineEntry] = []
    var scheduleAnchor: ScheduleAnchor?
    var reminder = ReminderSettings()
    var pins: [ActivityPin] = []
    var bottleSpot: BottleSpot?

    var dosePosition: Int? { routine.firstIndex { $0.isDose } }

    func entry(_ id: UUID?) -> RoutineEntry? {
        guard let id else { return nil }
        return routine.first { $0.id == id }
    }
}

extension Plan {
    /// The default test story (Part 1.5): coffee at 8:00, the bottle on the
    /// kitchen table. Room and object ids are the premade apartment's.
    static func seed(askedAt: Date = Date()) -> Plan {
        let wake = RoutineEntry.activity("Wake up", in: "bedroom")
        let teeth = RoutineEntry.activity("Brush teeth", in: "bathroom")
        let coffee = RoutineEntry.activity("Coffee", in: "kitchen")
        let breakfast = RoutineEntry.activity("Breakfast", in: "kitchen")
        return Plan(
            timeOfDay: .morning,
            routine: [wake, teeth, coffee, .dose(), breakfast],
            scheduleAnchor: ScheduleAnchor(
                activityId: coffee.id, relation: .before, usualTime: ClockTime(8), askedAt: askedAt
            ),
            pins: [
                ActivityPin(activityId: wake.id, roomId: "bedroom", objectId: "nightstand"),
                ActivityPin(activityId: teeth.id, roomId: "bathroom", objectId: "vanity"),
                ActivityPin(activityId: coffee.id, roomId: "kitchen", objectId: "kitchenTable"),
                ActivityPin(activityId: breakfast.id, roomId: "kitchen", objectId: "kitchenTable"),
            ],
            bottleSpot: BottleSpot(
                objectId: "kitchenTable", roomId: "kitchen", source: .arGhostAccepted,
                spotAnchorActivityId: coffee.id, placedPhysically: true
            )
        )
    }
}

extension RoutineItem {
    /// The earlier onboarding's routine row, as the new model sees it. The
    /// premade apartment's room ids are the `RoomKind` raw values.
    var entry: RoutineEntry {
        isDose ? .dose(id: id) : .activity(name, in: room.rawValue, id: id)
    }
}
