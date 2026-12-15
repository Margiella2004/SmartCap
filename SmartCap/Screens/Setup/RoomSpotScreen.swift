import AchooDesignSystem
import SwiftUI

/// "Where to keep it", after the routine: one generic room in 3D, the
/// routine's room, with the bottle on the recommended surface. That piece of
/// furniture is lavender and the heading names it in purple; tapping another
/// surface (each has a soft dot) hops the bottle over and both follow. Then
/// one line of why, and Next. Nothing to confirm: the person puts the
/// bottle there themselves. The room comes from the step closest to the dose,
/// skipping the bathroom because steam isn't good for pills. For the edge
/// cases, "I keep it somewhere else" takes their own words instead.
struct RoomSpotScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var writesNote = false
    /// The surface holding the bottle. `nil` is the recommended one.
    @State private var chosen: String?

    var body: some View {
        let suggestion = model.roomRecommendation
        let room = GenericRoom.forKind(suggestion.room)
        let surface = room.surface(named: chosen ?? model.setup.bottleSurface).name

        VStack(spacing: 0) {
            RoomSpotSceneView(room: room, selected: surface) { chosen = $0 }
                .frame(maxWidth: .infinity)
                .frame(height: 340)
                .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .padding(.top, BrandSpace.page + BrandSpace.small)

            OnboardingTitle(
                title: "Keep it",
                message: Self.line(suggestion),
                highlight: "on the \(surface)"
            )
            .animation(DS.Motion.fadeQuick, value: surface)
            .padding(.top, BrandSpace.page)

            Spacer(minLength: BrandSpace.page)

            VStack(spacing: BrandSpace.micro) {
                PrimaryButton("Next") {
                    model.setup.bottleSurface = surface
                    model.advanceSetup()
                }
                    .accessibilityIdentifier("roomSpot.next")
                PlainTextButton("I keep it somewhere else", color: DS.Colour.inkSecondary) { writesNote = true }
                    .accessibilityIdentifier("roomSpot.elsewhere")
            }
            .padding(.bottom, BrandSpace.tight)
        }
        .sheet(isPresented: $writesNote) {
            SpotNoteSheet(initial: model.setup.bottleSpotNote ?? "") { note in
                writesNote = false
                Task {
                    try? await Task.sleep(for: .seconds(0.35))
                    model.saveBottleSpotNote(note)
                }
            } onClose: {
                writesNote = false
            }
            .fittedSheet()
        }
        .padding(.horizontal, Metrics.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
    }

    /// One short line: which room, and why.
    static func line(_ suggestion: RoomRecommendation) -> String {
        let room = suggestion.room.possessivePhrase
        if suggestion.skippedBathroom {
            return "Bathrooms get steamy, so it's in \(room) instead."
        }
        guard let stop = suggestion.stop else {
            return "It's in \(room), where you'll see it every day."
        }
        return "It's in \(room), where you \(stop.item.verbPhrase), \(dosePositionPhrase(offset: stop.offset)) your dose."
    }
}

/// "Where do you keep it?": a short note in their own words.
struct SpotNoteSheet: View {
    let initial: String
    let onSave: (String) -> Void
    let onClose: () -> Void

    static let limit = 40
    @State private var note = ""
    @FocusState private var focused: Bool

    var body: some View {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        SheetLayout(title: "Where do you keep it?", onClose: onClose) {
            TextField("e.g. In my backpack", text: $note)
                .achooTypography(BrandType.body)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit { if !trimmed.isEmpty { onSave(trimmed) } }
                .padding(BrandSpace.medium)
                .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder) }
                .padding(.top, BrandSpace.medium)
                .onChange(of: note) { _, text in
                    if text.count > Self.limit { note = String(text.prefix(Self.limit)) }
                }
                .accessibilityIdentifier("spotNote.field")
        } buttons: {
            PrimaryButton("Save") { onSave(trimmed) }
                .disabled(trimmed.isEmpty)
                .accessibilityIdentifier("spotNote.save")
        }
        .onAppear {
            note = initial
            focused = true
        }
    }
}
