import AchooDesignSystem
import SwiftUI

/// The routine ribbon at the bottom of the 3D editor (Part 8.4): the routine
/// in order, the dose inverted, and the anchor time between the dose and its neighbour.
struct RoutineRibbon: View {
    @Environment(OnboardingModel.self) private var model
    @State private var selected: UUID?

    var body: some View {
        let setup = model.setup
        let anchorId = model.timeAnchorEntry?.id
        let time = setup.scheduleAnchor?.usualTime.text

        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button { model.isRoutineEditorPresented = true } label: {
                        Image(systemName: "clock")
                            .font(.system(size: 15))
                            .foregroundStyle(DS.Colour.ink)
                            .frame(width: 36, height: 36)
                            .background(DS.Colour.card, in: Circle())
                            .overlay { Circle().strokeBorder(DS.Colour.line) }
                            .frame(minHeight: BrandSize.touch)
                    }
                    .accessibilityLabel("Edit your routine")

                    ForEach(setup.routine) { entry in
                        chip(entry, isSelected: selected == entry.id)
                            .id(entry.id)
                        // The anchor time sits on the connector to the dose.
                        if let time, isBeforeConnector(entry, anchorId: anchorId) {
                            VStack(spacing: 1) {
                                Text(time).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                                Rectangle().fill(DS.Colour.ink).frame(width: 22, height: 2)
                            }
                            .accessibilityLabel("Usually \(time)")
                        }
                    }
                }
                .padding(.horizontal, Metrics.margin)
            }
            .onChange(of: selected) { _, id in
                guard let id else { return }
                withAnimation(DS.Motion.springStandard) { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .padding(.horizontal, -Metrics.margin)
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
            model.isRoutineEditorPresented = true
        })
    }

    /// True for whichever of the anchor and the dose comes first: the connector follows it.
    private func isBeforeConnector(_ entry: RoutineEntry, anchorId: UUID?) -> Bool {
        let routine = model.setup.routine
        guard let anchorId, let anchor = routine.firstIndex(where: { $0.id == anchorId }),
              let dose = routine.firstIndex(where: { $0.isDose }),
              let index = routine.firstIndex(where: { $0.id == entry.id }) else { return false }
        return index == min(anchor, dose)
    }

    private func chip(_ entry: RoutineEntry, isSelected: Bool) -> some View {
        let inverted = entry.isDose || isSelected
        return Button {
            Haptics.play(.snap)
            selected = entry.id
            let roomId = entry.isDose
                ? model.chosenSpot?.roomId ?? model.spotSuggestion?.roomId
                : entry.roomId
            if let roomId { model.focusRoom(roomId) }
            model.log.record("ribbon_tap", ["item": entry.name])
        } label: {
            HStack(spacing: 5) {
                Image(systemName: entry.icon).font(.system(size: 13)).accessibilityHidden(true)
                Text(entry.isDose ? "Your dose" : entry.name).achooTypography(BrandType.metadata)
            }
            .foregroundStyle(inverted ? DS.Colour.inverse : DS.Colour.ink)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(inverted ? DS.Colour.ink : DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).strokeBorder(inverted ? DS.Colour.ink : DS.Colour.line) }
            .frame(minHeight: BrandSize.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityHint(entry.isDose ? "Shows your bottle's room" : "Shows where you do this")
    }
}

/// Mode 5, "Fix your model": change what a piece of furniture is, or remove
/// something that was detected by mistake.
struct FixModelSheet: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var selected: String?

    var body: some View {
        let space = model.planSpace

        NavigationStack {
            List {
                ForEach(space.rooms) { room in
                    let objects = space.objects(in: room.id)
                    if !objects.isEmpty {
                        Section(room.name) {
                            ForEach(objects) { object in
                                Button { selected = selected == object.id ? nil : object.id } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(object.titleName).foregroundStyle(DS.Colour.ink)
                                            Text(object.isBottleSafe ? "\(object.kind.title) · can hold your bottle" : object.kind.title)
                                                .font(.footnote)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.down")
                                            .rotationEffect(.degrees(selected == object.id ? 180 : 0))
                                            .foregroundStyle(.secondary)
                                            .accessibilityHidden(true)
                                    }
                                }
                                if selected == object.id {
                                    Picker("Change category", selection: Binding(
                                        get: { object.kind },
                                        set: { model.setObjectKind($0, for: object.id) }
                                    )) {
                                        ForEach(ObjectKind.allCases, id: \.self) { Text($0.title).tag($0) }
                                    }
                                    Button("Remove", role: .destructive) {
                                        model.removeObject(object.id)
                                        selected = nil
                                    }
                                }
                            }
                            if let kind = RoomKind(rawValue: room.id) {
                                Button("Something's missing? Rescan this room") {
                                    dismiss()
                                    model.startScan(redoing: kind)
                                }
                                .font(.footnote)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Fix your model")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .preferredColorScheme(.light)
        .onAppear { model.log.record("editor_mode", ["mode": "fix"]) }
    }
}
