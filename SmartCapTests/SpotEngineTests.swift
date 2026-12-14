import Foundation
import Testing
@testable import SmartCap

/// The suggested-spot rules in Part 7, section 4. Tests 1–10 are the brief's
/// test cases, in order.
@Suite("SpotEngine")
struct SpotEngineTests {
    let apartment = SpaceModel.premade

    func pin(_ activity: RoutineEntry, to objectId: String) -> ActivityPin {
        ActivityPin(activityId: activity.id, roomId: activity.roomId, objectId: objectId)
    }

    func object(
        _ id: String, _ kind: ObjectKind, in room: String, at x: Double, _ z: Double = 0,
        safe: Bool = false, flags: Set<SurfaceFlag> = []
    ) -> SpaceObject {
        SpaceObject(
            id: id, roomId: room, kind: kind, displayName: id,
            position: ObjectPosition(x: x, z: z), size: ObjectSize(w: 0.5, d: 0.5, h: 0.8),
            isBottleSafe: safe, flags: flags
        )
    }

    func room(_ id: String) -> Room {
        Room(id: id, name: id, kind: .other, floor: [], walls: [])
    }

    @Test("1. Seed apartment, coffee pinned to the kitchen table")
    func seed() throws {
        let plan = Plan.seed()
        let spot = try #require(SpotEngine.suggestSpot(routine: plan.routine, pins: plan.pins, space: apartment))
        #expect(spot.objectId == "kitchenTable")
        #expect(spot.roomId == "kitchen")
        #expect(spot.reasons.first == .rightBeforeDose)
        #expect(spot.reasons.first?.text == "You're here right before your dose")
        #expect(spot.reasons.contains(.seenEvery(.morning)))
        #expect(spot.spotAnchorActivityId == plan.scheduleAnchor?.activityId)
        #expect(spot.timeAnchorActivityId == plan.scheduleAnchor?.activityId)
        #expect(spot.skipNote == nil)
        // The walk goes on to breakfast (same table), teeth (steamy) and waking up.
        #expect(spot.runnersUp == ["nightstand"])
    }

