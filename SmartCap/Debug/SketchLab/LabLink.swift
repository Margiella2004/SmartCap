import SwiftUI

/// Sketch lab: `-labRender 8765` turns the app into the lab's renderer. It
/// listens to the lab server on this Mac, draws each layout spec it sends with
/// the real Style components, and says when the screen is drawn so the lab
/// can take the Simulator screenshot. Nothing here runs in a normal launch.
@MainActor @Observable
final class LabLink {
    static let shared = LabLink()

    /// The screen the lab sent last. Nil until the first one arrives.
    private(set) var screen: LabScreen?
    private(set) var isConnected = false
    /// Where a lone element sits on the glass, in points, so the lab can crop
    /// the screenshot to it. Nil for a whole screen.
    @ObservationIgnored var elementBounds: CGRect?

    @ObservationIgnored private var base: URL?
    @ObservationIgnored private var listenTask: Task<Void, Never>?

    static var port: Int { UserDefaults.standard.integer(forKey: "labRender") }

    func start(port: Int) {
        guard let base = URL(string: "http://127.0.0.1:\(port)/lab") else { return }
        self.base = base
        listenTask?.cancel()
        listenTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let (bytes, _) = try await URLSession.shared.bytes(from: base.appending(path: "stream"))
                    self?.isConnected = true
                    for try await line in bytes.lines {
                        guard let data = line.data(using: .utf8), !line.isEmpty else { continue }
                        do {
                            let screen = try JSONDecoder().decode(LabScreen.self, from: data)
                            self?.elementBounds = nil
                            if self?.screen?.frame.component == "SheetLayout" {
                                // Let the old pop-up go first, or the new one
                                // can open full height for a moment.
                                self?.screen = nil
                                try? await Task.sleep(for: .milliseconds(500))
                            }
                            self?.screen = screen
                        } catch {
                            self?.report(id: "?", error: "The app could not read the spec: \(error)")
                        }
                    }
                } catch {}
                // The lab isn't running or was restarted: keep trying.
                self?.isConnected = false
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// The screen is on the glass: the lab can take its screenshot.
    func drawn(id: String) {
        var body = ["id": id]
        if let b = elementBounds {
            let width = UIScreen.main.bounds.width
            body["bounds"] = "\(b.minX),\(b.minY),\(b.width),\(b.height),\(width)"
        }
        post("rendered", body: body)
    }

    func report(id: String, error: String) { post("rendered", body: ["id": id, "error": error]) }

    private func post(_ path: String, body: [String: String]) {
        guard let base else { return }
        var request = URLRequest(url: base.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(body)
        Task { _ = try? await URLSession.shared.data(for: request) }
    }
}

/// One screen from the lab: the spec, already checked and turned into a tree.
struct LabScreen: Decodable, Equatable {
    let id: String
    let screenType: String
    let frame: LabNode

    enum CodingKeys: String, CodingKey {
        case id, frame
        case screenType = "screen_type"
    }
}

/// One component. `slots` holds the parts inside it, by the slot they fill
/// ("content", "footer", "buttons", "illustration", "trailing").
struct LabNode: Decodable, Identifiable, Equatable {
    let id: String
    let component: String
    let variant: String
    let props: [String: String]
    let tokens: [String: String]
    let slots: [String: [LabNode]]

    func text(_ name: String) -> String? {
        guard let value = props[name], !value.isEmpty else { return nil }
        return value
    }

    func flag(_ name: String) -> Bool? {
        guard let value = text(name)?.lowercased() else { return nil }
        return ["true", "yes", "on", "1"].contains(value)
    }

    func int(_ name: String) -> Int? { text(name).flatMap { Int($0) ?? Double($0).map { Int($0) } } }

    func double(_ name: String) -> Double? { text(name).flatMap { Double($0) } }

    /// A list is written "Mild | Moderate | Strong".
    func list(_ name: String) -> [String]? {
        text(name)?.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// The variant if it is set, else the prop of that name.
    func choice(_ name: String) -> String? {
        variant != "default" ? variant : text(name)
    }

    func token(_ name: String) -> String? {
        guard let value = tokens[name], value != "none" else { return nil }
        return value
    }

    func slot(_ name: String) -> [LabNode] { slots[name] ?? [] }
}
