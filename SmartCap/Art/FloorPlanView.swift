import SwiftUI

/// Maps a space's floor coordinates (metres) into a view, scaled to fit and centred.
struct FloorPlanGeometry {
    private let scale: CGFloat
    private let origin: CGPoint
    private let minX: Double
    private let minZ: Double

    init(space: SpaceModel, size: CGSize, inset: CGFloat = 2) {
        let points = space.rooms.flatMap(\.floor)
        let xs = points.map(\.x)
        let zs = points.map(\.z)
        minX = xs.min() ?? 0
        minZ = zs.min() ?? 0
        let width = max((xs.max() ?? 1) - minX, 0.001)
        let depth = max((zs.max() ?? 1) - minZ, 0.001)
        let available = CGSize(width: max(size.width - inset * 2, 1), height: max(size.height - inset * 2, 1))
        scale = min(available.width / width, available.height / depth)
        origin = CGPoint(
            x: (size.width - width * scale) / 2,
            y: (size.height - depth * scale) / 2
        )
    }

    func point(x: Double, z: Double) -> CGPoint {
        CGPoint(x: origin.x + (x - minX) * scale, y: origin.y + (z - minZ) * scale)
    }

    func path(for room: Room) -> Path {
        var path = Path()
        guard let first = room.floor.first else { return path }
        path.move(to: point(x: first.x, z: first.z))
        for corner in room.floor.dropFirst() {
            path.addLine(to: point(x: corner.x, z: corner.z))
        }
        path.closeSubpath()
        return path
    }

    func centre(of room: Room) -> CGPoint {
        point(x: room.centre.x, z: room.centre.z)
    }
}

/// A flat, top-down outline of the rooms. Used for the walkthrough primer and the
/// scan's mini-map.
struct FloorPlanView: View {
    @Environment(\.palette) private var palette

    let space: SpaceModel
    /// Rooms drawn filled in.
    var filled: Set<String> = []
    /// The room drawn with a heavier outline.
    var emphasised: String?
    var lineWidth: CGFloat = 1.5
    /// The fill for `filled` rooms. Defaults to the palette's quiet fill.
    var fill: Color?

    var body: some View {
        Canvas { context, size in
            let geometry = FloorPlanGeometry(space: space, size: size, inset: lineWidth * 1.5)
            for room in space.rooms where filled.contains(room.id) {
                context.fill(geometry.path(for: room), with: .color(fill ?? palette.fill))
            }
            for room in space.rooms where room.id != emphasised {
                context.stroke(
                    geometry.path(for: room),
                    with: .color(palette.secondary),
                    style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round)
                )
            }
            if let room = space.rooms.first(where: { $0.id == emphasised }) {
                context.stroke(
                    geometry.path(for: room),
                    with: .color(palette.ink),
                    style: StrokeStyle(lineWidth: lineWidth * 2, lineJoin: .round)
                )
            }
        }
        .accessibilityHidden(true)
    }
}
