import AchooDesignSystem
import SwiftUI

/// F. Scan your space?
struct ScanChoiceScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var wantsScan = true

    var body: some View {
        Screen(title: "Find the best spot for your medication") {
            VStack(spacing: Metrics.rowSpacing) {
                ChoiceCard(
                    title: "Scan your space",
                    detail: "Walk your routine once. We'll map your rooms, you'll pin your routine, and we'll show you the best spot.",
                    isSelected: wantsScan
                ) {
                    wantsScan = true
                }
                ChoiceCard(
                    title: "Skip the scan",
                    detail: "We'll suggest a room based on your routine.",
                    isSelected: !wantsScan
                ) {
                    wantsScan = false
                }
            }
        } footer: {
            PrimaryButton("Continue") {
                if wantsScan {
                    model.chooseScan()
                } else {
                    model.skipScan()
                }
            }
        }
    }
}

/// The same gesture and selection as the setup rows, with a supporting line of copy.
private struct ChoiceCard: View {
    let title: String
    let detail: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            action()
            Haptics.play(.select)
        } label: {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(DS.Colour.ink)
                    Text(detail)
                        .achooTypography(BrandType.guidance)
                        .foregroundStyle(DS.Colour.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: BrandSpace.tight)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(DS.Colour.ink)
                    .accessibilityHidden(true)
            }
            .padding(.leading, 16)
            .padding(.trailing, 18)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
            .background(
                isSelected ? BrandColor.successSurface : DS.Colour.card,
                in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .animation(.cap, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// G. The skip path: a room, chosen from the routine alone.
struct RoomSuggestionScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let suggestion = model.roomRecommendation
        let copy = model.roomSuggestionCopy

        IllustratedScreen(
            title: copy?.title ?? suggestion.title(),
            message: copy?.body ?? suggestion.message(for: model.doseTime),
            illustrationHeight: 0.34
        ) {
            RoomOutlineArt()
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
        } content: {
            EmptyView()
        } footer: {
            PrimaryButton("Save this spot") { model.saveSuggestedRoom() }
            LinkButton("Scan my space instead") { model.chooseScan() }
        }
    }
}

/// H1. Get ready. Teaches the walk before the camera opens.
struct ScanReadyScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        IllustratedScreen(title: "Get ready", illustrationHeight: 0.34) {
            WalkthroughArt(space: model.scanPreview, rooms: model.scanRooms)
                .padding(.horizontal, 8)
                .padding(.vertical, 12)
        } content: {
            VStack(alignment: .leading, spacing: 16) {
                IconRow(systemImage: "lightbulb", text: "Turn on the lights")
                IconRow(systemImage: "figure.walk", text: "Walk slowly, like you normally would")
                IconRow(systemImage: "person.2.slash", text: "Keep people and pets out of view")
            }
        } footer: {
            PrimaryButton("Next") { model.advance() }
        }
    }
}

/// H2. Hold it like this. Teaches the motion, then opens the camera.
struct ScanHoldScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var isStarting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                AchooText("Hold it like this", BrandType.hero, color: DS.Colour.ink)
                    .accessibilityAddTraits(.isHeader)
                PhonePanArt()
                    .frame(height: 265)
                    .frame(maxWidth: .infinity)
                AchooText(
                    "Hold your phone upright and slowly pan across each room, including the floor and furniture.",
                    BrandType.lead, color: DS.Colour.ink
                )
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { AchooBackdrop(.workflow) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
            PrimaryButton("Start scanning") {
                guard !isStarting else { return }
                isStarting = true
                Task {
                    await model.requestCameraThenStartScan()
                    isStarting = false
                }
            }
            }
        }
    }
}

/// H5. The scan is complete: the fully built model, then on to the recommended
/// spot. This took the place of the scan's "That's everything" state and of the
/// "Mapping your space" checklist; the space is built here as the screen opens.
struct ScanCompleteScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let space = model.space ?? model.scanPreview

        IllustratedScreen(
            title: "Your space is ready",
            message: "Here's your home, room by room. Next, we'll suggest a spot for your bottle.",
            illustrationHeight: 0.46
        ) {
            ScanMiniSpaceView(
                space: space,
                built: space.rooms.map(\.kind),
                currentRoom: nil,
                progress: 1,
                isTurning: true,
                summary: "All rooms mapped"
            )
        } content: {
            EmptyView()
        } footer: {
            PrimaryButton("Continue") { model.advance() }
        }
        .task {
            await model.buildSpace()
        }
    }
}
