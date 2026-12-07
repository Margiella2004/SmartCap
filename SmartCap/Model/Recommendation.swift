import Foundation

/// One activity seen from the dose: `offset` is -1 for the activity right before
/// the dose, +1 for right after, -2 for two before, and so on.
struct RoutineStop: Equatable, Sendable {
    var item: RoutineItem
    var offset: Int
}

/// Habit stacking: the bottle should be where you already are just before the dose.
/// This lists every activity closest-first, starting right before the dose, then
/// right after, then two before, two after, and so on.
func routineWalk(_ routine: [RoutineItem]) -> [RoutineStop] {
    let dose = routine.firstIndex { $0.isDose } ?? routine.count
    var stops: [RoutineStop] = []
    for distance in 1...max(routine.count, 1) {
        for offset in [-distance, distance] {
            let index = dose + offset
            if routine.indices.contains(index), !routine[index].isDose {
                stops.append(RoutineStop(item: routine[index], offset: offset))
            }
        }
    }
    return stops
}

/// "right before", "two steps after": where an activity sits relative to the dose.
func dosePositionPhrase(offset: Int) -> String {
    let side = offset < 0 ? "before" : "after"
    switch abs(offset) {
    case 0, 1: return "right \(side)"
    case 2: return "two steps \(side)"
    case 3: return "three steps \(side)"
    case 4: return "four steps \(side)"
    default: return "a few steps \(side)"
    }
}

// MARK: Room level (the skip-the-scan path)

struct RoomRecommendation: Equatable, Sendable {
    var room: RoomKind
    /// The activity that put the bottle in this room. `nil` when no activity has a usable room.
    var stop: RoutineStop?
    /// The closest activity was in the bathroom, so we moved on.
    var skippedBathroom: Bool

    func title() -> String {
        "Keep it in \(room.phrase)"
    }

    func message(for time: DoseTime) -> String {
        guard let stop else {
            return "Somewhere you'll see it every \(time.noun), away from heat and steam."
        }
        let place = "Near where you \(stop.item.verbPhrase), \(dosePositionPhrase(offset: stop.offset)) your dose."
        if skippedBathroom {
            return "\(place) Bathrooms get steamy, so we picked the next stop in your routine."
        }
        return "\(place) Somewhere you'll see it every \(time.noun)."
    }
}

/// The same reasoning as the exact-spot recommendation, with only rooms to go on:
/// take the room of the activity closest to the dose, skipping the bathroom
/// because steam isn't good for pills. `isUsable` lets the exact-spot path pass
/// over rooms that have nowhere suitable to put a bottle.
func recommendRoom(
    routine: [RoutineItem],
    where isUsable: (RoomKind) -> Bool = { _ in true }
) -> RoomRecommendation {
    var skippedBathroom = false
    for stop in routineWalk(routine) where stop.item.room != .other {
        if stop.item.room == .bathroom {
            skippedBathroom = true
            continue
        }
        guard isUsable(stop.item.room) else { continue }
        return RoomRecommendation(room: stop.item.room, stop: stop, skippedBathroom: skippedBathroom)
    }
    return RoomRecommendation(room: .kitchen, stop: nil, skippedBathroom: skippedBathroom)
}

// MARK: Surface level (after a scan)

/// One surface to keep the bottle on, and why.
struct SpotRecommendation: Equatable, Sendable {
    var object: SpaceObject
    var room: Room
    /// The activity that put the bottle in this room. `nil` when the routine didn't decide it.
    var stop: RoutineStop?
    /// The closest activity was in the bathroom, so we moved on.
    var skippedBathroom: Bool

    func title() -> String {
        "Keep it on the \(object.displayName)"
    }

    /// One sentence: why this surface, in terms of the routine.
    func reason(for time: DoseTime) -> String {
        let place = "in \(room.kind.possessivePhrase)"
        guard let stop else {
            return "It's \(place), away from heat and steam, where you'll see it every \(time.noun)."
        }
        let activity = "where you \(stop.item.verbPhrase), \(dosePositionPhrase(offset: stop.offset)) your dose"
        if skippedBathroom {
            return "Bathrooms get steamy, so it's \(place) instead, near \(activity)."
        }
        return "It's \(place), near \(activity)."
    }
}

extension SpaceModel {
    /// Surfaces a bottle can be recommended for: bottle-safe, with no heat or humidity warning.
    func recommendableObjects(in roomID: String) -> [SpaceObject] {
        objects(in: roomID).filter { $0.isBottleSafe && $0.flags.isEmpty }
    }
}

/// Picks one surface: the skip path's room recommendation decides the room, then
/// the best eligible surface in it is chosen. A surface with a heat or humidity
/// warning is never recommended. `nil` means the space has no eligible surface at all.
func recommendSpot(routine: [RoutineItem], space: SpaceModel, pins: [UUID: String] = [:]) -> SpotRecommendation? {
    func room(of kind: RoomKind) -> Room? {
        space.rooms.first { $0.kind == kind }
    }
    func hasSurface(_ kind: RoomKind) -> Bool {
        room(of: kind).map { !space.recommendableObjects(in: $0.id).isEmpty } ?? false
    }

    let suggestion = recommendRoom(routine: routine, where: hasSurface)

    if let room = room(of: suggestion.room) {
        let surfaces = space.recommendableObjects(in: room.id)
        // The surface the activity itself was put on wins, then a table, then whatever comes first.
        let pinned = suggestion.stop.flatMap { stop in surfaces.first { $0.id == pins[stop.item.id] } }
        if let object = pinned ?? surfaces.first(where: { $0.kind == .table }) ?? surfaces.first {
            return SpotRecommendation(
                object: object, room: room, stop: suggestion.stop, skippedBathroom: suggestion.skippedBathroom
            )
        }
    }

    // The routine didn't lead anywhere usable: fall back to any safe surface outside the bathroom.
    for room in space.rooms where room.kind != .bathroom {
        if let object = space.recommendableObjects(in: room.id).first {
            return SpotRecommendation(
                object: object, room: room, stop: nil, skippedBathroom: suggestion.skippedBathroom
            )
        }
    }
    return nil
}

/// The best spot, followed by every other surface that is free of heat and
/// humidity warnings. The others are ordered by how close their room's activity
/// is to the dose; rooms the routine never visits come last.
func recommendSpots(routine: [RoutineItem], space: SpaceModel, pins: [UUID: String] = [:]) -> [SpotRecommendation] {
    guard let best = recommendSpot(routine: routine, space: space, pins: pins) else { return [] }
    var spots = [best]
    let walk = routineWalk(routine)

    var rooms: [Room] = []
    for kind in walk.map(\.item.room) + space.rooms.map(\.kind) {
        if let room = space.rooms.first(where: { $0.kind == kind }), !rooms.contains(room) {
            rooms.append(room)
        }
    }
    for room in rooms {
        let stop = walk.first { $0.item.room == room.kind }
        for object in space.recommendableObjects(in: room.id) where object.id != best.object.id {
            spots.append(SpotRecommendation(object: object, room: room, stop: stop, skippedBathroom: false))
        }
    }
    return spots
}

extension SpotRecommendation {
    /// A list row's second line: "Kitchen · where you have coffee".
    var summary: String {
        guard let stop else { return room.name }
        return "\(room.name) · where you \(stop.item.verbPhrase)"
    }
}
