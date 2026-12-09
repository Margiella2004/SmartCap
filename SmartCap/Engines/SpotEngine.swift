import Foundation

/// Where the bottle should live, and why. The AR ghost, the editor's ghost,
/// the skip-path room suggestion and Home's "Your spot" all read this.
struct SpotSuggestion: Equatable, Sendable {
    enum Reason: Equatable, Sendable {
        case rightBeforeDose
        case rightAfterDose
        case awayFromHeatAndSteam
        case seenEvery(DoseTimeOfDay)
        case distance(String)

        var text: String {
            switch self {
            case .rightBeforeDose: "You're here right before your dose"
            case .rightAfterDose: "You're here right after your dose"
            case .awayFromHeatAndSteam: "Away from heat and steam"
            case .seenEvery(let time): "You'll see it every \(time.noun)"
            case .distance(let note): note
            }
        }
    }

    var objectId: String
    var roomId: String
    /// Whose place decided it.
    var spotAnchorActivityId: UUID?
    /// From the schedule; may differ from the spot anchor.
    var timeAnchorActivityId: UUID?
    /// "This is a few steps from your coffee spot"
    var distanceNote: String?
    /// The "Why here" lines, at most three.
    var reasons: [Reason]
    /// Up to two more surfaces, in the same walk order.
    var runnersUp: [String]
    /// Why the stop nearest the dose was passed over, when it was.
    var skipNote: String?
    /// True when this is the person's saved spot, not a new suggestion.
    var isSaved = false
    /// True when every candidate was flagged and this is only the least bad.
    var isCompromise = false
}

/// The room's usual surface for an activity, used when nothing is pinned.
enum SpotDefaults {
    private enum Surface {
        case table, nightstand, dresser, sideTable, vanity, entry, any
    }

    private static func surface(for activity: String) -> Surface {
        switch activity.lowercased() {
        case "coffee", "breakfast", "dinner": .table
        case "wake up", "go to bed", "read": .nightstand
        case "get dressed": .dresser
        case "wind down": .sideTable
        case "brush teeth", "wash up", "shower": .vanity
        case "leave for class/work": .entry
        default: .any
        }
    }

    /// The default surface for an activity in its room, or `nil` when the room
    /// has nowhere a bottle could sit. The result may be flagged.
    static func object(for activity: RoutineEntry, in space: SpaceModel) -> SpaceObject? {
        let room = space.objects(in: activity.roomId).filter(\.isBottleSafe)
        func named(_ word: String, in objects: [SpaceObject]) -> SpaceObject? {
            objects.first { $0.displayName.localizedCaseInsensitiveContains(word) }
        }
        let firstTop = room.first { $0.flags.isEmpty } ?? room.first
        let table = room.first { $0.kind == .table && $0.flags.isEmpty } ?? room.first { $0.kind == .table }

        switch surface(for: activity.name) {
        case .table:
            // A dorm's desk is a table; a kitchenette may only have a counter.
            return table ?? firstTop
        case .nightstand:
            return named("nightstand", in: room) ?? firstTop
        case .dresser:
            return named("dresser", in: room) ?? firstTop
        case .sideTable:
            return named("side table", in: room) ?? table ?? firstTop
        case .vanity:
            return named("vanity", in: room) ?? firstTop
        case .entry:
            // An entryway table if there is one, otherwise the dresser.
            let safe = space.objects.filter(\.isBottleSafe)
            return named("entry", in: safe) ?? named("dresser", in: safe) ?? firstTop
        case .any:
            return firstTop
        }
    }
}

enum SpotEngine {
    /// How far from a pin a surface can be and still count as "right there", in metres.
    static let pinReach = 1.0

