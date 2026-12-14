import AchooDesignSystem
import SwiftUI

/// H3b, "Does this look right?": a small model of the room that was just
/// scanned, with the rooms checklist.
struct RoomScannedCard: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let room: RoomKind

    var body: some View {
        let scan = model.scan
        let spotRoom = model.spotSuggestion?.roomId

        ZStack {
            BrandColor.scrim.ignoresSafeArea()

            VStack(spacing: BrandSpace.medium) {
                Text("\(room.name) scanned")
                    .achooTypography(BrandType.action)
                    .foregroundStyle(BrandColor.ink)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))

                VStack(alignment: .leading, spacing: BrandSpace.small) {
                    ScanMiniSpaceView(
                        space: model.scanPreview, built: [room], currentRoom: nil,
                        progress: 1, isTurning: true, summary: "\(room.name) model"
                    )
                    .frame(height: 150)
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(scan.rooms) { item in
                            let done = scan.completed.contains(item)
                            HStack(spacing: BrandSpace.tight) {
                                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(done ? DS.Colour.ink : DS.Colour.inkTertiary)
                                    .accessibilityHidden(true)
                                Text(item.name)
                                    .achooTypography(item == room ? BrandType.fieldValue : BrandType.body)
                                    .foregroundStyle(done ? DS.Colour.ink : DS.Colour.inkSecondary)
                                if item.rawValue == spotRoom {
                                    Image(systemName: "pills")
                                        .font(.caption)
                                        .foregroundStyle(DS.Colour.inkSecondary)
                                        .accessibilityLabel("your bottle goes here")
                                }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(item.name), \(done ? "scanned" : "to do")")
                        }
                    }

                    Text("Does this look right?")
                        .achooTypography(BrandType.section)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, BrandSpace.tight)

                    PrimaryButton("Looks right") { model.confirmRoom() }
                    LinkButton("Rescan this room") { model.rescanCurrentRoom() }
                        .frame(maxWidth: .infinity)
                }
                .padding(BrandSpace.page)
                .foregroundStyle(BrandColor.ink)
                .background(BrandColor.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
                .inverted(false)
            }
            .padding(.horizontal, Metrics.margin)
        }
        .accessibilityAddTraits(.isModal)
        .onAppear {
            Haptics.play(.success)
            AccessibilityNotification.Announcement("\(room.name) scanned. Does this look right?").post()
        }
    }
}

/// The confirmed rooms, docked: a thumbnail that opens the rooms list, and a
/// clock that opens the routine.
struct RoomsDock: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        HStack(spacing: BrandSpace.tight) {
            Button { model.isRoomsListPresented = true } label: {
                ScanMiniSpaceView(
                    space: model.scanPreview, built: model.confirmedRooms, currentRoom: nil,
                    progress: 1, isTurning: false, summary: "Rooms list"
                )
                .frame(width: 56, height: 56)
                .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .allowsHitTesting(false)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Rooms, \(model.confirmedRooms.count) scanned")

            Button { model.isRoutineEditorPresented = true } label: { Image(systemName: "clock") }
                .buttonStyle(RoundIconButtonStyle())
                .accessibilityLabel("Edit your routine")
        }
    }
}

/// H3d: every scanned room, its pins and its spot status.
struct RoomsListSheet: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Offers "Place routine again" and "Rescan": only while the scan is open.
    var isScanning = true

    var body: some View {
        let space = model.planSpace
        let rooms = (model.confirmedRooms.isEmpty ? model.scannedRooms : model.confirmedRooms)
            .compactMap { space.room($0.rawValue) }

        NavigationStack {
            List {
                ForEach(rooms) { room in
                    NavigationLink {
                        detail(room, in: space)
                    } label: {
                        HStack(spacing: BrandSpace.small) {
                            ScanMiniSpaceView(
                                space: space, built: [room.kind], currentRoom: nil,
                                progress: 1, isTurning: false, summary: room.name
                            )
                            .frame(width: 56, height: 56)
                            Text(model.roomSummary(room))
                        }
                    }
                }
                if rooms.isEmpty {
                    Text("No rooms scanned yet").foregroundStyle(.secondary)
                }
                ForEach(model.unscannedRooms) { room in
                    HStack {
                        Text("\(room.name) · not scanned")
                        Spacer()
                        Button("Scan this room") { model.scanRoom(room) }.buttonStyle(.borderless)
                    }
                }
                if let note = model.setup.stalePinNote {
                    Section {
                        Button("These pins still fit") { model.confirmStalePins() }
                    } footer: {
                        Text("\(note). Confirm them, or open a room and place its routine again.")
                    }
                }
            }
            .navigationTitle("Rooms")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(0)
        .preferredColorScheme(.light)
    }

    private func detail(_ room: Room, in space: SpaceModel) -> some View {
        let entries = model.arActivities(in: room.id)
        return List {
            Section("Pins") {
                ForEach(entries) { entry in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.name)
                            Text(model.pins[entry.id].flatMap { space.object($0)?.titleName } ?? "Not placed yet")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if model.pins[entry.id] != nil {
                            Menu {
                                ForEach(space.objects(in: room.id).filter(\.isBottleSafe)) { object in
                                    Button(object.titleName) { model.setPin(object.id, for: entry.id) }
                                }
                                Button("Delete pin", role: .destructive) { model.removePin(for: entry.id) }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                            }
                            .accessibilityLabel("Move or delete this pin")
                        }
                    }
                }
                if entries.isEmpty { Text("No routine in this room").foregroundStyle(.secondary) }
            }
            if isScanning, let kind = RoomKind(rawValue: room.id) {
                Section {
                    if !entries.isEmpty {
                        Button("Place routine again") { model.placeRoutineAgain(in: kind) }
                    }
                    Button("Rescan this room") {
                        model.isRoomsListPresented = false
                        model.clearRoomPlacement(room.id)
                        model.startScan(redoing: kind)
                    }
                }
            }
        }
        .navigationTitle(room.name)
    }
}

