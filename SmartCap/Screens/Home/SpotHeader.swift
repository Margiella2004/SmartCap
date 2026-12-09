import AchooDesignSystem
import Metal
import SceneKit
import SwiftUI

/// A still picture of the bottle's spot, rendered once from the 3D model and kept.
@MainActor
enum SpotSnapshot {
    struct Picture {
        let image: UIImage
        /// Where the bottle stands, in points from the picture's top-left.
        let marker: CGPoint
    }

    private static var cache: [String: Picture] = [:]

    static func picture(space: SpaceModel, objectID: String, size: CGSize, scale: CGFloat) -> Picture? {
        let key = "\(objectID)|\(Int(size.width))x\(Int(size.height))@\(scale)"
        if let cached = cache[key] { return cached }
        guard size.width > 0, size.height > 0,
              let device = MTLCreateSystemDefaultDevice(),
              let object = space.object(objectID)
        else { return nil }

        let controller = SpaceSceneController(space: space)
        controller.reduceMotion = true
        let stage = CGRect(origin: .zero, size: size).insetBy(dx: 16, dy: 14)
        controller.setViewport(size: size, overview: stage, focus: stage)
        controller.setDisplayScale(scale)
        controller.showSpot(objectID)

        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = controller.scene
        renderer.pointOfView = controller.cameraNode
        let image = renderer.snapshot(
            atTime: 0,
            with: CGSize(width: size.width * scale, height: size.height * scale),
            antialiasingMode: .multisampling4X
        )
        let marker = controller.camera.project(object.topCentre)
        controller.stop()

        let picture = Picture(image: image, marker: marker)
        cache[key] = picture
        return picture
    }
}

/// The top of the far layout: the room, the bottle marked on its surface, and
/// the spot's name.
struct SpotHeader: View {
    let space: SpaceModel
    let objectID: String
    /// "Kitchen table", "Last seen · Kitchen table" or "You're away".
    let label: String
    var isDimmed = false

    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picture: SpotSnapshot.Picture?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                BrandColor.quiet
                if let picture {
                    Image(uiImage: picture.image)
                        .resizable()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                    PulseRing(isAnimated: !reduceMotion && !isDimmed)
                        .position(picture.marker)
                }
            }
            .opacity(isDimmed ? 0.4 : 1)
            .task(id: proxy.size) {
                picture = SpotSnapshot.picture(
                    space: space, objectID: objectID, size: proxy.size, scale: displayScale
                )
            }
        }
        .overlay(alignment: .bottomLeading) {
            Text(label)
                .achooTypography(BrandType.badge)
                .foregroundStyle(DS.Colour.ink)
                .padding(.horizontal, BrandSpace.small)
                .frame(height: 28)
                .background(DS.Colour.card, in: Capsule())
                .overlay { Capsule().strokeBorder(BrandColor.cardBorder) }
                .padding(BrandSpace.small)
                .id(label)
                .transition(.opacity)
        }
        .animation(DS.Motion.fadeQuick, value: label)
        .animation(DS.Motion.fadeQuick, value: isDimmed)
        .accessibilityElement()
        .accessibilityLabel("Your bottle's spot: \(label)")
        .accessibilityAddTraits(.isImage)
    }
}

/// A ring that grows and fades around the bottle, every 1.6 seconds.
private struct PulseRing: View {
    let isAnimated: Bool
    @State private var isExpanded = false

    var body: some View {
        ZStack {
            Circle().strokeBorder(DS.Colour.ink, lineWidth: 2)
                .frame(width: 26, height: 26)
                .scaleEffect(isExpanded ? 2.2 : 1)
                .opacity(isExpanded ? 0 : 0.7)
            Circle().strokeBorder(DS.Colour.ink, lineWidth: 2)
                .frame(width: 26, height: 26)
        }
        .onAppear { start() }
        .onChange(of: isAnimated) { start() }
        .accessibilityHidden(true)
    }

    private func start() {
        isExpanded = false
        guard isAnimated else { return }
        withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
            isExpanded = true
        }
    }
}

/// The read-only 3D view behind "Locate".
struct LocateScreen: View {
    let space: SpaceModel
    let objectID: String
    let spotName: String
    let roomName: String

    var body: some View {
        VStack(alignment: .leading, spacing: BrandSpace.medium) {
            AchooPageTitle(spotName, subtitle: "Your bottle is in the \(roomName.lowercased()).")
            SpotPreview(space: space, objectID: objectID)
                .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card))
                .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(BrandColor.cardBorder) }
        }
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, BrandSpace.tight)
        .padding(.bottom, BrandSpace.page)
        .background { AchooBackdrop(.workflow) }
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(BrandColor.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
    }
}
