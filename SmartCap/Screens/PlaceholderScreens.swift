import SwiftUI

// These were the milestone 1 stand-ins for the bottle's spot. They are real
// screens now: the recommended spot (L1) and the "put it there" instruction (L3).
// The old L2 stand-in, "Choose a different spot", is the 3D space in SpaceScreen.

/// L1. One recommended surface: the model looking into its room, the surface lit
/// up with the bottle on it, and one sentence saying why, from the routine.
struct RecommendedSpotScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        if let recommendation = model.spotRecommendation, let space = model.space {
            IllustratedScreen(
                title: recommendation.title(),
                message: recommendation.reason(for: model.doseTime),
                illustrationHeight: 0.42
            ) {
                SpotPreview(space: space, objectID: recommendation.object.id)
            } content: {
                EmptyView()
            } footer: {
                PrimaryButton("Use this spot") { model.useRecommendedSpot() }
                LinkButton("Choose a different spot") { model.chooseDifferentSpot() }
            }
        } else {
            // Every surface in the space carries a heat or humidity warning.
            Screen(
                title: "Choose a spot for your bottle",
                message: "We couldn't find a surface away from heat and steam, so this one is up to you."
            ) {
                PrimaryButton("Choose a spot") { model.chooseDifferentSpot() }
            }
        }
    }
}

/// L3. Go and put the bottle there. The words come from the surface that was
/// chosen, whichever screen chose it.
struct PlaceBottleScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        IllustratedScreen(
            title: model.placementInstruction,
            message: "Go put it there now, so it's ready for \(nextDose).",
            illustrationHeight: 0.42
        ) {
            if let spot = model.chosenSpot, let space = model.space {
                SpotPreview(space: space, objectID: spot.id)
            } else {
                RoomOutlineArt()
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
        } content: {
            EmptyView()
        } footer: {
            PrimaryButton("It's there") { model.advance() }
        }
    }

    private var nextDose: String {
        model.doseTime == .morning ? "tomorrow morning" : "your next \(model.doseTime.noun) dose"
    }
}

/// A still view of the 3D model: one room framed, one surface lit up, and the
/// bottle standing on it. Nothing here can be touched.
struct SpotPreview: View {
    let space: SpaceModel
    let objectID: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var controller: SpaceSceneController?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let controller {
                    SpaceSceneView(controller: controller)
                }
            }
            .onChange(of: proxy.size, initial: true) { _, size in
                guard size.width > 0, size.height > 0 else { return }
                let controller = self.controller ?? makeController()
                let stage = CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 8)
                controller.setViewport(size: size, overview: stage, focus: stage)
                self.controller = controller
            }
        }
        .onChange(of: objectID) { _, id in
            controller?.showSpot(id)
        }
        .onChange(of: reduceMotion) { _, isReduced in
            controller?.reduceMotion = isReduced
        }
        .onAppear { controller?.resume() }
        .onDisappear { controller?.stop() }
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isImage)
    }

    private func makeController() -> SpaceSceneController {
        let controller = SpaceSceneController(space: space)
        controller.reduceMotion = reduceMotion
        controller.showSpot(objectID)
        return controller
    }

    private var label: String {
        guard let object = space.object(objectID), let room = space.room(object.roomId) else {
            return "Your space"
        }
        return "Your \(room.name.lowercased()), with the bottle on the \(object.displayName)"
    }
}
