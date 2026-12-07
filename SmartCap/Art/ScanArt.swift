import SwiftUI

/// H1. A top-down floor outline with a bold arrow sliding from room to room, in
/// the order the person will walk them.
struct WalkthroughArt: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let space: SpaceModel
    let rooms: [RoomKind]

    private let travel = 1.3
    private let rest = 0.7

    var body: some View {
        GeometryReader { proxy in
            let geometry = FloorPlanGeometry(space: space, size: proxy.size, inset: 4)
            let stops = rooms.compactMap { kind in space.rooms.first { $0.kind == kind } }
            let points = stops.map { geometry.centre(of: $0) }

            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let arrow = reduceMotion
                    ? arrowState(at: 0, points: points)
                    : arrowState(at: timeline.date.timeIntervalSinceReferenceDate, points: points)
                ZStack {
                    FloorPlanView(
                        space: space,
                        filled: Set(stops.prefix(arrow.reached + 1).map(\.id)),
                        lineWidth: 2
                    )
                    Image(systemName: "arrow.up")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(palette.ink)
                        .rotationEffect(.radians(arrow.heading))
                        .position(arrow.point)
                        .opacity(arrow.opacity)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("An arrow moving through your rooms, one after another")
        .accessibilityAddTraits(.isImage)
    }

    private struct ArrowState {
        var point: CGPoint
        var heading: Double
        var opacity: Double
        /// Index of the last room the arrow has arrived in.
        var reached: Int
    }

    private func arrowState(at time: Double, points: [CGPoint]) -> ArrowState {
        guard let first = points.first else {
            return ArrowState(point: .zero, heading: 0, opacity: 0, reached: -1)
        }
        guard points.count > 1 else {
            return ArrowState(point: first, heading: 0, opacity: 1, reached: 0)
        }

        let cycle = Double(points.count) * rest + Double(points.count - 1) * travel
        var t = time.truncatingRemainder(dividingBy: cycle)
        // Fade in at the start of each loop and out at the end.
        let opacity = min(1, t / 0.3, (cycle - t) / 0.3)

        for index in points.indices {
            let hasNext = index + 1 < points.count
            let heading = hasNext
                ? self.heading(from: points[index], to: points[index + 1])
                : self.heading(from: points[index - 1], to: points[index])
            if t < rest || !hasNext {
                return ArrowState(point: points[index], heading: heading, opacity: opacity, reached: index)
            }
            t -= rest
            if t < travel {
                let p = t / travel
                let eased = p * p * (3 - 2 * p)
                let from = points[index]
                let to = points[index + 1]
                let point = CGPoint(x: from.x + (to.x - from.x) * eased, y: from.y + (to.y - from.y) * eased)
                return ArrowState(point: point, heading: heading, opacity: opacity, reached: index)
            }
            t -= travel
        }
        return ArrowState(point: first, heading: 0, opacity: opacity, reached: 0)
    }

    /// Rotation for an arrow that points up when the heading is zero.
    private func heading(from: CGPoint, to: CGPoint) -> Double {
        atan2(to.x - from.x, -(to.y - from.y))
    }
}

/// H2, and the small glyph inside the camera: a phone held upright, panning
/// slowly from side to side.
struct PhonePanArt: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Draws the sweep line and chevrons under the phone.
    var showsSweep = true
    var lineWidth: CGFloat = 2.5

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let swing = reduceMotion ? 0 : sin(timeline.date.timeIntervalSinceReferenceDate * 2 * .pi / 3.6)

            GeometryReader { proxy in
                let phoneHeight = proxy.size.height * (showsSweep ? 0.78 : 1)
                let phoneWidth = phoneHeight * 0.5

                VStack(spacing: proxy.size.height * 0.06) {
                    phone(width: phoneWidth, height: phoneHeight)
                        .rotation3DEffect(.degrees(swing * 34), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                        .offset(x: swing * phoneWidth * 0.4)

                    if showsSweep {
                        HStack(spacing: 8) {
                            Image(systemName: "chevron.left")
                            Rectangle()
                                .fill(palette.secondary)
                                .frame(width: phoneWidth * 1.5, height: 1.5)
                            Image(systemName: "chevron.right")
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(palette.secondary)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("A phone held upright, panning slowly from side to side")
        .accessibilityAddTraits(.isImage)
    }

    private func phone(width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: width * 0.18, style: .continuous)
                .fill(palette.paper)
            RoundedRectangle(cornerRadius: width * 0.18, style: .continuous)
                .strokeBorder(palette.ink, lineWidth: lineWidth)
            Capsule()
                .fill(palette.ink)
                .frame(width: width * 0.3, height: max(width * 0.07, 2))
                .padding(.top, height * 0.05)
        }
        .frame(width: width, height: height)
    }
}

/// H3. White line drawings of a room's walls and furniture that draw on as the
/// room is "detected". `progress` runs from 0 (nothing) to 1 (everything).
struct RoomWireframe: View {
    @Environment(\.palette) private var palette

    let space: SpaceModel
    let roomID: String
    let progress: Double

    private let wallHeight = 2.4

    var body: some View {
        Canvas { context, size in
            guard let room = space.room(roomID) else { return }
            let strokes = strokes(for: room)
            let projector = Projector(points: strokes.flatMap(\.points), size: size)
            let scaled = progress * Double(strokes.count)

            for (index, stroke) in strokes.enumerated() {
                let amount = min(max(scaled - Double(index), 0), 1)
                guard amount > 0 else { continue }
                var path = Path()
                for edge in stroke.edges {
                    path.move(to: projector.project(edge.0))
                    path.addLine(to: projector.project(edge.1))
                }
                context.stroke(
                    path.trimmedPath(from: 0, to: amount),
                    with: .color(palette.ink.opacity(stroke.isFurniture ? 0.9 : 1)),
                    style: StrokeStyle(lineWidth: stroke.isFurniture ? 1.5 : 2.25, lineCap: .round, lineJoin: .round)
                )
            }
        }
        .accessibilityHidden(true)
    }

    private typealias Point3 = (x: Double, y: Double, z: Double)

    private struct Stroke {
        var edges: [(Point3, Point3)]
        var isFurniture: Bool
        var points: [Point3] { edges.flatMap { [$0.0, $0.1] } }
    }

    /// The floor first, then the wall corners and tops, then one stroke per piece of furniture.
    private func strokes(for room: Room) -> [Stroke] {
        let floor: [Point3] = room.floor.map { (x: $0.x, y: 0, z: $0.z) }
        let top: [Point3] = room.floor.map { (x: $0.x, y: wallHeight, z: $0.z) }
        var strokes = [
            Stroke(edges: loop(floor), isFurniture: false),
            Stroke(edges: zip(floor, top).map { ($0, $1) }, isFurniture: false),
            Stroke(edges: loop(top), isFurniture: false),
        ]
        for object in space.objects(in: room.id) {
            strokes.append(Stroke(edges: box(object), isFurniture: true))
        }
        return strokes
    }

    private func loop(_ points: [Point3]) -> [(Point3, Point3)] {
        points.indices.map { (points[$0], points[($0 + 1) % points.count]) }
    }

    private func box(_ object: SpaceObject) -> [(Point3, Point3)] {
        let x0 = object.position.x - object.size.w / 2
        let x1 = object.position.x + object.size.w / 2
        let z0 = object.position.z - object.size.d / 2
        let z1 = object.position.z + object.size.d / 2
        let y0 = object.position.y
        let y1 = y0 + object.size.h
        let bottom: [Point3] = [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)]
        let top: [Point3] = [(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)]
        return loop(bottom) + zip(bottom, top).map { ($0, $1) } + loop(top)
    }

    /// A simple isometric projection, scaled to fit the view.
    private struct Projector {
        private let scale: CGFloat
        private let offset: CGPoint

        init(points: [Point3], size: CGSize) {
            let flat = points.map(Self.flatten)
            let minX = flat.map(\.x).min() ?? 0
            let maxX = flat.map(\.x).max() ?? 1
            let minY = flat.map(\.y).min() ?? 0
            let maxY = flat.map(\.y).max() ?? 1
            scale = min(size.width / max(maxX - minX, 0.001), size.height / max(maxY - minY, 0.001))
            offset = CGPoint(
                x: (size.width - (maxX - minX) * scale) / 2 - minX * scale,
                y: (size.height - (maxY - minY) * scale) / 2 - minY * scale
            )
        }

        func project(_ point: Point3) -> CGPoint {
            let flat = Self.flatten(point)
            return CGPoint(x: flat.x * scale + offset.x, y: flat.y * scale + offset.y)
        }

        private static func flatten(_ point: Point3) -> CGPoint {
            CGPoint(
                x: (point.x - point.z) * 0.866,
                y: (point.x + point.z) * 0.5 - point.y
            )
        }
    }
}

/// G. A single room seen from above, with a doorway and a mark where the bottle goes.
struct RoomOutlineArt: View {
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height * 1.3)
            let rect = CGRect(
                x: (proxy.size.width - side) / 2,
                y: (proxy.size.height - side * 0.72) / 2,
                width: side,
                height: side * 0.72
            )
            let door = side * 0.2

            ZStack {
                Path { path in
                    // The outline, with a gap for the doorway on the bottom edge.
                    path.move(to: CGPoint(x: rect.minX + side * 0.18 + door, y: rect.maxY))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
                    path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
                    path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                    path.addLine(to: CGPoint(x: rect.minX + side * 0.18, y: rect.maxY))
                }
                .stroke(palette.ink, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                Path { path in
                    // The door, open into the room.
                    let hinge = CGPoint(x: rect.minX + side * 0.18, y: rect.maxY)
                    path.move(to: hinge)
                    path.addLine(to: CGPoint(x: hinge.x, y: hinge.y - door))
                    path.addArc(center: hinge, radius: door, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
                }
                .stroke(palette.secondary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))

                // A table, with the mark on it.
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(palette.secondary, lineWidth: 1.5)
                    .frame(width: side * 0.34, height: side * 0.22)
                    .position(x: rect.midX + side * 0.14, y: rect.midY - side * 0.04)

                // A plain mark for where the bottle goes.
                Circle()
                    .fill(palette.ink)
                    .frame(width: side * 0.07, height: side * 0.07)
                    .position(x: rect.midX + side * 0.14, y: rect.midY - side * 0.04)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("A room with a mark on a table, where the bottle goes")
        .accessibilityAddTraits(.isImage)
    }
}
