import Foundation
import UIKit

/// Builds one self-contained heatmap page from the event log and the screen
/// pictures: open it in any browser, no server or install needed. The viewer
/// itself is `HeatmapViewer.html`, also usable on its own in the repo.
enum HeatmapExport {
    static let marker = "/*HEATMAP_DATA*/null"

    enum Failure: Error { case missingViewer }

    /// Writes the page to a temporary file and returns it, ready to share.
    @MainActor
    static func make(log: EventLog) throws -> URL {
        guard let viewerURL = Bundle.main.url(forResource: "HeatmapViewer", withExtension: "html"),
              let viewer = try? String(contentsOf: viewerURL, encoding: .utf8),
              viewer.contains(marker)
        else { throw Failure.missingViewer }

        // The log is already one JSON object per line.
        let lines = (try? String(contentsOf: log.fileURL, encoding: .utf8))?
            .split(separator: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? []

        var screens: [String] = []
        let folder = TapRecorder.screensDirectory
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "jpg" {
            guard let data = try? Data(contentsOf: file) else { continue }
            let name = file.deletingPathExtension().lastPathComponent
            screens.append("\(json(name)):\"data:image/jpeg;base64,\(data.base64EncodedString())\"")
        }

        let device = "\(UIDevice.current.model), iOS \(UIDevice.current.systemVersion)"
        let payload = """
        {"exportedAt":\(json(ISO8601DateFormatter().string(from: Date()))),"device":\(json(device)),\
        "events":[\(lines.joined(separator: ","))],"screens":{\(screens.joined(separator: ","))}}
        """
        // Keep the data from closing its own <script> tag.
        let safe = payload.replacingOccurrences(of: "</", with: "<\\/")
        guard let slot = viewer.range(of: marker) else { throw Failure.missingViewer }
        let page = viewer.replacingCharacters(in: slot, with: safe)

        let stamp = DateFormatter()
        stamp.dateFormat = "yyyy-MM-dd HHmm"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("SmartCap heatmap \(stamp.string(from: Date())).html")
        try page.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func json(_ text: String) -> String {
        let data = (try? JSONEncoder().encode(text)) ?? Data("\"\"".utf8)
        return String(decoding: data, as: UTF8.self)
    }
}
