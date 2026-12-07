import Foundation

struct CapInfo: Codable, Hashable, Sendable {
    var name = "Your cap"
    var pillCount: Int
    var batteryPercent: Int
}

enum CapEvent: Sendable, Equatable {
    case searching
    case connecting
    case finishing
    case connected(CapInfo)
    case notFound
    case bluetoothOff
}

enum CapUnlockFailure: String, Sendable, Equatable {
    case notFound
    case bluetoothOff
    case timedOut
}

enum CapUnlockEvent: Sendable, Equatable {
    case identifying
    case unlocking
    case unlocked
    case failed(CapUnlockFailure)
}

@MainActor
protocol CapService: AnyObject {
    /// Starts looking for the cap. The stream ends after `connected`, `notFound` or `bluetoothOff`.
    /// Cancelling the consuming task stops the attempt.
    func connect() -> AsyncStream<CapEvent>

    /// Simulates or executes identifying and unlocking the paired cap.
    func unlock() -> AsyncStream<CapUnlockEvent>
}

enum CapBehaviour: String, CaseIterable, Identifiable, Sendable {
    case success, neverFound, bluetoothOff

    var id: String { rawValue }

    var label: String {
        switch self {
        case .success: "Success"
        case .neverFound: "Never found"
        case .bluetoothOff: "Bluetooth off"
        }
    }
}

/// A scripted cap: found after about 2.5 seconds, connected 1.5 seconds later.
final class MockCapService: CapService {
    struct Timings: Sendable {
        var find: Double = 2.5
        var connect: Double = 1.5
        var giveUp: Double = 6
        var unlockIdentify: Double = 0.25
        var unlockOpen: Double = 0.5
        var unlockTimeout: Double = 2.5
    }

    var behaviour: CapBehaviour = .success
    var timings = Timings()
    var pillCount = 30

    func connect() -> AsyncStream<CapEvent> {
        let behaviour = behaviour
        let timings = timings
        let info = CapInfo(pillCount: pillCount, batteryPercent: 100)

        return AsyncStream { continuation in
            let task = Task {
                do {
                    switch behaviour {
                    case .bluetoothOff:
                        continuation.yield(.bluetoothOff)
                    case .neverFound:
                        continuation.yield(.searching)
                        try await Task.sleep(for: .seconds(timings.giveUp))
                        continuation.yield(.notFound)
                    case .success:
                        continuation.yield(.searching)
                        try await Task.sleep(for: .seconds(timings.find))
                        continuation.yield(.connecting)
                        try await Task.sleep(for: .seconds(timings.connect * 0.6))
                        continuation.yield(.finishing)
                        try await Task.sleep(for: .seconds(timings.connect * 0.4))
                        continuation.yield(.connected(info))
                    }
                } catch {
                    // Cancelled: the person backed out.
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func unlock() -> AsyncStream<CapUnlockEvent> {
        let behaviour = behaviour
        let timings = timings

        return AsyncStream { continuation in
            let task = Task {
                do {
                    switch behaviour {
                    case .bluetoothOff:
                        continuation.yield(.identifying)
                        try await Task.sleep(for: .seconds(min(timings.unlockIdentify, 0.15)))
                        continuation.yield(.failed(.bluetoothOff))
                    case .neverFound:
                        continuation.yield(.identifying)
                        try await Task.sleep(for: .seconds(timings.unlockTimeout))
                        continuation.yield(.failed(.notFound))
                    case .success:
                        continuation.yield(.identifying)
                        try await Task.sleep(for: .seconds(timings.unlockIdentify))
                        continuation.yield(.unlocking)
                        try await Task.sleep(for: .seconds(timings.unlockOpen))
                        continuation.yield(.unlocked)
                    }
                } catch {
                    // Cancelled: sheet dismissed or retried.
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
