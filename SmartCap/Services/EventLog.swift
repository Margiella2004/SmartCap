import Foundation

/// A timestamped log for user-testing sessions: one JSON object per line in
/// Application Support, exported from the debug menu. Every line carries the
/// participant ID that was current when it was written.
@MainActor
final class EventLog {
    struct Event: Codable, Sendable, Equatable {
        var time: Date
        var participant: String
        var name: String
        var details: [String: String]
    }

    static let participantKey = "participantID"

    let fileURL: URL
    private let defaults: UserDefaults
    private(set) var events: [Event] = []

    /// Set from the debug menu, and renewed by "Reset everything".
    var participantID: String {
        didSet { defaults.set(participantID, forKey: Self.participantKey) }
    }

    init(
        fileURL: URL = AppFiles.directory.appendingPathComponent("event-log.jsonl"),
        defaults: UserDefaults = .standard
    ) {
        self.fileURL = fileURL
        self.defaults = defaults
        participantID = defaults.string(forKey: Self.participantKey) ?? "P01"

        if let text = try? String(contentsOf: fileURL, encoding: .utf8) {
            let decoder = Self.decoder
            events = text.split(separator: "\n").compactMap {
                try? decoder.decode(Event.self, from: Data($0.utf8))
            }
        } else {
            try? Data().write(to: fileURL, options: .atomic)
        }
    }

    func record(_ name: String, _ details: [String: String] = [:]) {
        let event = Event(time: Date(), participant: participantID, name: name, details: details)
        events.append(event)
        append(event)
    }

    func clear() {
        events = []
        try? Data().write(to: fileURL, options: .atomic)
    }

    /// Starts a new participant: the next ID in sequence ("P01" → "P02").
    func nextParticipant() {
        let digits = participantID.filter(\.isNumber)
        let number = (Int(digits) ?? 0) + 1
        participantID = String(format: "P%02d", number)
        record("participant_started")
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func append(_ event: Event) {
        guard var data = try? Self.encoder.encode(event) else { return }
        data.append(0x0A)
        if let handle = try? FileHandle(forWritingTo: fileURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
