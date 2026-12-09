import Metal
import SceneKit
import Testing
import UIKit
@testable import SmartCap

@MainActor
@Suite("3D cap")
struct CapSceneTests {
    /// How much of a rendered frame the cap covers, 0...1.
    private func coverage(of cap: CapScene, save name: String) throws -> Double {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = cap.scene
        renderer.pointOfView = cap.cameraNode
        let image = renderer.snapshot(atTime: 0, with: CGSize(width: 300, height: 208), antialiasingMode: .none)
        if let directory = ProcessInfo.processInfo.environment["CAP_SNAPSHOT_DIR"] {
            try? image.pngData()?.write(to: URL(fileURLWithPath: directory).appendingPathComponent(name + ".png"))
        }
        let cgImage = try #require(image.cgImage)
        let width = cgImage.width, height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var covered = 0
        for index in stride(from: 3, to: pixels.count, by: 4) where pixels[index] > 200 { covered += 1 }
        return Double(covered) / Double(width * height)
    }

    @Test func theCapIsInFrameFromEveryCamera() throws {
        let cap = CapScene()
        cap.setReduceMotion(true)
        for view in CapScene.View.allCases {
            cap.fly(to: view, animated: false)
            SCNTransaction.flush()
            let share = try coverage(of: cap, save: view.rawValue)
            #expect(share > 0.08, "\(view.rawValue) shows the cap")
        }
    }

    @Test func everyToneHasBeatsAndLastsUnderASecond() {
        for tone in CapSettings.Tone.allCases {
            #expect(!TonePlayer.beats(for: tone).isEmpty)
            #expect(TonePlayer.length(of: tone) <= 1.0)
        }
        #expect(TonePlayer.beats(for: .chime).count == 3)
        #expect(TonePlayer.beats(for: .click).count == 2)
        let rising = TonePlayer.beats(for: .rising).map(\.size)
        #expect(rising == rising.sorted())
    }
}