    /// Rule 1: the activities, walking outward from the dose and preferring
    /// before: one before, one after, two before, two after…
    static func walk(_ routine: [RoutineEntry]) -> [RoutineEntry] {
        guard let dose = routine.firstIndex(where: { $0.isDose }) else { return [] }
        var result: [RoutineEntry] = []
        var step = 1
        while dose - step >= 0 || dose + step < routine.count {
            if dose - step >= 0 { result.append(routine[dose - step]) }
            if dose + step < routine.count { result.append(routine[dose + step]) }
            step += 1
        }
        return result.filter { !$0.isDose }
    }

    /// How many routine steps an activity is from the dose: 1 for a neighbour.
    static func routineDistance(of activityId: UUID, in routine: [RoutineEntry]) -> Int? {
        guard let dose = routine.firstIndex(where: { $0.isDose }),
              let index = routine.firstIndex(where: { $0.id == activityId }) else { return nil }
        return abs(index - dose)
    }

    private struct Found {
        var object: SpaceObject
        var distanceNote: String?
    }

    /// Rule 2: a candidate activity's surface. It may be flagged.
    private static func surface(for activity: RoutineEntry, pins: [ActivityPin], space: SpaceModel) -> Found? {
        let pin = pins.last { $0.activityId == activity.id }
        guard let pin, let pinned = space.object(pin.objectId) else {
            // Not pinned: the room's default surface for this activity.
            return SpotDefaults.object(for: activity, in: space).map { Found(object: $0) }
        }
        // In this build the pin's matched object is the surface, when a bottle can sit on it.
        if pinned.isBottleSafe { return Found(object: pinned) }

        // Pinned to something a bottle can't sit on: the nearest surface in the room.
        let room = space.objects(in: pinned.roomId)
            .filter(\.isBottleSafe)
            .map { (object: $0, distance: distance(pinned, $0)) }
            .sorted { a, b in
                // Rule 5: visible tops before cabinets, then the nearest.
                let aTop = isVisibleTop(a.object), bTop = isVisibleTop(b.object)
                if abs(a.distance - b.distance) < 0.01, aTop != bTop { return aTop }
                return a.distance < b.distance
            }
        guard let nearest = room.first else { return nil }
        if nearest.distance <= pinReach { return Found(object: nearest.object) }
        return Found(
            object: nearest.object,
            distanceNote: "This is a few steps from your \(activity.name.lowercased()) spot"
        )
    }

    /// Rule 5's hook. Every bottle-safe surface in the premade spaces is a top.
    private static func isVisibleTop(_ object: SpaceObject) -> Bool {
        object.kind == .table || object.kind == .storage
    }

    /// Between two objects' centres on the floor plan, in metres.
    private static func distance(_ a: SpaceObject, _ b: SpaceObject) -> Double {
        let dx = a.position.x - b.position.x
        let dz = a.position.z - b.position.z
        return (dx * dx + dz * dz).squareRoot()
    }

