import AchooDesignSystem
import SwiftUI

/// H3c and H3e: pinning the routine and placing the dose, over the live
/// camera. Uses real ARKit on a phone; in the Simulator, or with "Fake AR"
/// on in the debug menu, it runs over a still backdrop so every state can be reached.
struct ARPlacementView: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var controller: ARSceneController?
    @State private var isConfirmingSkip = false
    @State private var isEditing = false
    @State private var showsModel = false
    @State private var stripProgress: CGFloat = 1

    private var isDose: Bool { if case .arDose = model.scanStage { true } else { false } }

    var body: some View {
        let ar = model.ar
        let entry = model.arEntry(ar.currentActivityId)

        ZStack {
            backdrop

            // The reticle and the label that floats above it.
            VStack(spacing: 10) {
                labelCard(entry)
                reticle
            }
            .offset(y: -40)
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                if let pill {
                    Text(pill)
                        .achooTypography(BrandType.action)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 17)
                        .frame(minHeight: 45)
                        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 1))
                        .padding(.top, 14)
                        .transition(.opacity)
                        .id(pill)
                }
                Spacer(minLength: 0)
                if let strip = ar.strip {
                    furnitureStrip(strip)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
                if ar.dose == .prompt {
                    bottlePrompt.transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    bottomControls(entry)
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 8)
        }
        .foregroundStyle(.white)
        .animation(DS.Motion.springStandard, value: ar.strip)
        .animation(DS.Motion.fadeQuick, value: ar.dose)
        .animation(DS.Motion.fadeQuick, value: ar.index)
        .alert("Skip placing your routine here?", isPresented: $isConfirmingSkip) {
            Button("Keep placing", role: .cancel) {}
            Button("Skip") { model.arCancelRoom() }
        }
        .sheet(isPresented: $isEditing) {
            AREditSheet().environment(model)
        }
        .sheet(isPresented: $showsModel) {
            RoomModelSheet(roomId: ar.roomId).environment(model)
        }
        .onAppear(perform: startScene)
        .onDisappear { controller?.stop() }
        .task(id: controller != nil) {
            // Follows the surface under the reticle about 20 times a second.
            guard let controller else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
                controller.tick(dt: 0.05)
                let found = controller.hit != nil
                if model.ar.surfaceFound != found { model.ar.surfaceFound = found }
                if model.ar.surfaceIsTableHeight != controller.isTableHeight {
                    if controller.isTableHeight, model.ar.dose == .moving { Haptics.play(.snap) }
                    model.ar.surfaceIsTableHeight = controller.isTableHeight
                }
            }
        }
        .onChange(of: ar.pinTick) { syncScene() }
        .onChange(of: ar.dose) { _, dose in
            switch dose {
            case .moving: controller?.liftGhost()
            case .kept: controller?.fillGhost()
            default: break
            }
        }
        .task(id: ar.dose) {
            // "One more thing" holds for a moment, then the ghost drops in.
            guard ar.dose == .intro else { return }
            do { try await Task.sleep(for: .seconds(1.2)) } catch { return }
            model.arShowGhost()
        }
        .task(id: ar.strip?.activityId.map(\.uuidString) ?? (ar.strip == nil ? "none" : "dose")) {
            // The strip accepts its default after 2.5 seconds, unless it is touched.
            guard let strip = model.ar.strip, strip.autoAccepts else { return }
            stripProgress = 1
            withAnimation(.linear(duration: 2.5)) { stripProgress = 0 }
            do { try await Task.sleep(for: .seconds(2.5)) } catch { return }
            if model.ar.strip?.touched == false { model.arAcceptFurniture(automatically: true) }
        }
    }

    private func startScene() {
        guard !model.usesFakeAR, controller == nil else { return }
        let scene = ARSceneController()
        scene.start()
        controller = scene
    }

    /// The model asked for something to appear in the scene.
    private func syncScene() {
        guard let controller else { return }
        switch model.ar.dose {
        case nil:
            if let name = model.arEntry(model.ar.currentActivityId)?.name { controller.dropPin(named: name) }
        case .ghost:
            controller.showGhost()
        case .dropped:
            controller.dropGhost()
        default:
            break
        }
    }

    // MARK: Layers

    @ViewBuilder
    private var backdrop: some View {
        if let controller {
            ARSceneView(controller: controller).ignoresSafeArea()
        } else {
            ZStack {
                BrandColor.ink.ignoresSafeArea()
                Text("AR isn't available here, so this is a still backdrop. Every step works the same.")
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 48)
                    .offset(y: -190)
            }
        }
    }

    private var pill: String? {
        switch model.ar.dose {
        case .intro: "One more thing"
        case .moving: model.ar.surfaceFound && model.ar.surfaceIsTableHeight ? nil : "Point at a table or shelf"
        case nil: model.ar.surfaceFound ? nil : "Point at a table or counter"
        default: nil
        }
    }

    private var topBar: some View {
        HStack {
            Button { isConfirmingSkip = true } label: { Image(systemName: "xmark") }
                .buttonStyle(OutlinedIconButtonStyle())
                .accessibilityLabel("Skip placing here")
            Spacer()
            Text(isDose ? "Your dose" : "Place your routine")
                .achooTypography(BrandType.fieldValue)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if isDose {
                Button { model.arMoveDose() } label: {
                    Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                }
                .buttonStyle(OutlinedIconButtonStyle())
                .accessibilityLabel("Move")
                .disabled(model.ar.dose != .ghost)
                .opacity(model.ar.dose == .ghost ? 1 : 0.4)
            } else {
                Button { isEditing = true } label: { Image(systemName: "pencil") }
                    .buttonStyle(OutlinedIconButtonStyle())
                    .accessibilityLabel("Edit this activity")
            }
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private var reticle: some View {
        let ar = model.ar
        let hidden = ar.dose == .ghost || ar.dose == .kept || ar.dose == .prompt || ar.dose == .intro
        ZStack {
            Circle()
                .strokeBorder(.white, style: StrokeStyle(lineWidth: 1.5, dash: ar.surfaceFound ? [] : [5, 4]))
                .frame(width: 34, height: 34)
            Circle().fill(.white).frame(width: 4, height: 4).opacity(ar.surfaceFound ? 1 : 0)
        }
        .opacity(hidden ? 0 : 1)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func labelCard(_ entry: RoutineEntry?) -> some View {
        let ar = model.ar
        Group {
            switch ar.dose {
            case .intro:
                EmptyView()
            case .ghost, .moving, .dropped:
                // The dose is taken right after its anchor, so the card names it.
                if let anchor = model.timeAnchorEntry {
                    card(icon: anchor.icon, title: anchor.name, line: model.setup.roomName(anchor.roomId))
                } else {
                    card(icon: "pills", title: "Your dose goes here?", line: model.ghostReason)
                }
            case .kept, .prompt:
                card(
                    icon: "pills", title: "Your bottle's spot",
                    line: model.planSpace.object(ar.doseObjectId ?? "")?.titleName
                )
            case nil:
                if let entry {
                    let isAnchor = entry.id == model.timeAnchorEntry?.id
                    let pinned = model.pins[entry.id].flatMap { model.planSpace.object($0)?.titleName }
                    card(
                        icon: entry.icon, title: entry.name,
                        line: isAnchor ? model.setup.scheduleAnchor.map { "Usually \($0.usualTime.text)" } : pinned,
                        lineIcon: isAnchor ? "clock" : nil
                    )
                }
            }
        }
    }

    private func card(icon: String, title: String, line: String?, lineIcon: String? = nil) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                RoutineIconTile(symbol: icon)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).achooTypography(BrandType.fieldValue)
                    if let line {
                        HStack(spacing: 4) {
                            if let lineIcon { Image(systemName: lineIcon).font(.caption).accessibilityHidden(true) }
                            Text(line).achooTypography(BrandType.body)
                        }
                        .foregroundStyle(BrandColor.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(BrandColor.ink)
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, minHeight: 79, alignment: .leading)
            .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            // The pointer tail.
            Triangle().fill(BrandColor.card).frame(width: 30, height: 26)
        }
        .padding(.horizontal, Metrics.margin)
        .accessibilityElement(children: .combine)
    }

    // MARK: Furniture strip

    private func furnitureStrip(_ strip: FurnitureStrip) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.tight) {
            Text("This is the…").achooTypography(BrandType.metadata).opacity(0.8)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: BrandSpace.tight) {
                    ForEach(strip.options, id: \.self) { id in
                        let selected = strip.selected == id
                        Button { model.arChooseFurniture(id) } label: {
                            Text(model.planSpace.object(id)?.titleName ?? id)
                                .achooTypography(BrandType.medium)
                                .foregroundStyle(selected ? BrandColor.ink : .white)
                                .padding(.horizontal, BrandSpace.medium)
                                .frame(minHeight: BrandSize.touch)
                                .background(selected ? BrandColor.card : Color.clear, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                                .overlay { RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).strokeBorder(.white, lineWidth: selected ? 0 : 1) }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                    if !strip.autoAccepts || strip.touched {
                        Button("Done") { model.arAcceptFurniture(automatically: false) }
                            .buttonStyle(LinkButtonStyle())
                            .inverted()
                    }
                }
            }
            if strip.autoAccepts, !strip.touched {
                // Empties over the 2.5 seconds before the default is accepted.
                GeometryReader { proxy in
                    Rectangle().fill(.white).frame(width: proxy.size.width * stripProgress, height: 2)
                }
                .frame(height: 2)
                .accessibilityHidden(true)
            }
        }
        .padding(.bottom, 12)
    }

    // MARK: Bottom

    @ViewBuilder
    private func bottomControls(_ entry: RoutineEntry?) -> some View {
        let ar = model.ar
        VStack(spacing: BrandSpace.small) {
            if isDose {
                HStack(spacing: BrandSpace.small) {
                    Image(systemName: "pills").font(.system(size: 18)).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your dose").achooTypography(BrandType.fieldValue)
                        Text(model.doseCardLine).achooTypography(BrandType.metadata).opacity(0.7)
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(DS.Colour.inverse)
                .padding(.horizontal, BrandSpace.medium)
                .frame(minHeight: 60)
                .background(BrandColor.ink, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(.white.opacity(0.35))
                }
                .accessibilityElement(children: .combine)
            } else if model.debug.fixedARPicker {
                if let entry { activityCard(entry, isSelected: true) }
            } else {
                carousel
            }

            HStack(alignment: .center) {
                progressDots.frame(width: 56, alignment: .leading)
                Spacer()
                confirmButton
                Spacer()
                Button { showsModel = true } label: { Image(systemName: "cube") }
                    .buttonStyle(RoundIconButtonStyle())
                    .inverted()
                    .accessibilityLabel("Show this room's model")
                    .frame(width: 56, alignment: .trailing)
            }

            Text(confirmCaption).achooTypography(BrandType.metadata).opacity(0.85)

            if isDose, ar.dose == .ghost || ar.dose == .moving {
                Button("Decide later") { model.arDecideLater() }
                    .buttonStyle(LinkButtonStyle())
                    .inverted()
            }
        }
    }

    private var carousel: some View {
        let ids = model.ar.activityIds
        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: BrandSpace.tight) {
                    ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                        if let entry = model.arEntry(id) {
                            activityCard(entry, isSelected: index == model.ar.index)
                                .onTapGesture { model.arSelect(index) }
                                .id(id)
                        }
                    }
                }
                .padding(.horizontal, 40)
            }
            .onChange(of: model.ar.index, initial: true) { _, index in
                guard ids.indices.contains(index) else { return }
                withAnimation(DS.Motion.springStandard) { proxy.scrollTo(ids[index], anchor: .center) }
            }
        }
        .padding(.horizontal, -Metrics.margin)
    }

    private func activityCard(_ entry: RoutineEntry, isSelected: Bool) -> some View {
        let placed = model.ar.placed.contains(entry.id)
        return HStack(spacing: BrandSpace.tight) {
            Image(systemName: placed ? "checkmark" : entry.icon).accessibilityHidden(true)
            Text(entry.name).achooTypography(BrandType.fieldValue)
        }
        .foregroundStyle(BrandColor.ink)
        .padding(.horizontal, BrandSpace.medium)
        .frame(minHeight: 52)
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .opacity(isSelected ? 1 : 0.5)
        .accessibilityLabel("\(entry.name)\(placed ? ", placed" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var progressDots: some View {
        VStack(spacing: 6) {
            ForEach(Array(model.ar.activityIds.enumerated()), id: \.element) { index, id in
                Circle()
                    .fill(model.ar.placed.contains(id) || (!isDose && index == model.ar.index) ? .white : .white.opacity(0.3))
                    .frame(width: 7, height: 7)
            }
            if isDose {
                Image(systemName: "pills.fill").font(.system(size: 9))
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(model.ar.placed.count) of \(model.ar.activityIds.count) placed")
    }

    private var confirmCaption: String {
        switch model.ar.dose {
        case .moving: "Drop it here"
        case .ghost, .intro, .dropped, .kept, .prompt: "Keep it here"
        case nil: "Confirm the spot"
        }
    }

    private var confirmButton: some View {
        let ar = model.ar
        let enabled: Bool = switch ar.dose {
        case nil: ar.surfaceFound && ar.strip == nil
        case .ghost: true
        case .moving: ar.surfaceFound && ar.surfaceIsTableHeight
        default: false
        }
        return Button {
            switch ar.dose {
            case nil: model.arConfirmPin()
            case .moving: model.arDropDose()
            case .ghost: model.arKeepDose()
            default: break
            }
        } label: {
            Image(systemName: "checkmark")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(BrandColor.ink)
                .frame(width: 72, height: 72)
                .background(.white, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(confirmCaption)
    }

    /// "Put your bottle here now?": a bottom card, because they're standing there.
    private var bottlePrompt: some View {
        let name = model.planSpace.object(model.ar.doseObjectId ?? "")?.displayName ?? "its spot"
        return VStack(alignment: .leading, spacing: BrandSpace.small) {
            Text("Put your bottle here now?")
                .achooTypography(BrandType.section)
                .accessibilityAddTraits(.isHeader)
            Text("It goes on the \(name).").secondaryStyle()
            PrimaryButton("It's there") { model.arBottleThere(true) }
            LinkButton("Later") { model.arBottleThere(false) }.frame(maxWidth: .infinity)
        }
        .padding(BrandSpace.page)
        .foregroundStyle(BrandColor.ink)
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        .inverted(false)
    }
}

/// A round button drawn as a white outline, for controls over the camera.
struct OutlinedIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: 42, height: 42)
            .overlay(Circle().strokeBorder(.white, lineWidth: 1))
            .frame(width: BrandSize.touch, height: BrandSize.touch)
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.cap, value: configuration.isPressed)
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// The pencil: fix this activity, or swap or add another.
struct AREditSheet: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var roomId = ""

    var body: some View {
        let setup = model.setup
        let current = model.arEntry(model.ar.currentActivityId)
        let others = setup.activities.filter { !model.ar.activityIds.contains($0.id) }
        let used = Set(setup.activities.map { $0.name.lowercased() })
        let presets = RoutinePresets.names(for: setup.timeOfDay ?? .morning).filter { !used.contains($0.lowercased()) }

        NavigationStack {
            List {
                Section("This activity") {
                    TextField("What you do", text: $name)
                    Picker("Room", selection: $roomId) {
                        ForEach(setup.rooms) { Text($0.name).tag($0.id) }
                    }
                }
                Section("Swap or add routines") {
                    ForEach(others) { entry in
                        row(entry.name, detail: setup.roomName(entry.roomId)) {
                            model.arSwapIn(entry.id)
                            dismiss()
                        } onAdd: {
                            model.arAdd(entry.id)
                        }
                    }
                    ForEach(presets, id: \.self) { preset in
                        row(preset, detail: nil) {
                            model.arAddPreset(preset, swapping: true)
                            dismiss()
                        } onAdd: {
                            model.arAddPreset(preset, swapping: false)
                        }
                        .disabled(false)
                    }
                }
            }
            .navigationTitle("Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let current, !name.trimmingCharacters(in: .whitespaces).isEmpty,
                           name != current.name || roomId != current.roomId {
                            model.arEditCurrent(name: name, roomId: roomId)
                        }
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(0)
        .preferredColorScheme(.light)
        .onAppear {
            name = current?.name ?? ""
            roomId = current?.roomId ?? model.ar.roomId
        }
    }

    private func row(_ title: String, detail: String?, onSwap: @escaping () -> Void, onAdd: @escaping () -> Void) -> some View {
        HStack {
            Button(action: onSwap) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(DS.Colour.ink)
                    if let detail { Text(detail).font(.footnote).foregroundStyle(.secondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Swaps it in for the current activity")
            Button("Add", systemImage: "plus", action: onAdd)
                .buttonStyle(.borderless)
                .disabled(detail == nil && !model.setup.canAddActivity)
        }
    }
}

/// The room's 3D model, with the pins placed so far.
struct RoomModelSheet: View {
    @Environment(OnboardingModel.self) private var model
    let roomId: String

    var body: some View {
        let space = model.planSpace
        let room = space.room(roomId)
        let entries = model.arActivities(in: roomId)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BrandSpace.medium) {
                    ScanMiniSpaceView(
                        space: space, built: room.map { [$0.kind] } ?? [], currentRoom: nil,
                        progress: 1, isTurning: true, summary: "\(room?.name ?? "Room") model"
                    )
                    .frame(height: 200)
                    .frame(maxWidth: .infinity)

                    GroupedCard {
                        ForEach(entries) { entry in
                            let object = model.pins[entry.id].flatMap { space.object($0)?.titleName }
                            GroupedRow(title: entry.name, value: object ?? "Not placed yet", showsDivider: entry.id != entries.last?.id)
                        }
                        if let spot = model.chosenSpotID.flatMap({ space.object($0) }), spot.roomId == roomId {
                            GroupedRow(title: "Your bottle", value: spot.titleName, showsDivider: false)
                        } else if model.ar.dose != nil, let ghost = space.object(model.ar.doseObjectId ?? "") {
                            GroupedRow(title: "Your bottle (suggested)", value: ghost.titleName, showsDivider: false)
                        }
                    }
                }
                .padding(Metrics.margin)
            }
            .background(BrandColor.paper)
            .navigationTitle(room?.name ?? "Room")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(0)
        .preferredColorScheme(.light)
    }
}
