import SwiftUI
import UIKit

// Prototype only: pictures of each screen for the app map, like frames on a
// Figma canvas. They are real captures of the app, not drawings: "Capture
// screens" on the map opens every box in turn and photographs it, and opening
// a single box from the map refreshes that box's picture. Stored as JPEGs in
// Documents/app-map, so they survive relaunches; capture again after a change.

enum MapShots {
    /// How long a screen gets to appear and settle before its picture is taken.
    static let settle: Duration = .milliseconds(1600)

    private static var folder: URL {
        URL.documentsDirectory.appending(path: "app-map")
    }

    /// Written when a full capture finishes, so a script can wait for it.
    private static var doneMarker: URL { folder.appending(path: "done.txt") }

    static func clearDone() {
        try? FileManager.default.removeItem(at: doneMarker)
    }

    static func markDone(count: Int) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? "\(count) screens\n".write(to: doneMarker, atomically: true, encoding: .utf8)
    }

    static func url(for id: String) -> URL {
        let safe = id.map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
        return folder.appending(path: "\(safe).jpg")
    }

    static func load(_ id: String) -> UIImage? {
        UIImage(contentsOfFile: url(for: id).path())
    }

    /// When the picture was taken, for the map's "captured" line.
    static func date(_ id: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url(for: id).path()))?[.modificationDate] as? Date
    }

    /// Photographs the whole window, sheets and covers included, and saves it.
    @MainActor
    static func capture(_ id: String) {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) else { return }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        guard let data = image.jpegData(compressionQuality: 0.8) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: url(for: id))
    }
}

/// A screen's picture on the map, shaped like a phone. Shows a dashed frame
/// until the screen has been captured.
struct MapShotFrame: View {
    let image: UIImage?
    var width: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: width * 0.09, style: .continuous)
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "camera")
                        .font(.system(size: 18))
                    Text("Not captured yet")
                        .achooTypography(BrandType.footnote)
                }
                .foregroundStyle(DS.Colour.inkTertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(BrandColor.paper)
            }
        }
        .frame(width: width, height: width * 2.165)
        .clipShape(shape)
        .overlay {
            if image == nil {
                shape.strokeBorder(BrandColor.cardBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            } else {
                shape.strokeBorder(BrandColor.cardBorder)
            }
        }
        .accessibilityHidden(true)
    }
}
