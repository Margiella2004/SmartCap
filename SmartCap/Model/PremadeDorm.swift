import Foundation

extension SpaceModel {
    /// A compact dorm: one room of about 4 × 5 metres with a small bathroom,
    /// and a common area and kitchenette that only show when the routine uses them.
    static let premadeDorm: SpaceModel = {
        func point(_ x: Double, _ z: Double) -> FloorPoint { FloorPoint(x: x, z: z) }
        func wall(_ x1: Double, _ z1: Double, _ x2: Double, _ z2: Double) -> WallSegment {
            WallSegment(from: point(x1, z1), to: point(x2, z2))
        }
        func object(
            _ id: String, in room: String, _ kind: ObjectKind, _ name: String,
            at x: Double, _ z: Double, size w: Double, _ d: Double, _ h: Double,
            bottleSafe: Bool = false, flags: Set<SurfaceFlag> = []
        ) -> SpaceObject {
            SpaceObject(
                id: id, roomId: room, kind: kind, displayName: name,
                position: ObjectPosition(x: x, z: z), size: ObjectSize(w: w, d: d, h: h),
                isBottleSafe: bottleSafe, flags: flags
            )
        }

        let rooms = [
            Room(
                id: "dormRoom", name: "Dorm room", kind: .dormRoom,
                floor: [point(0, 0), point(4, 0), point(4, 5), point(0, 5)],
                walls: [
                    wall(0, 0, 4, 0), wall(0, 0, 0, 5), wall(0, 5, 4, 5),
                    // Doorway to the bathroom between z 3.4 and 4.3.
                    wall(4, 0, 4, 3.4), wall(4, 4.3, 4, 5),
                ]
            ),
            Room(
                id: "bathroom", name: "Bathroom", kind: .bathroom,
                floor: [point(4, 2.6), point(6.2, 2.6), point(6.2, 5), point(4, 5)],
                walls: [wall(4, 2.6, 6.2, 2.6), wall(6.2, 2.6, 6.2, 5), wall(4, 5, 6.2, 5)]
            ),
            Room(
                id: "commonArea", name: "Common area", kind: .commonArea,
                floor: [point(0, 5), point(4, 5), point(4, 8.2), point(0, 8.2)],
                walls: [wall(0, 5, 0, 8.2), wall(0, 8.2, 4, 8.2), wall(4, 5, 4, 8.2)]
            ),
            Room(
                id: "kitchenette", name: "Kitchenette", kind: .kitchenette,
                floor: [point(4, 5), point(6.2, 5), point(6.2, 7), point(4, 7)],
                walls: [wall(6.2, 5, 6.2, 7), wall(4, 7, 6.2, 7)]
            ),
        ]

        let objects = [
            object("dormBed", in: "dormRoom", .bed, "bed", at: 0.6, 1.1, size: 1.0, 2.0, 0.5),
            object("dormNightstand", in: "dormRoom", .storage, "nightstand", at: 1.4, 0.35, size: 0.45, 0.45, 0.55, bottleSafe: true),
            object("desk", in: "dormRoom", .table, "desk", at: 3.0, 0.4, size: 1.2, 0.6, 0.75, bottleSafe: true),
            object("dormDresser", in: "dormRoom", .storage, "dresser", at: 0.35, 4.3, size: 0.5, 1.0, 0.85, bottleSafe: true),
            object("miniFridge", in: "dormRoom", .refrigerator, "mini-fridge", at: 3.6, 1.6, size: 0.5, 0.5, 0.85),
            // Storage, but its top is too tall to reach.
            object("wardrobe", in: "dormRoom", .storage, "wardrobe", at: 1.6, 4.6, size: 1.0, 0.6, 1.9),

            object("dormVanity", in: "bathroom", .storage, "vanity", at: 4.4, 3.0, size: 0.5, 0.7, 0.85, bottleSafe: true, flags: [.humid]),
            object("dormSink", in: "bathroom", .sink, "sink", at: 5.8, 3.0, size: 0.45, 0.5, 0.85),
            object("dormToilet", in: "bathroom", .toilet, "toilet", at: 5.8, 3.9, size: 0.65, 0.4, 0.45),
            object("dormShower", in: "bathroom", .bathtub, "shower", at: 5.2, 4.6, size: 0.9, 0.75, 0.2),
            object("commonSofa", in: "commonArea", .sofa, "sofa", at: 2.0, 7.6, size: 2.0, 0.9, 0.45),
            object("commonTable", in: "commonArea", .table, "table", at: 2.0, 6.3, size: 1.0, 0.6, 0.45, bottleSafe: true),
            object("kitchenetteCounter", in: "kitchenette", .storage, "counter", at: 5.3, 6.65, size: 1.2, 0.55, 0.9, bottleSafe: true, flags: [.nearHeat]),
            object("microwave", in: "kitchenette", .oven, "microwave", at: 5.85, 5.4, size: 0.5, 0.4, 1.2),
        ]
        return SpaceModel(rooms: rooms, objects: objects)
    }()
}
