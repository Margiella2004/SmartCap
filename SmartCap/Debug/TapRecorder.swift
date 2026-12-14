import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Records every touch for user-testing heatmaps: where it landed, on which
/// screen, whether it was a tap, hold or swipe, and whether anything on screen
/// changed afterwards. Each touch becomes a `touch` event in the `EventLog`, and
/// each screen gets one screenshot the first time it is touched in a launch.
/// Export the lot as a heatmap page from the debug menu.
@MainActor
final class TapRecorder {
    static let shared = TapRecorder()

    static let enabledKey = "tapRecording"

    /// On by default wherever the prototype controls exist.
    static var isOn: Bool {
        get {
            guard PrototypeControls.isAvailable else { return false }
            return UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
        }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    /// Where screenshots go: one JPEG per screen name.
    static var screensDirectory: URL {
        let url = AppFiles.directory.appendingPathComponent("tap-screens", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// What the app is showing, and how many layers are presented over the
    /// navigation stack for it. `nil` skips the touch (the debug menu).
    struct Screen {
        var name: String
        var presentedLayers: Int
    }

    weak var log: EventLog?
    var screen: () -> Screen? = { nil }
    /// Set by `MainTabScreen`, which keeps its tab in view state.
    var homeTab = MainTab.today.rawValue

    private var capturedThisLaunch: Set<String> = []
    /// Small pictures of each screen's looks, kept so names stay the same across launches.
    private var looks: [String: [[UInt8]]]

    private init() {
        let url = Self.screensDirectory.appendingPathComponent("looks.json")
        looks = (try? JSONDecoder().decode([String: [[UInt8]]].self, from: Data(contentsOf: url))) ?? [:]
    }

    /// Deletes the screenshots. Called when the event log is cleared.
    func clearScreens() {
        try? FileManager.default.removeItem(at: Self.screensDirectory)
        capturedThisLaunch = []
        looks = [:]
    }

    // MARK: - Touches

    /// A touch in progress.
    struct Pending {
        var screen: String
        var start: CGPoint
        var end: CGPoint
        var travel: CGFloat = 0
        var began: Date
        var before: [UInt8]
        var windowSize: CGSize
        /// The study task running when the touch began, if any.
        var task: String?
    }

    func touchBegan(at point: CGPoint, in window: UIWindow) -> Pending? {
        guard Self.isOn, let current = screen() else { return nil }
        let now = Self.fingerprint(of: window)
        let name = resolve(current, in: window, print: now)
        // A new touch ends the wait for the ones before it: judge them on the
        // screen as it is now, before this touch changes anything.
        // Not within a quarter second, though: the last tap may not have drawn yet.
        for (id, item) in awaiting where Date().timeIntervalSince(item.touch.began) > 0.25 {
            judge(id, after: now, screen: name)
        }
        if !capturedThisLaunch.contains(name) {
            capturedThisLaunch.insert(name)
            saveScreenshot(of: window, as: name)
        }
        return Pending(screen: name, start: point, end: point, began: Date(), before: now, windowSize: window.bounds.size,
                       task: StudyRunner.shared.activeTaskID)
    }

    /// Taps waiting to be judged: did anything change?
    private var awaiting: [UUID: (touch: Pending, details: [String: String])] = [:]

    func touchEnded(_ touch: Pending, in window: UIWindow) {
        let duration = Date().timeIntervalSince(touch.began)
        let kind: String
        if touch.travel >= 12 {
            kind = "swipe"
        } else if duration >= 0.5 {
            kind = "hold"
        } else {
            kind = "tap"
        }
        let size = window.bounds.size
        var details: [String: String] = [
            "screen": touch.screen,
            "kind": kind,
            "x": Self.number(touch.start.x),
            "y": Self.number(touch.start.y),
            "w": Self.number(size.width),
            "h": Self.number(size.height),
            "ms": String(Int(duration * 1000)),
            "startedAt": String(Int(touch.began.timeIntervalSince1970 * 1000)),
        ]
        if let task = touch.task { details["task"] = task }
        guard kind != "swipe" else {
            details["x2"] = Self.number(touch.end.x)
            details["y2"] = Self.number(touch.end.y)
            log?.record("touch", details)
            return
        }

        // Did the tap do anything? Look again once any animation has started,
        // or sooner if another touch comes first.
        let id = UUID()
        awaiting[id] = (touch, details)
        Task { @MainActor [weak window] in
            try? await Task.sleep(for: .milliseconds(650))
            guard let window, self.awaiting[id] != nil else { return }
            let after = Self.fingerprint(of: window)
            let screen = self.screen().map { self.resolve($0, in: window, print: after, remember: false) }
            self.judge(id, after: after, screen: screen)
        }
    }

    /// A response is a new screen, a change under the finger (a pressed state,
    /// a tick), or a change across much of the screen (a sheet, a new page).
    /// Changes elsewhere are usually an earlier tap still animating.
    private func judge(_ id: UUID, after: [UInt8], screen: String?) {
        guard let (touch, recorded) = awaiting.removeValue(forKey: id) else { return }
        var details = recorded
        let all = Self.changedPixels(touch.before, after)
        let near = Self.changedPixels(touch.before, after, near: touch.start, in: touch.windowSize)
        let wide = all * 12 > max(after.count, 1)
        details["response"] = screen != touch.screen || near >= 2 || wide ? "yes" : "no"
        details["changed"] = String(near)
        log?.record("touch", details)
    }

    // MARK: - Screen names

    /// Names what's on screen. A sheet the model doesn't know about adds
    /// ".sheet"; a screen that looks nothing like its saved picture (a later
    /// step inside one screen, such as the check-in's ending) adds "~2", "~3"…
    /// so every heatmap sits on the picture its touches were made on.
    private func resolve(_ screen: Screen, in window: UIWindow, print: [UInt8], remember: Bool = true) -> String {
        var top = window.rootViewController
        var layers = 0
        while let next = top?.presentedViewController, !next.isBeingDismissed {
            top = next
            layers += 1
        }
        let base = layers > screen.presentedLayers ? screen.name + ".sheet" : screen.name
        let coarse = Self.coarse(print)
        var variants = looks[base] ?? []
        let distances = variants.map { Self.lookDistance($0, coarse) }
        if let best = distances.min(), let index = distances.firstIndex(of: best),
           best < Self.sameLook || variants.count >= Self.maxLooks {
            return index == 0 ? base : base + "~\(index + 1)"
        }
        // Checking a tap's result mid-animation: a new look, but not one to keep.
        guard remember else { return base + "~new" }
        variants.append(coarse)
        looks[base] = variants
        let url = Self.screensDirectory.appendingPathComponent("looks.json")
        try? JSONEncoder().encode(looks).write(to: url, options: .atomic)
        return variants.count == 1 ? base : base + "~\(variants.count)"
    }

    /// The share of cells that changed clearly, under which two pictures are
    /// one screen. Measured: a picked mood or symptom changes about 1%; two
    /// different screens, 14% or more.
    static let sameLook = 0.08
    /// Past this, a screen's touches go to its nearest look (long scrolling pages).
    static let maxLooks = 6

    static func lookDistance(_ a: [UInt8], _ b: [UInt8]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 1 }
        let changed = a.indices.filter { abs(Int(a[$0]) - Int(b[$0])) > 12 }.count
        return Double(changed) / Double(a.count)
    }

    /// 15 × 27 averages of the 75 × 162 fingerprint.
    static func coarse(_ print: [UInt8], columns: Int = 75, rows: Int = 162) -> [UInt8] {
        guard print.count == columns * rows else { return [] }
        var out = [UInt8](repeating: 0, count: 15 * 27)
        for cy in 0..<27 {
            for cx in 0..<15 {
                var total = 0
                for y in (cy * 6)..<(cy * 6 + 6) {
                    for x in (cx * 5)..<(cx * 5 + 5) { total += Int(print[y * columns + x]) }
                }
                out[cy * 15 + cx] = UInt8(total / 30)
            }
        }
        return out
    }

    // MARK: - Pictures

    private func saveScreenshot(of window: UIWindow, as name: String) {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        guard let data = image.jpegData(compressionQuality: 0.72) else { return }
        try? data.write(to: Self.screensDirectory.appendingPathComponent(name + ".jpg"), options: .atomic)
    }

    /// A small grey picture of the view, one byte a pixel.
    static func fingerprint(of view: UIView, columns: Int = 75, rows: Int = 162) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: columns * rows)
        let size = CGSize(width: columns, height: rows)
        pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: columns, height: rows, bitsPerComponent: 8,
                bytesPerRow: columns, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return }
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: 1, y: -1)
            UIGraphicsPushContext(context)
            view.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: false)
            UIGraphicsPopContext()
        }
        return pixels
    }

    /// Pixels that changed: a pressed state, a tick or a new screen shows up here.
    /// Only within about a fingertip and a half (44 pt) of the touch.
    static func changedPixels(
        _ a: [UInt8], _ b: [UInt8], near point: CGPoint, in size: CGSize,
        columns: Int = 75, rows: Int = 162
    ) -> Int {
        guard a.count == b.count, a.count == columns * rows, size.width > 0, size.height > 0 else { return 0 }
        let cx = Int(point.x / size.width * CGFloat(columns))
        let cy = Int(point.y / size.height * CGFloat(rows))
        let reach = Int(44 / size.width * CGFloat(columns)) + 1
        var changed = 0
        for y in max(0, cy - reach)..<min(rows, cy + reach + 1) {
            for x in max(0, cx - reach)..<min(columns, cx + reach + 1) {
                let index = y * columns + x
                if abs(Int(a[index]) - Int(b[index])) > 4 { changed += 1 }
            }
        }
        return changed
    }

    static func changedPixels(_ a: [UInt8], _ b: [UInt8]) -> Int {
        guard a.count == b.count else { return a.count }
        var changed = 0
        for index in a.indices where abs(Int(a[index]) - Int(b[index])) > 4 { changed += 1 }
        return changed
    }

    private static func number(_ value: CGFloat) -> String {
        String(format: "%.1f", value)
    }
}