    @Test("2. Dose after brushing teeth: the vanity is skipped for the next stop")
    func bathroomAnchorIsSkipped() throws {
        let dinner = RoutineEntry.activity("Dinner", in: "kitchen")
        let wind = RoutineEntry.activity("Wind down", in: "livingRoom")
        let teeth = RoutineEntry.activity("Brush teeth", in: "bathroom")
        let bed = RoutineEntry.activity("Go to bed", in: "bedroom")
        let routine = [dinner, wind, teeth, .dose(), bed]
        let spot = try #require(SpotEngine.suggestSpot(
            routine: routine, pins: [pin(teeth, to: "vanity")], space: apartment, timeOfDay: .night
        ))
        #expect(spot.objectId == "nightstand")
        #expect(spot.spotAnchorActivityId == bed.id)
        #expect(spot.timeAnchorActivityId == teeth.id)
        #expect(spot.skipNote == "Bathrooms get steamy, so we picked the next stop in your routine")
        #expect(spot.reasons == [.awayFromHeatAndSteam, .seenEvery(.night)])
        #expect(spot.runnersUp == ["sideTable", "kitchenTable"])

        let anchors = try #require(SpotEngine.anchors(routine: routine, pins: [pin(teeth, to: "vanity")], space: apartment))
        #expect(anchors.timeAnchorId == teeth.id)
        #expect(anchors.spotAnchorId == bed.id)
        #expect(anchors.relation == .before)
    }

    @Test("3. Coffee pinned to the counter by the stove: skipped for heat")
    func heatIsSkipped() throws {
        var plan = Plan.seed()
        let coffee = try #require(plan.routine.first { $0.name == "Coffee" })
        let breakfast = try #require(plan.routine.first { $0.name == "Breakfast" })
        plan.pins = [pin(coffee, to: "stoveCounter")]
        let spot = try #require(SpotEngine.suggestSpot(routine: plan.routine, pins: plan.pins, space: apartment))
        #expect(spot.objectId == "kitchenTable")
        #expect(spot.spotAnchorActivityId == breakfast.id)
        #expect(spot.skipNote == "That's close to the stove's heat, so we picked the next stop")
        #expect(spot.reasons.contains(.awayFromHeatAndSteam))
        #expect(!spot.reasons.contains(.rightBeforeDose))
    }

    @Test("4. Dose first, then wake up: the nightstand, right after the dose")
    func doseFirst() throws {
        let wake = RoutineEntry.activity("Wake up", in: "bedroom")
        let routine = [.dose(), wake, RoutineEntry.activity("Coffee", in: "kitchen")]
        let spot = try #require(SpotEngine.suggestSpot(routine: routine, space: apartment))
        #expect(spot.objectId == "nightstand")
        #expect(spot.reasons.first == .rightAfterDose)
        #expect(spot.reasons.first?.text == "You're here right after your dose")
        #expect(spot.runnersUp == ["kitchenTable"])
    }

    @Test("5. Coffee pinned 2.4 m from any surface: the nearest one, with a distance note")
    func farPin() throws {
        let coffee = RoutineEntry.activity("Coffee", in: "kitchen")
        let routine = [coffee, RoutineEntry.dose()]
        let far = SpaceModel(rooms: [room("kitchen")], objects: [
            object("sofa", .sofa, in: "kitchen", at: 0),
            object("shelf", .storage, in: "kitchen", at: 3.1, safe: true),
            object("table", .table, in: "kitchen", at: 2.4, safe: true),
        ])
        let spot = try #require(SpotEngine.suggestSpot(routine: routine, pins: [pin(coffee, to: "sofa")], space: far))
        #expect(spot.objectId == "table")
        #expect(spot.distanceNote == "This is a few steps from your coffee spot")
        #expect(spot.reasons.contains(.distance("This is a few steps from your coffee spot")))

        // Within a metre there is no note.
        let near = SpaceModel(rooms: [room("kitchen")], objects: [
            object("sofa", .sofa, in: "kitchen", at: 0),
            object("table", .table, in: "kitchen", at: 0.8, safe: true),
        ])
        let close = try #require(SpotEngine.suggestSpot(routine: routine, pins: [pin(coffee, to: "sofa")], space: near))
        #expect(close.objectId == "table")
        #expect(close.distanceNote == nil)
    }

    @Test("6. No pins at all: each activity's default surface, down to the room")
    func noPins() throws {
        let plan = Plan.seed()
        let spot = try #require(SpotEngine.suggestSpot(routine: plan.routine, space: apartment))
        #expect(spot.objectId == "kitchenTable")
        #expect(spot.roomId == "kitchen")
        #expect(spot.reasons.first == .rightBeforeDose)

        // The defaults table, against the apartment.
        func surface(_ name: String, in room: String) -> String? {
            SpotDefaults.object(for: .activity(name, in: room), in: apartment)?.id
        }
        #expect(surface("Wake up", in: "bedroom") == "nightstand")
        #expect(surface("Get dressed", in: "bedroom") == "dresser")
        #expect(surface("Wind down", in: "livingRoom") == "sideTable")
        #expect(surface("Brush teeth", in: "bathroom") == "vanity")
        #expect(surface("Leave for class/work", in: "entryway") == "entryTable")
        #expect(surface("Stretch", in: "livingRoom") == "sideTable")
    }

    @Test("7. Every candidate flagged: the least bad, with a note")
    func everythingFlagged() throws {
        let teeth = RoutineEntry.activity("Brush teeth", in: "bathroom")
        let routine = [teeth, .dose(), RoutineEntry.activity("Shower", in: "bathroom")]
        let spot = try #require(SpotEngine.suggestSpot(routine: routine, space: apartment))
        #expect(spot.objectId == "vanity")
        #expect(spot.isCompromise)
        #expect(spot.skipNote == "We couldn't find a dry, cool spot. Here's the closest.")
        #expect(spot.spotAnchorActivityId == teeth.id)
    }

    @Test("8. A dorm with no kitchen: coffee defaults to the desk")
    func dormCoffee() throws {
        let dorm = SpaceModel(rooms: [room("dormRoom")], objects: [
            object("bed", .bed, in: "dormRoom", at: 0),
            object("wardrobe", .storage, in: "dormRoom", at: 1),
            object("nightstand", .storage, in: "dormRoom", at: 2, safe: true),
            object("desk", .table, in: "dormRoom", at: 3, safe: true),
        ])
        let routine = [
            RoutineEntry.activity("Wake up", in: "dormRoom"),
            RoutineEntry.activity("Coffee", in: "dormRoom"),
            .dose(),
        ]
        let spot = try #require(SpotEngine.suggestSpot(routine: routine, space: dorm))
        #expect(spot.objectId == "desk")
        #expect(spot.runnersUp == ["nightstand"])
    }

    @Test("9. Changing the anchor time only: the same spot")
    func clockTimeNeverMovesTheBottle() {
        var plan = Plan.seed()
        plan.bottleSpot = nil
        let before = SpotEngine.suggestSpot(routine: plan.routine, pins: plan.pins, space: apartment)
        plan.scheduleAnchor?.usualTime = ClockTime(9)
        plan.scheduleAnchor?.weekendTime = ClockTime(11)
        let after = SpotEngine.suggestSpot(routine: plan.routine, pins: plan.pins, space: apartment)
        #expect(before == after)
        #expect(after?.objectId == "kitchenTable")
    }

    @Test("10. A saved spot is returned unchanged, unless it is no longer valid")
    func savedSpotWins() throws {
        let plan = Plan.seed()
        let saved = BottleSpot(
            objectId: "dresser", roomId: "bedroom", source: .editorDragged, spotAnchorActivityId: nil
        )
        let kept = try #require(SpotEngine.suggestSpot(
            routine: plan.routine, pins: plan.pins, space: apartment, saved: saved
        ))
        #expect(kept.objectId == "dresser")
        #expect(kept.isSaved)

        // The dresser is removed from the model: the suggestion is computed again.
        var changed = apartment
        changed.objects.removeAll { $0.id == "dresser" }
        let fresh = try #require(SpotEngine.suggestSpot(
            routine: plan.routine, pins: plan.pins, space: changed, saved: saved
        ))
        #expect(fresh.objectId == "kitchenTable")
        #expect(!fresh.isSaved)

        // Or re-categorised as something a bottle can't sit on.
        var recategorised = apartment
        let index = try #require(recategorised.objects.firstIndex { $0.id == "dresser" })
        recategorised.objects[index].isBottleSafe = false
        #expect(SpotEngine.suggestSpot(
            routine: plan.routine, pins: plan.pins, space: recategorised, saved: saved
        )?.objectId == "kitchenTable")
    }

    @Test("The walk goes outward from the dose, before first")
    func walkOrder() {
        let names = ["A", "B", "C"].map { RoutineEntry.activity($0, in: "kitchen") }
        let after = ["D", "E"].map { RoutineEntry.activity($0, in: "kitchen") }
        let routine = names + [.dose()] + after
        #expect(SpotEngine.walk(routine).map(\.name) == ["C", "D", "B", "E", "A"])
        #expect(SpotEngine.routineDistance(of: names[1].id, in: routine) == 2)
        #expect(SpotEngine.walk(names).isEmpty)
    }

    @Test("A room with nowhere to put a bottle is passed over")
    func roomWithNoSurface() throws {
        let space = SpaceModel(rooms: [room("den"), room("hall")], objects: [
            object("sofa", .sofa, in: "den", at: 0),
            object("console", .storage, in: "hall", at: 0, safe: true),
        ])
        let routine = [
            RoutineEntry.activity("Leave", in: "hall"),
            RoutineEntry.activity("Stretch", in: "den"),
            .dose(),
        ]
        let spot = try #require(SpotEngine.suggestSpot(routine: routine, space: space))
        #expect(spot.objectId == "console")
        #expect(SpotEngine.suggestSpot(routine: [routine[1], .dose()], space: space) == nil)
    }
}
