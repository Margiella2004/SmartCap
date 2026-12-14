import Foundation

/// What survives a relaunch once onboarding is finished.
struct SavedOnboarding: Codable, Sendable, Equatable {
    var medication: Medication?
    var pillCount: Int
    var doseTime: DoseTime
    var routine: [RoutineItem]
    var scanSkipped: Bool
    var space: SpaceModel?
    /// Routine item id to the id of the object it is pinned on.
    var pins: [UUID: String]
    var chosenSpotID: String?
    var keptSuggestion: Bool?
    /// The room suggested when the scan was skipped.
    var suggestedRoom: RoomKind?
    var lastDoseTakenAt: Date? = nil
    var cap: CapInfo? = nil
    /// The new onboarding's answers. Missing in files saved before it existed.
    var setup: SetupState? = nil
}

@MainActor
protocol SpaceStore: AnyObject {
    func load() -> SavedOnboarding?
    func save(_ state: SavedOnboarding)
    func clear()
}

enum AppFiles {
    /// Application Support, created on first use.
    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }
}

/// Plain Codable JSON in Application Support.
final class JSONSpaceStore: SpaceStore {
    private let fileURL: URL

    init(fileURL: URL = AppFiles.directory.appendingPathComponent("onboarding.json")) {
        self.fileURL = fileURL
    }

    func load() -> SavedOnboarding? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(SavedOnboarding.self, from: data)
    }

    func save(_ state: SavedOnboarding) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