// MARK: - The window's observer

/// Watches every touch on the window without ever claiming one, so buttons,
/// scrolling and the AR views behave exactly as before.
final class TouchObserver: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private var pending: [ObjectIdentifier: TapRecorder.Pending] = [:]

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let window = view as? UIWindow else { return }
        for touch in touches {
            if let started = TapRecorder.shared.touchBegan(at: touch.location(in: window), in: window) {
                pending[ObjectIdentifier(touch)] = started
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let window = view else { return }
        for touch in touches {
            let id = ObjectIdentifier(touch)
            guard var item = pending[id] else { continue }
            let point = touch.location(in: window)
            item.travel = max(item.travel, hypot(point.x - item.start.x, point.y - item.start.y))
            item.end = point
            pending[id] = item
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        finish(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        // A scroll view takes over a touch by cancelling it: still a real touch.
        finish(touches)
    }

    private func finish(_ touches: Set<UITouch>) {
        guard let window = view as? UIWindow else { return }
        for touch in touches {
            let id = ObjectIdentifier(touch)
            guard var item = pending.removeValue(forKey: id) else { continue }
            let point = touch.location(in: window)
            item.travel = max(item.travel, hypot(point.x - item.start.x, point.y - item.start.y))
            item.end = point
            TapRecorder.shared.touchEnded(item, in: window)
        }
        if pending.isEmpty {
            // Never recognises: fail once every finger is up, so it resets.
            state = .failed
        }
    }

    override func reset() {
        super.reset()
        pending = [:]
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        true
    }
}

/// Puts the observer on the app's window. Lives in `RootView`'s background.
struct TapRecorderInstaller: UIViewRepresentable {
    let model: OnboardingModel

    func makeUIView(context: Context) -> InstallerView {
        TapRecorder.shared.log = model.log
        TapRecorder.shared.screen = { [weak model] in model?.tapScreen }
        let view = InstallerView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: InstallerView, context: Context) {}

    final class InstallerView: UIView {
        private var observer: TouchObserver?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window, observer?.view !== window else { return }
            if let observer { observer.view?.removeGestureRecognizer(observer) }
            let added = TouchObserver(target: nil, action: nil)
            window.addGestureRecognizer(added)
            observer = added
        }
    }
}

// MARK: - Screen names from the model

extension OnboardingModel {
    /// The heatmap's name for what is on screen, e.g. "medicationPills",
    /// "home.today", "home.refill.pickedUp" or "scan.arDose.kitchen".
    var tapScreen: TapRecorder.Screen? {
        if isDebugMenuPresented { return nil }
        if isScanPresented {
            if isRoomsListPresented { return .init(name: "scan.roomsList", presentedLayers: 2) }
            if isRoutineEditorPresented { return .init(name: "scan.routineEditor", presentedLayers: 2) }
            if isAnchorQuestionPresented { return .init(name: "scan.anchorQuestion", presentedLayers: 2) }
            let stage = switch scanStage {
            case .scanning: "scanning"
            case .confirm(let room): "confirm.\(room.rawValue)"
            case .arRoutine(let room): "arRoutine.\(room.rawValue)"
            case .arDose(let room): "arDose.\(room.rawValue)"
            }
            return .init(name: "scan." + stage, presentedLayers: 1)
        }
        if checkInRequest != nil { return .init(name: "checkIn", presentedLayers: 1) }
        if isRoutineEditorPresented { return .init(name: "routineEditor", presentedLayers: 1) }
        if isAnchorQuestionPresented { return .init(name: "anchorQuestion", presentedLayers: 1) }

        let route = currentRoute
        guard route == .home else { return .init(name: route.rawValue, presentedLayers: 0) }
        if isContactSetupPresented { return .init(name: "contactSetup", presentedLayers: 1) }
        if isRefillSetupPresented { return .init(name: "refillSetup", presentedLayers: 1) }
        if let refillSheet { return .init(name: "home.refill." + refillSheet.rawValue, presentedLayers: 1) }
        if let contactSheet { return .init(name: "home.contact." + contactSheet.rawValue, presentedLayers: 1) }
        return .init(name: "home." + TapRecorder.shared.homeTab, presentedLayers: 0)
    }
}
