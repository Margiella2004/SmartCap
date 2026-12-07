import CoreMotion
import Foundation
import Observation

enum ScanMotionState: String, Sendable, Equatable {
    case still
    case panning
    case tooFast
}

/// Tracks device rotation rate during scanning so progress advances only when the
/// user is genuinely panning the phone at a steady pace.
@MainActor
@Observable
final class ScanSensorMonitor {
    private(set) var motionState: ScanMotionState = .panning
    private(set) var smoothedRate: Double = 0
    private(set) var tiltX: Double = 0
    private(set) var tiltY: Double = 0

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "smartcap.motion"
        queue.maxConcurrentOperationCount = 1
        return queue
    }()
    @ObservationIgnored private var stillSince: Date?

    static var isAvailable: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        CMMotionManager().isDeviceMotionAvailable
        #endif
    }

    func start() {
        guard Self.isAvailable, !manager.isDeviceMotionActive else { return }
        motionState = .still
        smoothedRate = 0
        stillSince = Date()
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        // CoreMotion invokes this handler on its operation queue, not MainActor.
        // Keep the handler sendable and hop to MainActor only to update UI state.
        manager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: queue) { @Sendable [weak self] motion, _ in
            guard let motion else { return }
            let rate = sqrt(
                motion.rotationRate.x * motion.rotationRate.x
                    + motion.rotationRate.y * motion.rotationRate.y
                    + motion.rotationRate.z * motion.rotationRate.z
            )
            let clampedX = min(max(motion.attitude.roll / 0.8, -1), 1)
            let clampedY = min(max((motion.attitude.pitch - 1.1) / 0.8, -1), 1)
            Task { @MainActor [weak self] in
                self?.ingest(rate: rate, tiltX: clampedX, tiltY: clampedY)
            }
        }
    }

    func stop() {
        if manager.isDeviceMotionActive {
            manager.stopDeviceMotionUpdates()
        }
        stillSince = nil
        smoothedRate = 0
        tiltX = 0
        tiltY = 0
    }

    private func ingest(rate: Double, tiltX: Double, tiltY: Double) {
        smoothedRate = smoothedRate * 0.72 + rate * 0.28
        self.tiltX = tiltX
        self.tiltY = tiltY

        if smoothedRate > 1.95 {
            stillSince = nil
            motionState = .tooFast
        } else if smoothedRate >= 0.14 {
            stillSince = nil
            motionState = .panning
        } else {
            let now = Date()
            if let since = stillSince {
                if now.timeIntervalSince(since) >= 0.7 {
                    motionState = .still
                }
            } else {
                stillSince = now
            }
        }
    }
}
