import Foundation
import Observation
import SwiftUI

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

    /// What the phone shows in the presentation, with the words the game's
    /// control panel gives it. See PresentationPhone.swift.
    struct Scene: Equatable, Sendable {
        enum Kind: String, Sendable {
            /// `off` leaves the app alone; `find` opens Find my bottle and
            /// `mood` the check-in. `supply` is Home with the bottle nearly
            /// empty, `shake` drops the supply card in, and `ordered` follows
            /// the order through. `offer` is Home after a second missed dose,
            /// `invited` waits for a yes, `texts` is the conversation after it
            /// and `outside` its last message.
            case off, asleep, reminder, find, capOpen, taken, mood
            case supply, shake, ordered, missed
            case offer, invited, texts, outside

            var coversApp: Bool {
                switch self {
                case .off, .find, .mood, .supply, .shake, .ordered, .offer, .invited: false
                default: true
                }
            }

            var isLockScreen: Bool {
                self == .reminder || self == .capOpen || self == .taken || self == .missed
            }

            /// The refill part of the presentation, played in the app itself.
            var isRefill: Bool { self == .supply || self == .shake || self == .ordered }
            /// The trusted contact part: the app's own screens, then the texts.
            var isContact: Bool { self == .offer || self == .invited }
            var isChat: Bool { self == .texts || self == .outside }
        }

        struct Text: Equatable, Sendable, Decodable {
            var mine: Bool
            var text: String
        }

        var kind: Kind
        /// "8:57"
        var time = ""
        var date = ""
        var label = ""
        var figure = ""
        var title = ""
        var line = ""
        /// The game's clock, in minutes since midnight.
        var minute = 0
        /// Pills in the bottle before today's.
        var pills = 30
        /// The trusted contact, and what the two of them say.
        var name = ""
        var texts: [Text] = []
    }

    enum Message: Equatable, Sendable {
        case finder(Reading)
        case scene(Scene)
        /// The game's window closed.
        case gone
    }

    static let shared = GameLink()

    private(set) var isOn = false
    /// Nil until the game's character is up and walking about.
    private(set) var reading: Reading?
    /// Nil when the game isn't presenting.
    private(set) var scene: Scene?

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
                self?.scene = nil
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    func ringBottle() { send("ring") }

    /// "search" for the bottle, "ring" it, "open" the next screen, refill
    /// "ordered", "invited", "accepted", the conversation "texted", or "done"
    /// with the mood log.
    func send(_ type: String) {
        guard let url else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = Data(#"{"type":"\#(type)"}"#.utf8)
        Task { _ = try? await URLSession.shared.data(for: request) }
    }

    func receive(_ message: Message, dose: DoseStore) {
        switch message {
        case .finder(let new):
            dose.setProximity(Self.proximity(feet: new.feet, was: dose.state.proximity))
            reading = new
        case .scene(let new):
            if scene != new { scene = new }
        case .gone:
            reading = nil
            scene = nil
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
            var scene: String?
            var minute, pills: Int?
            var time, date, label, figure, title, line, name: String?
            var texts: [Scene.Text]?
        }
        guard line.hasPrefix("data: "),
              let wire = try? JSONDecoder().decode(Wire.self, from: Data(line.dropFirst(6).utf8))
        else { return nil }
        switch wire.type {
        case "finder":
            guard let feet = wire.feet, let bearing = wire.bearing else { return nil }
            return .finder(Reading(feet: feet, bearing: bearing))
        case "scene":
            guard let kind = wire.scene.flatMap(Scene.Kind.init(rawValue:)) else { return nil }
            return .scene(Scene(
                kind: kind, time: wire.time ?? "", date: wire.date ?? "", label: wire.label ?? "",
                figure: wire.figure ?? "", title: wire.title ?? "", line: wire.line ?? "",
                minute: wire.minute ?? 0, pills: wire.pills ?? 30,
                name: wire.name ?? "", texts: wire.texts ?? []
            ))
        case "gone":
            return .gone
        default:
            return nil
        }
    }
}
