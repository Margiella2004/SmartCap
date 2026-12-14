import Foundation

extension SpaceModel {
    /// The one apartment every fake scan produces: an open plan of about 9 × 6 metres.
    ///
    ///     +-----------+----------------+
    ///     |  Bedroom  |    Kitchen     |
    ///     |           |                |
    ///     +-------+   +  (open plan)   +
    ///     | Bath  |      Living room   |
    ///     +-------+--------------------+
    ///
    /// x runs east, z runs south. Edit the numbers here to move things around.
    static let premade = SpaceModel(rooms: premadeRooms, objects: premadeObjects)

    private static func point(_ x: Double, _ z: Double) -> FloorPoint {
        FloorPoint(x: x, z: z)
    }

    private static func wall(_ x1: Double, _ z1: Double, _ x2: Double, _ z2: Double) -> WallSegment {
        WallSegment(from: point(x1, z1), to: point(x2, z2))
    }

    private static func rectangle(_ x1: Double, _ z1: Double, _ x2: Double, _ z2: Double) -> [FloorPoint] {
        [point(x1, z1), point(x2, z1), point(x2, z2), point(x1, z2)]
    }

    private static let premadeRooms: [Room] = [
        Room(
            id: RoomKind.bedroom.rawValue, name: "Bedroom", kind: .bedroom,
            floor: rectangle(0, 0, 3.8, 3.2),
            walls: [
                wall(0, 0, 3.8, 0),
                wall(0, 0, 0, 3.2),
                // Doorway to the kitchen between z 1.2 and 2.1.
                wall(3.8, 0, 3.8, 1.2), wall(3.8, 2.1, 3.8, 3.2),
                // Doorway to the bathroom between x 1.0 and 1.9; open to the living room past 2.6.
                wall(0, 3.2, 1.0, 3.2), wall(1.9, 3.2, 2.6, 3.2),
            ]
        ),
        Room(
            id: RoomKind.bathroom.rawValue, name: "Bathroom", kind: .bathroom,
            floor: rectangle(0, 3.2, 2.6, 6),
            walls: [
                wall(0, 3.2, 1.0, 3.2), wall(1.9, 3.2, 2.6, 3.2),
                wall(0, 3.2, 0, 6),
                wall(0, 6, 2.6, 6),
                // Doorway to the living room between z 4.2 and 5.1.
                wall(2.6, 3.2, 2.6, 4.2), wall(2.6, 5.1, 2.6, 6),
            ]
        ),
        Room(
            id: RoomKind.kitchen.rawValue, name: "Kitchen", kind: .kitchen,
            floor: rectangle(3.8, 0, 9, 3.2),
            walls: [
                wall(3.8, 0, 9, 0),
                wall(9, 0, 9, 3.2),
                wall(3.8, 0, 3.8, 1.2), wall(3.8, 2.1, 3.8, 3.2),
                // The south side is open to the living room.
            ]
        ),
        Room(
            id: RoomKind.livingRoom.rawValue, name: "Living room", kind: .livingRoom,
            floor: rectangle(2.6, 3.2, 9, 6),
            walls: [
                // Doorway to the entryway between z 4.1 and 5.0.
                wall(9, 3.2, 9, 4.1), wall(9, 5.0, 9, 6),
                wall(2.6, 6, 9, 6),
                wall(2.6, 3.2, 2.6, 4.2), wall(2.6, 5.1, 2.6, 6),
            ]
        ),
        Room(
            id: RoomKind.entryway.rawValue, name: "Entryway", kind: .entryway,
            floor: rectangle(9, 3.2, 10.6, 6),
            walls: [
                wall(9, 3.2, 10.6, 3.2),
                wall(10.6, 3.2, 10.6, 6),
                wall(9, 6, 10.6, 6),
                wall(9, 3.2, 9, 4.1), wall(9, 5.0, 9, 6),
            ]
        ),
    ]

