import Foundation
import Observation

/// Connects Find my bottle to the Afterlight game running on the same Mac, for
/// presenting the two together. The game says how far the bottle is from its
/// character and which way; the phone tells the game when the bottle is rung.
///
/// Off unless the app is launched with the game's port: `-gameLink 5173`.
/// The game's side is `scripts/phone-link.js` in its project.
@MainActor
@Observable
final class GameLink {
    struct Reading: Equatable, Sendable {
        var feet: Double
        /// Degrees from straight ahead, positive to the right.
        var bearing: Double
    }

    enum Message: Equatable, Sendable {
        case finder(Reading)
        /// The game's window closed.
        case gone
    }

    static let shared = GameLink()

    private(set) var isOn = false
    /// Nil until the game's character is up and walking about.
    private(set) var reading: Reading?

    @ObservationIgnored private var url: URL?
    @ObservationIgnored private var listenTask: Task<Void, Never>?

    func start(port: Int, dose: DoseStore) {
        guard let url = URL(string: "http://127.0.0.1:\(port)/phone-link") else { return }
        self.url = url
        isOn = true
        listenTask?.cancel()
        listenTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let (bytes, _) = try await URLSession.shared.bytes(from: url)
                    for try await line in bytes.lines {
                        guard let message = Self.message(from: line) else { continue }
                        self?.receive(message, dose: dose)
                    }
                } catch {}
                // The game isn't running or was restarted: keep trying.
                self?.reading = nil
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    func ringBottle() {
        guard let url else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = Data(#"{"type":"ring"}"#.utf8)
        Task { _ = try? await URLSession.shared.data(for: request) }
    }

    func receive(_ message: Message, dose: DoseStore) {
        switch message {
        case .finder(let new):
            dose.setProximity(Self.proximity(feet: new.feet, was: dose.state.proximity))
            reading = new
        case .gone:
            reading = nil
        }
    }

    /// Within reach at 3 ft, and not left again until 4 ft, so it never flickers.
    nonisolated static func proximity(feet: Double, was: DoseState.Proximity) -> DoseState.Proximity {
        feet <= (was == .near ? 4 : 3) ? .near : .sameHome
    }

    /// Reads one `data: {…}` line of the game's event stream.
    nonisolated static func message(from line: String) -> Message? {
        struct Wire: Decodable {
            var type: String
            var feet: Double?
            var bearing: Double?
        }
        guard line.hasPrefix("data: "),
              let wire = try? JSONDecoder().decode(Wire.self, from: Data(line.dropFirst(6).utf8))
        else { return nil }
        switch wire.type {
        case "finder":
            guard let feet = wire.feet, let bearing = wire.bearing else { return nil }
            return .finder(Reading(feet: feet, bearing: bearing))
        case "gone":
            return .gone
        default:
            return nil
        }
    }
}
