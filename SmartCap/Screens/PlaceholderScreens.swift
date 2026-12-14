import AchooDesignSystem
import SwiftUI

// These were the milestone 1 stand-ins for the bottle's spot. They are real
// screens now: the recommended spot (L1) and the "put it there" instruction (L3).
// The old L2 stand-in, "Choose a different spot", is the 3D space in SpaceScreen.

/// L1. The best spot, and the other spots under it. The model looks into the
/// room of whichever one is selected, with that surface lit up and the bottle on
/// it. The best spot is selected to begin with.
struct RecommendedSpotScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var selectedID: String?

    var body: some View {
        let options = model.spotOptions

        if let best = options.first, let space = model.space {
            let selected = options.first { $0.object.id == selectedID } ?? best

            IllustratedScreen(
                title: "The best spot is the \(best.object.displayName)",
                message: best.reason(for: model.doseTime),
                illustrationHeight: 0.3
            ) {
                SpotPreview(space: space, objectID: selected.object.id)
            } content: {
                VStack(alignment: .leading, spacing: 0) {
                    SpotRow(option: best, isBest: true, isSelected: selected == best) {
                        select(best)
                    }
                    if options.count > 1 {
                        HelperText("Other spots")
                            .padding(.top, 22)
                            .padding(.bottom, 2)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(options.dropFirst(), id: \.object.id) { option in
                            SpotRow(option: option, isBest: false, isSelected: selected == option) {
                                select(option)
                            }
                        }
                    }
                }
            } footer: {
                PrimaryButton("Use this spot") { model.useSpot(selected.object.id) }
                LinkButton("Place it in the 3D space") { model.chooseDifferentSpot() }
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

    private func select(_ option: SpotRecommendation) {
        selectedID = option.object.id
        Haptics.play(.select)
    }
}

/// One spot in the list: the surface, where it is and why, and a tick on the
/// selected one.
private struct SpotRow: View {
    @Environment(\.palette) private var palette
    let option: SpotRecommendation
    let isBest: Bool
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(option.object.titleName)
                            .achooTypography(BrandType.searchLabel)
                            .fontWeight(isSelected ? .semibold : .regular)
                        if isBest {
                            Text("Best spot")
                                .achooTypography(BrandType.badge)
                                .foregroundStyle(palette.ink)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(palette.selection, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                        }
                    }
                    Text(option.summary)
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(palette.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 12)
                Image(systemName: "checkmark")
                    .achooTypography(BrandType.fieldValue)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(palette.ink)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            Rectangle().fill(palette.hairline).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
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
            PrimaryButton("It's there") { model.bottleIsThere(true) }
            LinkButton("Later") { model.bottleIsThere(false) }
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
