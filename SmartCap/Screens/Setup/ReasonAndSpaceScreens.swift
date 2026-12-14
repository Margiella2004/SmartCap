import AchooDesignSystem
import SwiftUI

/// "Your reason" (Part 11.1). Optional, kept on the phone, shown on hard days.
struct ReasonScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var text = ""
    @FocusState private var isFocused: Bool

    private static let starters = [
        "To feel like myself again", "For my family", "To sleep better",
        "To enjoy things again", "To get through school/work",
    ]

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        StepScreen(
            art: ArtName.reason,
            title: "What's one reason you're taking this?",
            message: "Just for you. We'll show it on hard days."
        ) {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                VStack(alignment: .trailing, spacing: 4) {
                    TextField("Your reason", text: $text, axis: .vertical)
                        .lineLimit(3...5)
                        .achooTypography(BrandType.body)
                        .tint(DS.Colour.ink)
                        .focused($isFocused)
                        .accessibilityLabel("Your reason")
                    Text("\(text.count)/\(SetupState.reasonLimit)")
                        .achooTypography(BrandType.footnote)
                        .foregroundStyle(DS.Colour.inkSecondary)
                        .monospacedDigit()
                        .accessibilityLabel("\(text.count) of \(SetupState.reasonLimit) characters")
                }
                .padding(BrandSpace.medium)
                .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                        .strokeBorder(isFocused ? DS.Colour.ink : DS.Colour.line, lineWidth: isFocused ? 2 : 1)
                }

                FlowLayout(spacing: BrandSpace.tight) {
                    ForEach(Self.starters, id: \.self) { starter in
                        ChoiceChip(title: starter, isSelected: trimmed == starter) { text = starter }
                    }
                }
                .padding(.top, BrandSpace.tight)
            }
        } footer: {
            PrimaryButton("Save") {
                model.setReason(trimmed)
                model.log.record("reason_saved")
                model.advance()
            }
            .disabled(trimmed.isEmpty)
            LinkButton("Skip") {
                model.setReason(nil)
                model.log.record("reason_skipped")
                model.advance()
            }
        }
        .onAppear { text = model.setup.reason ?? "" }
        .onChange(of: text) { _, value in
            if value.count > SetupState.reasonLimit { text = String(value.prefix(SetupState.reasonLimit)) }
        }
    }
}

/// "Your space". The kind of place decides the rooms offered in the routine
/// and which 3D model the scan builds.
struct SpaceTypeScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var otherText = ""

    private var choice: SpaceType.Choice? { model.setup.spaceType?.choice }

    var body: some View {
        // Until one is picked, the illustration shows the apartment.
        let shown = model.setup.spaceType ?? .apartment
        let space = shown.model

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                OnboardingTitle(title: "What kind of place do you live in?")

                ScanMiniSpaceView(
                    space: space,
                    built: space.rooms.map(\.kind),
                    currentRoom: nil,
                    progress: 0,
                    isTurning: true,
                    summary: shown.choice == .dorm ? "A dorm room with a bathroom" : "A small apartment"
                )
                .frame(height: 200)
                .frame(maxWidth: .infinity)
                .id(shown.choice == .dorm)
                .transition(.opacity)
                .padding(.vertical, BrandSpace.small)

                VStack(spacing: 12) {
                    ForEach(SpaceType.Choice.allCases) { option in
                        SelectableRow(title: option.title, isSelected: choice == option) {
                            Haptics.play(.select)
                            withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.easeInOut(0.4)) {
                                select(option)
                            }
                        }
                    }
                    if choice == .other {
                        TextField("Describe it (optional)", text: $otherText)
                            .achooTypography(BrandType.body)
                            .tint(DS.Colour.ink)
                            .padding(.horizontal, BrandSpace.medium)
                            .frame(minHeight: BrandSize.touch)
                            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder)
                            }
                            .transition(.opacity)
                            .onChange(of: otherText) { _, value in
                                model.selectSpaceType(.other(value.isEmpty ? nil : value))
                            }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton("Continue") { model.advance() }
                    .disabled(model.setup.spaceType == nil)
            }
        }
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
        .onAppear {
            if case .other(let text) = model.setup.spaceType { otherText = text ?? "" }
        }
    }

    private func select(_ option: SpaceType.Choice) {
        switch option {
        case .dorm: model.selectSpaceType(.dorm)
        case .apartment: model.selectSpaceType(.apartment)
        case .house: model.selectSpaceType(.house)
        case .other: model.selectSpaceType(.other(otherText.isEmpty ? nil : otherText))
        }
        model.log.record("space_type", ["type": option.rawValue])
    }
}
