import AchooDesignSystem
import SwiftUI

/// Step 7, "Where does your medication fit?": drag the medication into the
/// routine. Its neighbour becomes the time anchor for the next question.
struct PlaceDoseScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let space = "placeDose"

    @State private var frames: [UUID: CGRect] = [:]
    /// The finger, while the chip is lifted.
    @State private var drag: CGPoint?
    /// The gap under the finger: how many activities come before it.
    @State private var gap: Int?
    @State private var isChoosing = false
    /// "Continue" was tapped: every row but the anchor and the dose folds away.
    @State private var isLeaving = false

    /// The rows' bounds, for the lifted chip and for knowing when the finger is off the list.
    private var listFrame: CGRect {
        model.setup.activities.compactMap { frames[$0.id] }.reduce(CGRect.null) { $0.union($1) }
    }

    var body: some View {
        let setup = model.setup
        let activities = setup.activities
        let placed = setup.dosePosition
        let isDragging = drag != nil
        let anchorId = model.timeAnchorEntry?.id
        let name = setup.medication.name ?? "Your medication"

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !isLeaving {
                    VStack(alignment: .leading, spacing: BrandSpace.medium) {
                        OnboardingTitle(
                            title: "Where does your medication fit?",
                            message: "Drag it to the moment you'd take it. Right after something you never skip works best."
                        )
                    }
                    .padding(.bottom, BrandSpace.page)
                    .transition(.opacity)
                }

                VStack(spacing: 12) {
                    ForEach(Array(activities.enumerated()), id: \.element.id) { index, entry in
                        if isDragging, gap == index { insertionLine }
                        if placed == index { doseRow(name, isLifted: isDragging) }
                        if !isLeaving || entry.id == anchorId {
                            RoutineEntryRow(entry: entry, room: setup.roomName(entry.roomId))
                                .background { frameReader(entry.id) }
                                .transition(.opacity)
                        }
                    }
                    if isDragging, gap == activities.count { insertionLine }
                    if placed == activities.count { doseRow(name, isLifted: isDragging) }
                }

                if placed != nil, !isDragging, !isLeaving, let sentence = model.dosePlacementSentence {
                    VStack(alignment: .leading, spacing: BrandSpace.tight) {
                        Text(sentence).secondaryStyle()
                        if model.isDoseAnchorInBathroom {
                            Text("Bathrooms get steamy. We'll suggest a drier spot nearby when you scan.")
                                .secondaryStyle()
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, BrandSpace.small)
                    .transition(.opacity)
                }

            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDisabled(isDragging)
        .scrollBounceBehavior(.basedOnSize)
        .onPreferenceChange(RowFrameKey.self) { frames = $0 }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                if placed == nil, !isLeaving {
                    holdingArea(name)
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .bottom)))
                }
                PrimaryButton("Continue") { leave() }
                    .disabled(placed == nil || isLeaving)
            }
            .opacity(isLeaving ? 0 : 1)
        }
        .coordinateSpace(name: Self.space)
        .overlay(alignment: .topLeading) {
            if let drag, !listFrame.isNull {
                MedicationChip(name: name)
                    .frame(width: listFrame.width)
                    .scaleEffect(reduceMotion ? 1 : 1.05)
                    .shadow(color: BrandColor.ink.opacity(0.22), radius: 14, y: 8)
                    .position(x: listFrame.midX, y: drag.y)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: gap)
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: placed)
        .animation(DS.Motion.fadeQuick, value: isDragging)
        .confirmationDialog("Place after…", isPresented: $isChoosing, titleVisibility: .visible) {
            if let first = activities.first {
                Button("Before \(first.name)") { place(at: 0) }
            }
            ForEach(Array(activities.enumerated()), id: \.element.id) { index, entry in
                Button("After \(entry.name)") { place(at: index + 1) }
            }
        }
        .onAppear { isLeaving = false }
    }

    // MARK: Parts

    private var insertionLine: some View {
        Rectangle()
            .fill(DS.Colour.ink)
            .frame(height: 2)
            .padding(.vertical, 20)
            .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .center)))
            .accessibilityHidden(true)
    }

    /// Stays in the tree while it is lifted, folded away, so the drag carries on.
    private func doseRow(_ name: String, isLifted: Bool) -> some View {
        MedicationChip(name: name)
            .onTapGesture { isChoosing = true }
            .gesture(dragGesture)
            .frame(height: isLifted ? 0 : nil)
            .opacity(isLifted ? 0 : 1)
            .padding(.vertical, isLifted ? -4 : 0)
            .accessibilityLabel("\(name), in your routine")
            .accessibilityHint("Opens a list to move it")
            .accessibilityAddTraits(.isButton)
            .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    /// The medication waits just above "Continue" until it is placed.
    private func holdingArea(_ name: String) -> some View {
        MedicationChip(name: name)
            .opacity(drag == nil ? 1 : 0)
            .onTapGesture { isChoosing = true }
            .gesture(dragGesture)
            .accessibilityLabel(name)
            .accessibilityHint("Opens a list of places in your routine")
            .accessibilityAddTraits(.isButton)
            .padding(.bottom, 2)
    }

    private func frameReader(_ id: UUID) -> some View {
        GeometryReader { proxy in
            Color.clear.preference(key: RowFrameKey.self, value: [id: proxy.frame(in: .named(Self.space))])
        }
    }

    // MARK: Dragging

    private var dragGesture: some Gesture {
        LongPressGesture(minimumDuration: 0.15)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space)))
            .onChanged { value in
                guard case .second(true, let dragValue) = value else { return }
                if drag == nil { Haptics.play(.lift) }
                guard let point = dragValue?.location ?? drag else { return }
                drag = point
                let next = gapIndex(at: point)
                if next != gap {
                    if next != nil { Haptics.play(.snap) }
                    gap = next
                }
            }
            .onEnded { _ in
                if let gap {
                    place(at: gap)
                } else if drag != nil {
                    Haptics.play(.returnToTray)
                }
                drag = nil
                gap = nil
            }
    }

    /// The gap nearest the finger, or `nil` when the finger is off the list.
    private func gapIndex(at point: CGPoint) -> Int? {
        let list = listFrame
        guard !list.isNull, point.y > list.minY - 44, point.y < list.maxY + 44 else { return nil }
        let activities = model.setup.activities
        return activities.filter { (frames[$0.id]?.midY ?? .infinity) < point.y }.count
    }

    private func place(at position: Int) {
        Haptics.play(.drop)
        model.placeDose(at: position)
        if let sentence = model.dosePlacementSentence {
            AccessibilityNotification.Announcement(sentence).post()
        }
    }

    /// The other rows fold away, the pair slides up, then the question appears
    /// in the same place.
    private func leave() {
        guard !isLeaving else { return }
        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) { isLeaving = true }
        Task { @MainActor in
            do { try await Task.sleep(for: .seconds(DS.Motion.seconds(0.45))) } catch { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { model.advance() }
        }
    }
}

/// The medication as a row: inverted, so it stands out in the routine.
struct MedicationChip: View {
    let name: String
    /// The words on the right: "Your dose", or the anchor time.
    var trailing: String? = "Your dose"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "pills")
                .font(.system(size: 18))
                .frame(width: 25, height: 25)
                .accessibilityHidden(true)
            Text(name).achooTypography(BrandType.fieldValue)
            Spacer(minLength: BrandSpace.tight)
            if let trailing {
                Text(trailing)
                    .achooTypography(BrandType.footnote)
                    .contentTransition(.numericText())
            }
        }
        .foregroundStyle(DS.Colour.inverse)
        .padding(.leading, 15)
        .padding(.trailing, 14)
        .frame(minHeight: 50)
        .background(DS.Colour.ink, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
    }
}

private struct RowFrameKey: PreferenceKey {
    static let defaultValue: [UUID: CGRect] = [:]
    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}