/// The routine after onboarding: the list, the add sheet, and the dose in
/// place, all in one editor. Drag any row, the dose included.
struct RoutineEditorSheet: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private struct Form: Identifiable {
        let id = UUID()
        var editing: RoutineEntry?
    }

    @State private var form: Form?
    @State private var original: [RoutineEntry] = []

    var body: some View {
        @Bindable var model = model
        let setup = model.setup

        NavigationStack {
            List {
                Section {
                    ForEach(setup.routine) { entry in
                        if entry.isDose {
                            MedicationChip(name: setup.medication.name ?? "Your medication")
                                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                                .listRowBackground(Color.clear)
                                .deleteDisabled(true)
                                .accessibilityLabel("Your dose")
                        } else {
                            Button { form = Form(editing: entry) } label: {
                                HStack(spacing: BrandSpace.small) {
                                    Image(systemName: entry.icon).frame(width: 28).accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(entry.name).foregroundStyle(DS.Colour.ink)
                                        Text(setup.roomName(entry.roomId)).font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .deleteDisabled(setup.activities.count <= SetupState.activityLimits.lowerBound)
                        }
                    }
                    .onMove { source, destination in
                        model.setup.routine.move(fromOffsets: source, toOffset: destination)
                        Haptics.play(.drop)
                    }
                    .onDelete { offsets in
                        for index in offsets where !setup.routine[index].isDose {
                            let entry = setup.routine[index]
                            // The bottle stays where it is when its activity goes.
                            if model.chosenSpotID != nil,
                               model.planOutcome.suggestion?.spotAnchorActivityId == entry.id {
                                model.setup.removedSpotAnchor = entry.name
                            }
                            _ = model.removeActivity(entry.id)
                        }
                    }
                } footer: {
                    if let sentence = model.dosePlacementSentence { Text(sentence) }
                }
                if setup.canAddActivity {
                    Button("Add another", systemImage: "plus") { form = Form() }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Your routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if model.setup.routine != original { model.routineEdited() }
                        dismiss()
                    }
                }
            }
            .sheet(item: $form) { form in
                AddRoutineSheet(editing: form.editing) {}.environment(model)
            }
        }
        .preferredColorScheme(.light)
        .interactiveDismissDisabled()
        .onAppear { original = model.setup.routine }
    }
}

/// H5, "Mapping your space": a short checklist, then the 3D editor.
struct ProcessingScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var step = 0

    private let steps = ["Rooms captured", "Putting rooms together", "Finding furniture"]

    var body: some View {
        Screen(title: "Mapping your space") {
            VStack(alignment: .leading, spacing: BrandSpace.medium) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, title in
                    HStack(spacing: BrandSpace.small) {
                        Group {
                            if step > index {
                                Image(systemName: "checkmark.circle.fill").transition(.scale.combined(with: .opacity))
                            } else if step == index {
                                ThinSpinner(size: 20, lineWidth: 2, colour: DS.Colour.ink)
                            } else {
                                Image(systemName: "circle").foregroundStyle(DS.Colour.inkTertiary)
                            }
                        }
                        .frame(width: 24, height: 24)
                        Text(title)
                            .achooTypography(BrandType.body)
                            .foregroundStyle(step >= index ? DS.Colour.ink : DS.Colour.inkSecondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(title), \(step > index ? "done" : step == index ? "in progress" : "waiting")")
                }
                Text("About 1 minute").secondaryStyle().padding(.top, BrandSpace.tight)
            }
            .animation(DS.Motion.springSnappy, value: step)
        } footer: {
            EmptyView()
        }
        .navigationBarBackButtonHidden()
        .task {
            await model.buildSpace()
            step = 1
            for next in 2...3 {
                do { try await Task.sleep(for: .seconds(1.6)) } catch { return }
                step = next
            }
            do { try await Task.sleep(for: .seconds(0.6)) } catch { return }
            model.openEditorAfterScan()
        }
    }
}
