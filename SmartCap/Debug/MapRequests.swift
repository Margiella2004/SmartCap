import SwiftUI
import UIKit

// Prototype only: change requests from the app map. In edit mode you pick
// screens on the map and write what should change; "Send to Claude" saves it
// as Markdown for Claude to read, and copies the same text to the clipboard.
//
// Where it goes:
//   Documents/app-map/latest-request.md       the newest request
//   Documents/app-map/requests/<time>.md      every request, kept
// `scripts/map-request.sh` prints the newest one from the simulator.
//
// Each screen in a request carries its code reference (a Route case or an
// AppMapTarget; RootView's RouteView and HomeScreen map those to views) and
// the path of its picture, so Claude can find the code and see the screen.

struct MapRequestScreen {
    let title: String
    let note: String
    let group: String
    let code: String
    let picture: String?
}

enum MapRequests {
    private static var folder: URL {
        URL.documentsDirectory.appending(path: "app-map")
    }

    static var latest: URL { folder.appending(path: "latest-request.md") }

    /// Saves the request, copies it to the clipboard, and returns the text.
    @discardableResult
    static func send(_ request: String, screens: [MapRequestScreen], now: Date = Date()) -> String {
        let text = markdown(request, screens: screens, now: now)
        let archive = folder.appending(path: "requests")
        try? FileManager.default.createDirectory(at: archive, withIntermediateDirectories: true)
        let stamp = now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacingOccurrences(of: ":", with: "-")
        try? text.write(to: archive.appending(path: "\(stamp).md"), atomically: true, encoding: .utf8)
        try? text.write(to: latest, atomically: true, encoding: .utf8)
        UIPasteboard.general.string = text
        return text
    }

    static func markdown(_ request: String, screens: [MapRequestScreen], now: Date) -> String {
        var lines = [
            "# App map request",
            "",
            "Sent \(now.formatted(date: .abbreviated, time: .shortened)) from the app map's edit mode.",
            "",
            "## What to change",
            "",
            request.trimmingCharacters(in: .whitespacesAndNewlines),
            "",
            "## Screens (\(screens.count))",
            "",
        ]
        for (index, screen) in screens.enumerated() {
            lines.append("\(index + 1). **\(screen.title)**\(screen.note.isEmpty ? "" : " — \(screen.note)")")
            lines.append("   - Group: \(screen.group)")
            lines.append("   - Code: `\(screen.code)`")
            if let picture = screen.picture {
                lines.append("   - Picture: \(picture)")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
