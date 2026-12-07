import Foundation

/// A value that moves towards a target like a weight on a spring. Stepped once
/// per frame, so the camera, the model and the labels all move together.
struct Spring: Sendable {
    var value: Double
    var target: Double
    var velocity = 0.0
    /// Roughly how long it takes to get there, in seconds.
    var response: Double
    /// 1 stops dead; lower values overshoot and bounce.
    var damping: Double
    /// Seconds to wait before starting to move.
    var delay = 0.0
    /// How close counts as arrived.
    var precision = 0.0005

    init(_ value: Double, response: Double = 0.35, damping: Double = 0.75) {
        self.value = value
        self.target = value
        self.response = response
        self.damping = damping
    }

    var isSettled: Bool {
        delay <= 0 && velocity == 0 && value == target
    }

    mutating func snap(to newValue: Double) {
        value = newValue
        target = newValue
        velocity = 0
        delay = 0
    }

    mutating func step(_ dt: Double) {
        var dt = dt
        if delay > 0 {
            delay -= dt
            guard delay < 0 else { return }
            dt = -delay
            delay = 0
        }
        guard !isSettled else { return }

        let stiffness = pow(2 * .pi / response, 2)
        let friction = 4 * .pi * damping / response
        // Small fixed steps keep a stiff spring stable at any frame rate.
        let steps = max(1, Int((dt / 0.004).rounded(.up)))
        let h = dt / Double(steps)
        for _ in 0..<steps {
            velocity += (stiffness * (target - value) - friction * velocity) * h
            value += velocity * h
        }
        if abs(target - value) < precision, abs(velocity) < precision * 20 {
            value = target
            velocity = 0
        }
    }
}
