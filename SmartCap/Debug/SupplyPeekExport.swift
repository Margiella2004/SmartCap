import SwiftUI

/// Prototype: `-exportSupplyPeeks YES` renders the shake card once per supply
/// state, at 3x on a clear background, into Documents/supply-peek, for
/// designing in Figma. `-showSupplyPeek YES` then shows the card on screen.
@MainActor
enum SupplyPeekExport {
    static func run(model: OnboardingModel) {
        let folder = URL.documentsDirectory.appending(path: "supply-peek")
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (index, status) in SupplyStatus.allCases.reversed().enumerated() {
            model.debugSupply(status)
            let card = SupplyPeekCard(peek: model.supplyPeek()) { _ in }
                .frame(width: 359)
                .padding(32)
            let renderer = ImageRenderer(content: card)
            renderer.scale = 3
            if let data = renderer.uiImage?.pngData() {
                let name = String(format: "%02d-%@.png", index + 1, status.rawValue)
                try? data.write(to: folder.appending(path: name))
            }
        }
        model.debugSupply(.good)
    }
}
