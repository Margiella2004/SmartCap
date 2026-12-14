import Foundation

enum ScanUpdate: Sendable, Equatable {
    /// A new line for the instruction pill.
    case instruction(String)
    /// Normalised capture progress for the current room (0...1).
    case progress(Double)
    /// The room has been seen well enough: show this line and let the person finish it.
    case readyToFinish(String)
    /// The person waited, so the room finished itself.
    case autoCompleted
}

/// The seam between "something captured the home" and the rest of the app.
/// A RoomPlan-backed service can replace `FakeScanService` later, as long as it
/// guides the person room by room and produces the same `SpaceModel`.
@MainActor
protocol ScanService: AnyObject, Sendable {
    /// What has been captured so far, for the mini-map and the 3D corner preview.
    var preview: SpaceModel { get }

    /// Roughly how long a room takes before it can be finished. Paces the overlay.
    func captureDuration(for room: RoomKind) -> TimeInterval

    /// Captures one room, yielding guidance and progress from `startingProgress` (0...1).
    /// The stream ends after `autoCompleted`, or when the consuming task is cancelled.
    func scanRoom(_ room: RoomKind, isFirst: Bool, startingProgress: Double) -> AsyncStream<ScanUpdate>

    /// Turns whatever was captured into the model the app works with.
    func buildSpace() async -> SpaceModel
}

extension ScanService {
    func scanRoom(_ room: RoomKind, isFirst: Bool) -> AsyncStream<ScanUpdate> {
        scanRoom(room, isFirst: isFirst, startingProgress: 0)
    }
}

/// Every timing of the scripted scan, in seconds from the start of a room.
struct ScanScript: Sendable {
    var scanningAt = 1.5
    var coachingAt = 4.0
    var readyAt = 6.0
    var autoCompleteAt = 10.0
    /// The debug menu's ×1 / ×3.
    var speed = 1.0

    func opening(for room: RoomKind, isFirst: Bool) -> String {
        // "Next" is tapped once the person is in the room, so the walking is already done.
        return isFirst ? "Start in \(room.phrase)" : "Now scan \(room.phrase)"
    }

    /// Fallback coaching when live sensors aren't driving the scan.
    func coaching(for room: RoomKind) -> String {
        switch room {
        case .bedroom: "Pan slowly across the room"
        case .bathroom: "Keep counters and doorway in view"
        case .kitchen: "Point at furniture or the edges of the room"
        case .kitchenette: "Point at furniture or the edges of the room"
        case .dormRoom: "Slow down"
        default: "Keep the floor in view"
        }
    }
}

/// A timed, scripted scan that always produces the same premade apartment.
final class FakeScanService: ScanService {
    var script: ScanScript
    /// The premade model for the person's kind of place, set before a scan.
    var space: SpaceModel = .premade

    init(script: ScanScript = ScanScript()) {
        self.script = script
    }

    var preview: SpaceModel { space }

    func captureDuration(for room: RoomKind) -> TimeInterval {
        script.readyAt / script.speed
    }

    func scanRoom(_ room: RoomKind, isFirst: Bool, startingProgress: Double) -> AsyncStream<ScanUpdate> {
        let script = script
        let speed = max(script.speed, 0.1)
        let readyAt = max(script.readyAt, 0.01)
        let initialElapsed = min(max(startingProgress, 0), 1) * readyAt

        return AsyncStream { continuation in
            let task = Task {
                let tickInterval = min(0.05, readyAt / 12)
                var elapsed = initialElapsed
                var sentScanning = elapsed >= script.scanningAt
                var sentCoaching = elapsed >= script.coachingAt
                var sentReady = elapsed >= readyAt

                if sentReady {
                    continuation.yield(.progress(1))
                    continuation.yield(.readyToFinish("Looks good"))
                } else if sentCoaching {
                    continuation.yield(.progress(elapsed / readyAt))
                    continuation.yield(.instruction(script.coaching(for: room)))
                } else if sentScanning {
                    continuation.yield(.progress(elapsed / readyAt))
                    continuation.yield(.instruction("Scanning \(room.phrase)"))
                } else {
                    continuation.yield(.progress(elapsed / readyAt))
                    continuation.yield(.instruction(script.opening(for: room, isFirst: isFirst)))
                }

                do {
                    while elapsed < script.autoCompleteAt {
                        let nextStep = min(tickInterval, script.autoCompleteAt - elapsed)
                        try await Task.sleep(for: .seconds(nextStep / speed))
                        elapsed += nextStep
                        continuation.yield(.progress(min(elapsed / readyAt, 1)))

                        if !sentScanning, elapsed >= script.scanningAt {
                            sentScanning = true
                            continuation.yield(.instruction("Scanning \(room.phrase)"))
                        }
                        if !sentCoaching, elapsed >= script.coachingAt {
                            sentCoaching = true
                            continuation.yield(.instruction(script.coaching(for: room)))
                        }
                        if !sentReady, elapsed >= readyAt {
                            sentReady = true
                            continuation.yield(.readyToFinish("Looks good"))
                        }
                    }
                    continuation.yield(.autoCompleted)
                } catch {
                    // Cancelled: the room was finished by hand, paused or stopped.
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func buildSpace() async -> SpaceModel {
        space
    }
}