    /// A house: the apartment, plus an office off the kitchen.
    static let premadeHouse: SpaceModel = {
        var house = premade
        house.rooms.append(Room(
            id: RoomKind.office.rawValue, name: "Office", kind: .office,
            floor: rectangle(9, 0, 12, 3.2),
            walls: [
                wall(9, 0, 12, 0),
                wall(12, 0, 12, 3.2),
                wall(10.6, 3.2, 12, 3.2),
                // Doorway from the kitchen between z 1.2 and 2.1.
                wall(9, 0, 9, 1.2), wall(9, 2.1, 9, 3.2),
            ]
        ))
        // The kitchen's east wall gains the same doorway.
        if let kitchen = house.rooms.firstIndex(where: { $0.id == RoomKind.kitchen.rawValue }) {
            house.rooms[kitchen].walls.removeAll { $0 == wall(9, 0, 9, 3.2) }
            house.rooms[kitchen].walls += [wall(9, 0, 9, 1.2), wall(9, 2.1, 9, 3.2)]
        }
        house.objects += [
            object("officeDesk", in: .office, .table, "desk", at: 11.4, 1.0, size: 0.7, 1.4, 0.75, bottleSafe: true),
            object("officeChair", in: .office, .chair, "chair", at: 10.6, 1.0, size: 0.5, 0.5, 0.45),
            object("bookshelf", in: .office, .storage, "bookshelf", at: 10.5, 2.95, size: 1.2, 0.35, 1.8),
        ]
        return house
    }()

    private static func object(
        _ id: String, in room: RoomKind, _ kind: ObjectKind, _ name: String,
        at x: Double, _ z: Double, size w: Double, _ d: Double, _ h: Double,
        bottleSafe: Bool = false, flags: Set<SurfaceFlag> = []
    ) -> SpaceObject {
        SpaceObject(
            id: id, roomId: room.rawValue, kind: kind, displayName: name,
            position: ObjectPosition(x: x, z: z), size: ObjectSize(w: w, d: d, h: h),
            isBottleSafe: bottleSafe, flags: flags
        )
    }

    private static let premadeObjects: [SpaceObject] = [
        // Bedroom
        object("bed", in: .bedroom, .bed, "bed", at: 1.7, 1.15, size: 1.6, 2.0, 0.5),
        object("nightstand", in: .bedroom, .storage, "nightstand", at: 0.45, 0.4, size: 0.5, 0.45, 0.55, bottleSafe: true),
        object("dresser", in: .bedroom, .storage, "dresser", at: 3.45, 0.62, size: 0.5, 1.0, 0.85, bottleSafe: true),

        // Bathroom
        object("vanity", in: .bathroom, .storage, "vanity", at: 0.32, 3.78, size: 0.5, 0.9, 0.85, bottleSafe: true, flags: [.humid]),
        object("bathSink", in: .bathroom, .sink, "sink", at: 2.3, 3.68, size: 0.45, 0.5, 0.85),
        object("toilet", in: .bathroom, .toilet, "toilet", at: 0.42, 4.78, size: 0.65, 0.4, 0.45),
        object("bathtub", in: .bathroom, .bathtub, "bathtub", at: 0.98, 5.55, size: 1.7, 0.75, 0.55),

        // Kitchen: a run along the north wall, and the table in the middle.
        object("refrigerator", in: .kitchen, .refrigerator, "refrigerator", at: 4.42, 0.42, size: 0.75, 0.7, 1.7),
        object("farCounter", in: .kitchen, .storage, "far counter", at: 5.42, 0.37, size: 1.1, 0.6, 0.9, bottleSafe: true),
        object("kitchenSink", in: .kitchen, .sink, "kitchen sink", at: 6.42, 0.37, size: 0.8, 0.6, 0.9),
        object("stoveCounter", in: .kitchen, .storage, "counter by the stove", at: 7.32, 0.37, size: 0.9, 0.6, 0.9, bottleSafe: true, flags: [.nearHeat]),
        object("stove", in: .kitchen, .stove, "stove", at: 8.17, 0.37, size: 0.7, 0.6, 0.9),
        object("kitchenTable", in: .kitchen, .table, "kitchen table", at: 6.4, 2.05, size: 1.4, 0.9, 0.75, bottleSafe: true),

        // Living room
        object("sofa", in: .livingRoom, .sofa, "sofa", at: 5.6, 5.4, size: 2.0, 0.9, 0.45),
        object("sideTable", in: .livingRoom, .table, "side table", at: 7.05, 5.5, size: 0.5, 0.5, 0.5, bottleSafe: true),
        object("tvUnit", in: .livingRoom, .storage, "TV unit", at: 5.6, 3.62, size: 1.6, 0.42, 0.5, bottleSafe: true),
        // Entryway
        object("entryTable", in: .entryway, .table, "entry table", at: 10.3, 4.55, size: 0.4, 0.9, 0.8, bottleSafe: true),
    ]
}
