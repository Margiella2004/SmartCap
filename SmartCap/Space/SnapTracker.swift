import CoreGraphics

/// A surface a bottle can land on, as a point in the view.
struct SnapTarget: Equatable, Sendable {
    var id: String
    var point: CGPoint
}

/// Decides which surface the carried bottle is snapped to. Accuracy comes from
/// here, not from precise dragging: each surface is one big target.
///
/// The bottle snaps on when it comes within `enterRadius` of a surface and only
/// lets go past `exitRadius`, so it never flickers at the edge.
struct SnapTracker: Equatable, Sendable {
    static let enterRadius: CGFloat = 64
    static let exitRadius: CGFloat = 80

    /// The bottle snaps on inside this distance...
    var enterRadius = SnapTracker.enterRadius
    /// ...and only lets go beyond this one.
    var exitRadius = SnapTracker.exitRadius
    /// How much closer another surface has to be before the bottle hops across.
    var switchMargin: CGFloat = 16

    private(set) var snappedID: String?

    /// Radii for a view that is zoomed out: surfaces are closer together on
    /// screen, so the catch area shrinks with them.
    init(scale: CGFloat = 1) {
        let scale = min(max(scale, 0.45), 1)
        enterRadius = SnapTracker.enterRadius * scale
        exitRadius = SnapTracker.exitRadius * scale
        switchMargin = 16 * scale
    }

    /// Call every time the bottle moves. Returns true when the snap changed.
    mutating func update(bottle: CGPoint, targets: [SnapTarget]) -> Bool {
        let before = snappedID

        func distance(_ target: SnapTarget) -> CGFloat {
            hypot(target.point.x - bottle.x, target.point.y - bottle.y)
        }

        let nearest = targets.min { distance($0) < distance($1) }
        let nearestInReach = nearest.flatMap { distance($0) < enterRadius ? $0 : nil }

        if let current = targets.first(where: { $0.id == snappedID }) {
            let currentDistance = distance(current)
            if currentDistance > exitRadius {
                // Let go, and catch a neighbour in the same move if one is in reach.
                snappedID = nearestInReach?.id
            } else if let other = nearestInReach, other.id != current.id,
                      distance(other) + switchMargin < currentDistance {
                snappedID = other.id
            }
        } else {
            snappedID = nearestInReach?.id
        }

        return snappedID != before
    }

    mutating func reset() {
        snappedID = nil
    }
}
