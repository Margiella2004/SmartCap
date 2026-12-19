import AchooDesignSystem
import SwiftUI

/// "Add your routine": 3 to 5 things they do around the dose, each as a
/// numbered card, starting from an example day. The medication starts in a
/// tray above Confirm, and every card has a dotted "Drag your medication
/// here" slot; once it's dropped into a card it sits there, and can be
/// dragged to another card or below the list, back to the tray. Drag a
/// card by its handle (or hold anywhere on it) to reorder.
struct RoutineListScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Form: Identifiable {
        let id = UUID()
        var editing: RoutineEntry?
    }

    /// What is lifted.
    private enum Lifted: Equatable {
        case step(UUID)
        case medication
    }

    private static let space = "routineList"
    private static let medicationKey = UUID()
    private static let gap: CGFloat = 12
    /// Below the last card by this much, a dropped pill goes back to the tray.
    private static let trayReach: CGFloat = 12

    @State private var form: Form?
    @State private var removed: (entry: RoutineEntry, index: Int)?
    /// "edit" swaps each card's handle for a remove button and shows "Add".
    @State private var isEditing = false

    @State private var frames: [UUID: CGRect] = [:]
    @State private var lifted: Lifted?
    /// The frames when the drag began: the targets don't move under the finger.
    @State private var startFrames: [UUID: CGRect] = [:]
    /// The finger, and how far it was from the lifted thing's middle.
    @State private var finger: CGPoint?
    @State private var grab: CGFloat = 0
    /// A step drag: where the card would land. A medication drag: the card it would go into.
    @State private var target: Int?

    var body: some View {
        let setup = model.setup
        let activities = setup.activities
        let holder = setup.dosePosition.flatMap { $0 > 0 ? $0 - 1 : nil }
        let name = setup.medication.name ?? "your medication"
        let showsAdd = isEditing || !setup.hasEnoughActivities
        let inTray = setup.dosePosition == nil

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Once the pill is in a step, the heading says which one.
                Group {
                if let holder, activities.indices.contains(holder) {
                    OnboardingTitle(
                        title: "Take your medication with",
                        message: "Drag it to another step if that's not right.",
                        highlight: activities[holder].name.lowercased()
                    )
                } else {
                    OnboardingTitle(
                        title: "Add your routine",
                        message: "Add 3 to 5 things you usually do around when you take it. Then drag your medication into the step it goes with."
                    )
                }
                }
                .padding(.bottom, BrandSpace.page)

                if !activities.isEmpty {
                    HStack {
                        Text("Schedule")
                            .achooTypography(BrandType.section)
                            .foregroundStyle(DS.Colour.ink)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: BrandSpace.tight)
                        EditPill(isEditing: isEditing) {
                            withAnimation(DS.Motion.fadeQuick) { isEditing.toggle() }
                        }
                    }
                    .padding(.leading, 10)
                    .padding(.bottom, 4)
                }

                VStack(spacing: Self.gap) {
                    ForEach(Array(activities.enumerated()), id: \.element.id) { index, entry in
                        stepRow(entry, index: index, medication: holder == index ? name : nil, showsSlot: inTray)
                    }
                    // No steps yet: the medication waits on its own.
                    if activities.isEmpty, setup.dosePosition != nil {
                        RoutineMedicationBar(name: name)
                    }
                }

                if showsAdd {
                    Group {
                        if setup.canAddActivity {
                            DashedCard(height: 78, action: { form = Form() }) {
                                HStack(spacing: BrandSpace.small) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 16, weight: .regular))
                                        .accessibilityHidden(true)
                                    Text("Add new routine").achooTypography(BrandType.fieldValue)
                                }
                            }
                        } else {
                            Text("That's plenty for now")
                                .secondaryStyle()
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, BrandSpace.small)
                        }
                    }
                    .padding(.leading, RoutineStepCard.column)
                    .padding(.top, Self.gap)
                    .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDisabled(lifted != nil)
        .scrollBounceBehavior(.basedOnSize)
        .onAppear { model.ensureDoseInRoutine() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                if inTray, !activities.isEmpty {
                    tray(name)
                        .padding(.bottom, 8)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                if !setup.hasEnoughActivities {
                    Text("Add at least 3").captionStyle()
                } else if inTray {
                    Text("Drag your medication into a step").captionStyle()
                }
                PrimaryButton("Confirm") { model.advance() }
                    .disabled(!setup.hasEnoughActivities || inTray)
            }
        }
        .onPreferenceChange(CardFrameKey.self) { frames = $0 }
        .coordinateSpace(name: Self.space)
        .overlay(alignment: .topLeading) { liftedCopy(activities: activities, holder: holder, name: name) }
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: target)
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: setup.routine)
        .animation(DS.Motion.fadeQuick, value: lifted)
        .animation(DS.Motion.fadeQuick, value: showsAdd)
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: inTray)
        .overlay(alignment: .bottom) {
            if let removed {
                undoBar(removed).padding(.bottom, 120)
            }
        }
        .animation(DS.Motion.fadeIn, value: removed?.entry.id)
        .task(id: removed?.entry.id) {
            guard removed != nil else { return }
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            removed = nil
        }
        .sheet(item: $form) { form in
            AddRoutineSheet(editing: form.editing) {
                Haptics.play(.success)
            }
            .environment(model)
        }
    }

    // MARK: Rows

    /// The medication waiting to be placed, above Confirm.
    private func tray(_ name: String) -> some View {
        RoutineMedicationBar(name: name)
            .opacity(lifted == .medication ? 0 : 1)
            .background {
                if lifted == .medication {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(BrandColor.accent.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                }
            }
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: CardFrameKey.self,
                                           value: [Self.medicationKey: proxy.frame(in: .named(Self.space))])
                }
            }
            .highPriorityGesture(handleDrag(.medication))
            .accessibilityHint("Drag into a step, or choose a step's space")
    }

    private func stepRow(_ entry: RoutineEntry, index: Int, medication: String?, showsSlot: Bool) -> some View {
        let isLifted = lifted == .step(entry.id)
        let isTarget = lifted == .medication && target == index
        let medicationLifted = lifted == .medication

        return RoutineStepCard(
            entry: entry,
            order: index + 1,
            medication: medication,
            medicationIsLifted: medicationLifted,
            isTarget: isTarget,
            showsSlot: showsSlot,
            onSlotTap: { dropMedication(into: index) },
            onRemove: isEditing ? { remove(entry) } : nil,
            medicationGesture: AnyGesture(handleDrag(.medication).map { _ in () }),
            handleGesture: AnyGesture(handleDrag(.step(entry.id)).map { _ in () })
        )
        .background { frameReader(entry.id) }
        .opacity(isLifted ? 0 : 1)
        .offset(y: stepOffset(index))
        .contentShape(Rectangle())
        .onTapGesture { if lifted == nil { form = Form(editing: entry) } }
        .gesture(dragGesture(.step(entry.id)))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Edits this step. Hold and drag to move it.")
        .accessibilityActions {
            if medication == nil {
                Button("Take your medication with \(entry.name)") { dropMedication(into: index) }
            }
        }
    }

    /// The lifted card or medication, following the finger.
    @ViewBuilder
    private func liftedCopy(activities: [RoutineEntry], holder: Int?, name: String) -> some View {
        if let lifted, let finger {
            switch lifted {
            case .step(let id):
                if let index = activities.firstIndex(where: { $0.id == id }), let frame = startFrames[id] {
                    RoutineStepCard(
                        entry: activities[index], order: index + 1,
                        medication: holder == index ? name : nil,
                        showsSlot: holder == nil
                    )
                    .frame(width: frame.width)
                    .scaleEffect(reduceMotion ? 1 : 1.03)
                    .shadow(color: BrandColor.ink.opacity(0.18), radius: 16, y: 8)
                    .position(x: frame.midX, y: finger.y - grab)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            case .medication:
                if let frame = startFrames[Self.medicationKey] {
                    RoutineMedicationBar(name: name)
                        .frame(width: frame.width)
                        .scaleEffect(reduceMotion ? 1 : 1.04)
                        .shadow(color: BrandColor.ink.opacity(0.2), radius: 14, y: 8)
                        .position(x: frame.midX, y: finger.y - grab)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private func frameReader(_ id: UUID) -> some View {
        GeometryReader { proxy in
            Color.clear.preference(key: CardFrameKey.self, value: [id: proxy.frame(in: .named(Self.space))])
        }
    }

    // MARK: Dragging

    /// While a card is lifted, the cards between where it was and where it
    /// would land slide over to make room.
    private func stepOffset(_ index: Int) -> CGFloat {
        guard case .step(let id) = lifted, let target,
              let source = model.setup.activities.firstIndex(where: { $0.id == id }),
              index != source, let height = startFrames[id]?.height else { return 0 }
        let shift = height + Self.gap
        if source < target, index > source, index <= target { return -shift }
        if source > target, index >= target, index < source { return shift }
        return 0
    }

    /// Hold, then drag: anywhere on a card, so a plain swipe still scrolls.
    private func dragGesture(_ thing: Lifted) -> some Gesture {
        LongPressGesture(minimumDuration: 0.2)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space)))
            .onChanged { value in
                guard case .second(true, let dragValue) = value, let dragValue else { return }
                dragChanged(thing, start: dragValue.startLocation, location: dragValue.location)
            }
            .onEnded { _ in dragEnded(thing) }
    }

    /// Drag straight away: the ≡ handle and the medication, which are only for moving.
    private func handleDrag(_ thing: Lifted) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named(Self.space))
            .onChanged { value in dragChanged(thing, start: value.startLocation, location: value.location) }
            .onEnded { _ in dragEnded(thing) }
    }

    private func dragChanged(_ thing: Lifted, start: CGPoint, location: CGPoint) {
        if lifted == nil {
            // The medication's own gesture wins over its card's.
            if case .step = thing, isMedicationTouch(start) { return }
            startFrames = frames
            let key: UUID
            switch thing {
            case .step(let id): key = id
            case .medication: key = Self.medicationKey
            }
            grab = start.y - (frames[key]?.midY ?? start.y)
            lifted = thing
            Haptics.play(.lift)
        }
        guard lifted == thing else { return }
        finger = location
        let next = targetIndex(for: thing, at: location.y - grab)
        if next != target {
            if next != nil { Haptics.play(.snap) }
            target = next
        }
    }

    private func dragEnded(_ thing: Lifted) {
        guard lifted == thing else { return }
        finish(thing)
    }

    private func isMedicationTouch(_ point: CGPoint) -> Bool {
        frames[Self.medicationKey]?.insetBy(dx: 0, dy: -4).contains(point) ?? false
    }

    private func targetIndex(for thing: Lifted, at y: CGFloat) -> Int? {
        let activities = model.setup.activities
        let cards = activities.compactMap { startFrames[$0.id] }
        guard cards.count == activities.count, let first = cards.first, let last = cards.last else { return nil }
        switch thing {
        case .step(let id):
            let others = activities.enumerated().filter { $0.element.id != id }
            return others.filter { (startFrames[$0.element.id]?.midY ?? .infinity) < y }.count
        case .medication:
            guard y > first.minY - 40, y < last.maxY + Self.trayReach else { return nil }
            // The card under the finger, or the nearest one.
            return cards.enumerated().min { abs($0.element.midY - y) < abs($1.element.midY - y) }?.offset
        }
    }

    private func finish(_ thing: Lifted) {
        let landing = target
        var transaction = Transaction()
        transaction.disablesAnimations = true
        switch thing {
        case .step(let id):
            withTransaction(transaction) {
                if let landing, let source = model.setup.activities.firstIndex(where: { $0.id == id }), landing != source {
                    model.moveStep(from: source, to: landing)
                }
                lifted = nil
                target = nil
                finger = nil
            }
            Haptics.play(.drop)
        case .medication:
            let releasedAt = finger.map { $0.y - grab }
            let listBottom = model.setup.activities.compactMap { startFrames[$0.id]?.maxY }.max()
            lifted = nil
            target = nil
            finger = nil
            if let landing {
                dropMedication(into: landing)
            } else {
                // Let go below the list: back to the tray.
                if let releasedAt, let listBottom, releasedAt >= listBottom + Self.trayReach {
                    model.unplaceDose()
                }
                Haptics.play(.returnToTray)
            }
        }
    }

    private func dropMedication(into index: Int) {
        Haptics.play(.drop)
        model.placeDose(at: index + 1)
        let step = model.setup.activities.indices.contains(index) ? model.setup.activities[index].name : ""
        AccessibilityNotification.Announcement("You'll take it with \(step)").post()
    }

    private func remove(_ entry: RoutineEntry) {
        removed = model.removeActivity(entry.id)
        if model.setup.activities.isEmpty { isEditing = false }
    }

    private func undoBar(_ item: (entry: RoutineEntry, index: Int)) -> some View {
        HStack(spacing: BrandSpace.small) {
            Text("Removed \(item.entry.name)")
                .achooTypography(BrandType.medium)
                .foregroundStyle(DS.Colour.inverse)
            Button {
                model.restoreActivity(item.entry, at: item.index)
                removed = nil
            } label: {
                Text("Undo")
                    .achooTypography(BrandType.strong)
                    .underline()
                    .foregroundStyle(DS.Colour.inverse)
                    .frame(minWidth: BrandSize.touch, minHeight: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, BrandSpace.medium)
        .padding(.trailing, BrandSpace.tight)
        .background(DS.Colour.ink, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
        .transition(.opacity.combined(with: .offset(y: 8)))
    }

    static var medicationFrameKey: UUID { medicationKey }
}

struct CardFrameKey: PreferenceKey {
    static let defaultValue: [UUID: CGRect] = [:]
    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// "Add a routine": just what you do. It joins the end of the order; the
/// room is guessed from the name and settled later by the scan. Opens
/// prefilled to edit a row.
struct AddRoutineSheet: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    let editing: RoutineEntry?
    let onSaved: () -> Void

    @State private var name = ""
    @FocusState private var isFocused: Bool

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetCloseRow { dismiss() }
                .padding(.horizontal, BrandSpace.small)
                .padding(.top, BrandSpace.medium)

            ScrollView {
                activityStep
                    .padding(.horizontal, Metrics.margin)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton(editing == nil ? "Add" : "Save") { save() }
                    .disabled(trimmedName.isEmpty)
            }
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .tint(BrandColor.ink)
        .presentationDetents([.large])
        .presentationCornerRadius(0)
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.light)
        .onAppear {
            if let editing { name = editing.name }
        }
    }

    private var activityStep: some View {
        let setup = model.setup
        let time = setup.timeOfDay ?? .morning
        let used = Set(setup.activities.filter { $0.id != editing?.id }.map { $0.name.lowercased() })

        return VStack(alignment: .leading, spacing: BrandSpace.small) {
            AchooText(editing == nil ? "Add a routine" : "Edit routine", BrandType.sheet, color: DS.Colour.ink)
                .accessibilityAddTraits(.isHeader)

            GroupLabel("What you do").padding(.top, BrandSpace.tight)
            TextField("e.g. Brush teeth", text: $name)
                .achooTypography(BrandType.body)
                .tint(DS.Colour.ink)
                .focused($isFocused)
                .submitLabel(.done)
                .onSubmit(save)
                .padding(.horizontal, BrandSpace.medium)
                .frame(minHeight: BrandSize.touch)
                .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                        .strokeBorder(isFocused ? DS.Colour.ink : DS.Colour.line, lineWidth: isFocused ? 2 : 1)
                }
                .accessibilityLabel("What you do")

            VStack(spacing: BrandSpace.tight) {
                ForEach(RoutinePresets.names(for: time), id: \.self) { preset in
                    let isSelected = trimmedName.caseInsensitiveCompare(preset) == .orderedSame
                    let isUsed = used.contains(preset.lowercased())
                    Button {
                        Haptics.play(.select)
                        name = preset
                        isFocused = false
                    } label: {
                        presetCard(preset, isSelected: isSelected)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(isUsed)
                    .opacity(isUsed ? 0.4 : 1)
                    .accessibilityLabel(preset)
                    .accessibilityValue(isUsed ? "Already in your routine" : "")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.top, BrandSpace.tight)
            .animation(DS.Motion.fadeQuick, value: trimmedName)
        }
    }

    private func presetCard(_ preset: String, isSelected: Bool) -> some View {
        HStack(spacing: 9) {
            RoutineIconTile(symbol: ActivityIcon.symbol(for: preset), isHighlighted: isSelected)
            Text(preset)
                .achooTypography(BrandType.fieldValue)
                .foregroundStyle(DS.Colour.ink)
            Spacer(minLength: BrandSpace.tight)
            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .font(.system(size: 22))
                .foregroundStyle(isSelected ? BrandColor.accent : DS.Colour.ink)
                .accessibilityHidden(true)
        }
        .padding(.leading, 11)
        .padding(.trailing, 16)
        .frame(minHeight: 78)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous)
                .strokeBorder(isSelected ? BrandColor.accent : DS.Colour.line, lineWidth: isSelected ? 2 : 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
    }

    /// Keeps a row's room when editing; a new one takes the room its name
    /// suggests, or the first room, until the scan places it.
    private func save() {
        guard !trimmedName.isEmpty else { return }
        let roomId = editing?.roomId
            ?? model.suggestedRoomId(for: trimmedName)
            ?? model.setup.rooms.first?.id
            ?? "livingRoom"
        guard model.saveActivity(name: trimmedName, roomId: roomId, editing: editing?.id) else { return }
        onSaved()
        dismiss()
    }
}