    /// The spot to suggest, or the saved one while it is still valid.
    ///
    /// Clock times play no part: changing when coffee happens moves the
    /// reminder, never the bottle.
    static func suggestSpot(
        routine: [RoutineEntry],
        pins: [ActivityPin] = [],
        space: SpaceModel,
        saved: BottleSpot? = nil,
        timeOfDay: DoseTimeOfDay = .morning
    ) -> SpotSuggestion? {
        let timeAnchor = ScheduleEngine.timeAnchor(routine)

        // Rule 8: a saved spot wins while its surface still exists and can hold a bottle.
        if let saved, let object = space.object(saved.objectId), object.isBottleSafe {
            return SpotSuggestion(
                objectId: object.id, roomId: object.roomId,
                spotAnchorActivityId: saved.spotAnchorActivityId,
                timeAnchorActivityId: timeAnchor?.activityId,
                distanceNote: nil,
                reasons: reasons(
                    anchorId: saved.spotAnchorActivityId, timeAnchor: timeAnchor,
                    skipped: false, distanceNote: nil, timeOfDay: timeOfDay
                ),
                runnersUp: [], skipNote: nil, isSaved: true
            )
        }

        var valid: [(activity: RoutineEntry, found: Found)] = []
        var flagged: [(activity: RoutineEntry, object: SpaceObject)] = []
        var skipNote: String?

        for activity in walk(routine) {
            // Rule 4: a room with nowhere to put a bottle is passed over.
            guard let found = surface(for: activity, pins: pins, space: space) else { continue }
            // Rule 3: flagged surfaces are passed over.
            if let flag = found.object.flags.first(where: { $0 == .humid }) ?? found.object.flags.first {
                flagged.append((activity, found.object))
                if valid.isEmpty, skipNote == nil {
                    skipNote = flag == .humid
                        ? "Bathrooms get steamy, so we picked the next stop in your routine"
                        : "That's close to the stove's heat, so we picked the next stop"
                }
                continue
            }
            if !valid.contains(where: { $0.found.object.id == found.object.id }) {
                valid.append((activity, found))
            }
        }

        if let best = valid.first {
            return SpotSuggestion(
                objectId: best.found.object.id, roomId: best.found.object.roomId,
                spotAnchorActivityId: best.activity.id,
                timeAnchorActivityId: timeAnchor?.activityId,
                distanceNote: best.found.distanceNote,
                reasons: reasons(
                    anchorId: best.activity.id, timeAnchor: timeAnchor,
                    skipped: skipNote != nil, distanceNote: best.found.distanceNote, timeOfDay: timeOfDay
                ),
                // Rule 6.
                runnersUp: valid.dropFirst().prefix(2).map(\.found.object.id),
                skipNote: skipNote
            )
        }

        // Every candidate was flagged: the least-bad surface in the time anchor's room.
        let anchorRoom = routine.first { $0.id == timeAnchor?.activityId }?.roomId
        let fallback = flagged.first { $0.object.roomId == anchorRoom } ?? flagged.first
        guard let fallback else { return nil }
        return SpotSuggestion(
            objectId: fallback.object.id, roomId: fallback.object.roomId,
            spotAnchorActivityId: fallback.activity.id,
            timeAnchorActivityId: timeAnchor?.activityId,
            distanceNote: nil,
            reasons: reasons(
                anchorId: fallback.activity.id, timeAnchor: timeAnchor,
                skipped: false, distanceNote: nil, timeOfDay: timeOfDay
            ),
            runnersUp: [],
            skipNote: "We couldn't find a dry, cool spot. Here's the closest.",
            isCompromise: true
        )
    }

    /// At most three, in the brief's priority.
    private static func reasons(
        anchorId: UUID?,
        timeAnchor: (activityId: UUID, relation: ScheduleAnchor.Relation)?,
        skipped: Bool,
        distanceNote: String?,
        timeOfDay: DoseTimeOfDay
    ) -> [SpotSuggestion.Reason] {
        var reasons: [SpotSuggestion.Reason] = []
        if let timeAnchor, anchorId == timeAnchor.activityId {
            reasons.append(timeAnchor.relation == .before ? .rightBeforeDose : .rightAfterDose)
        }
        if skipped { reasons.append(.awayFromHeatAndSteam) }
        reasons.append(.seenEvery(timeOfDay))
        if let distanceNote { reasons.append(.distance(distanceNote)) }
        return Array(reasons.prefix(3))
    }

    /// Both anchors, for copy that has to name each: "On your nightstand,
    /// right after you brush your teeth."
    static func anchors(
        routine: [RoutineEntry], pins: [ActivityPin], space: SpaceModel, saved: BottleSpot? = nil
    ) -> RoutineAnchors? {
        guard let time = ScheduleEngine.timeAnchor(routine) else { return nil }
        let spot = suggestSpot(routine: routine, pins: pins, space: space, saved: saved)
        return RoutineAnchors(
            timeAnchorId: time.activityId, relation: time.relation,
            spotAnchorId: spot?.spotAnchorActivityId
        )
    }
}
