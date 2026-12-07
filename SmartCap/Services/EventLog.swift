import Foundation

/// A tiny timestamped log for user-testing sessions, kept as a JSON array in
/// Application Support and exported from the debug menu.
@MainActor
final class EventLog {
    struct Event: Codable, Sendable, Equatable {
        var time: Date
        var name: String
        var details: [String: String]
    }

    let fileURL: URL
    private(set) var events: [Event] = []

    init(fileURL: URL = AppFiles.directory.appendingPathComponent("event-log.json")) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            events = (try? decoder.decode([Event].self, from: data)) ?? []
        }
        write()
    }

    func record(_ name: String, _ details: [String: String] = [:]) {
        events.append(Event(time: Date(), name: name, details: details))
        write()
    }

    func clear() {
        events = []
        write()
    }

    private func write() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(events) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
