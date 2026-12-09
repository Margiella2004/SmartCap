import AchooDesignSystem
import SwiftUI

/// E. Your routine. A reorderable list of tags: long-press to lift and drag, swipe
/// left to remove. Each activity is given a room from its name; tap the room to
/// change it. After the scan, the tags in the 3D space do the same job.
struct RoutineScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var isWritingOwn = false
    @State private var ownName = ""

    var body: some View {
        List {
            header
                .listRowInsets(EdgeInsets(top: 8, leading: Metrics.margin, bottom: 18, trailing: Metrics.margin))
                .plainRow()

            ForEach(model.routine) { item in
                RoutineRow(item: item) { room in
                    model.setRoom(room, for: item.id)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    if !item.isDose {
                        Button {
                            withAnimation(.cap) { model.removeRoutineItem(item.id) }
                        } label: {
                            Label("Remove", systemImage: "trash")
                        }
                        .tint(.black)
                    }
                }
                .accessibilityAction(named: "Move up") { model.moveRoutineItem(item.id, by: -1) }
                .accessibilityAction(named: "Move down") { model.moveRoutineItem(item.id, by: 1) }
                .listRowInsets(EdgeInsets(top: 5, leading: Metrics.margin, bottom: 5, trailing: Metrics.margin))
                .plainRow()
            }
            .onMove { source, destination in
                model.moveRoutine(from: source, to: destination)
                Haptics.play(.drop)
            }

            addAndHint
                .listRowInsets(EdgeInsets(top: 5, leading: Metrics.margin, bottom: 24, trailing: Metrics.margin))
                .plainRow()
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .animation(.cap, value: model.routine)
        .foregroundStyle(palette.ink)
        .background(palette.paper.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton("Continue") { model.advance() }
                    .disabled(!model.hasEnoughActivities)
            }
        }
        .alert("Write your own", isPresented: $isWritingOwn) {
            TextField("Activity", text: $ownName)
            Button("Add") {
                // The name decides the room. No match leaves it unassigned.
                withAnimation(.cap) { model.addActivity(name: ownName) }
                ownName = ""
            }
            Button("Cancel", role: .cancel) { ownName = "" }
        } message: {
            Text("Name something you do around your dose. We'll match it to a room.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What does your \(model.doseTime.noun) look like?")
                .achooTypography(BrandType.hero)
                .accessibilityAddTraits(.isHeader)
            Text("Put 3 to 5 things you do around your dose in order. Each one is matched to a room.")
                .achooTypography(BrandType.searchLabel)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var addAndHint: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.canAddActivity {
                Menu {
                    ForEach(availablePresets) { preset in
                        Button(preset.label) {
                            withAnimation(.cap) { model.addActivity(name: preset.name, room: preset.room) }
                        }
                    }
                    Divider()
                    Button("Write your own") { isWritingOwn = true }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .accessibilityHidden(true)
                        Text("Add an activity")
                    }
                    .achooTypography(BrandType.searchLabel)
                    .foregroundStyle(palette.ink)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .overlay(
                        RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
                            .strokeBorder(palette.hairline, style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                    )
                    .contentShape(Rectangle())
                }
            }

            if let hint {
                HelperText(hint)
            }
        }
    }

    /// Presets for this time of day that aren't in the routine yet.
    private var availablePresets: [ActivityPreset] {
        let used = Set(model.routine.map(\.name))
        return model.doseTime.presets.filter { !used.contains($0.name) }
    }

    private var hint: String? {
        if !model.hasEnoughActivities { return "Add at least 3" }
        if !model.canAddActivity { return "That's plenty" }
        return nil
    }
}

private extension View {
    /// A list row with no separator and no background of its own.
    func plainRow() -> some View {
        listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

/// One tag: the activity on the left, the room it was matched to in grey on the
/// right, and a drag handle. The dose is inverted.
private struct RoutineRow: View {
    @Environment(\.palette) private var palette
    let item: RoutineItem
    let onRoomChange: (RoomKind) -> Void

    var body: some View {
        HStack(spacing: 12) {
            if item.isDose {
                Image(systemName: "pills.fill")
                    .achooTypography(BrandType.body)
                    .accessibilityHidden(true)
            }

            Text(item.name)
                .achooTypography(BrandType.searchLabel)

            Spacer(minLength: 8)

            if !item.isDose {
                Menu {
                    ForEach(RoomKind.allCases) { room in
                        Button {
                            onRoomChange(room)
                        } label: {
                            if room == item.room {
                                Label(room.groupTitle, systemImage: "checkmark")
                            } else {
                                Text(room.groupTitle)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(item.room.groupTitle)
                        Image(systemName: "chevron.up.chevron.down")
                            .achooTypography(BrandType.progress)
                            .accessibilityHidden(true)
                    }
                    .achooTypography(BrandType.searchLabel)
                    .foregroundStyle(palette.secondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Room for \(item.name)")
                .accessibilityValue(item.room.groupTitle)
            }

            Image(systemName: "line.3.horizontal")
                .achooTypography(BrandType.searchLabel)
                .foregroundStyle(palette.secondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 58)
        .foregroundStyle(palette.ink)
        .background(
            item.isDose ? palette.selection : palette.card,
            in: RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
                .strokeBorder(palette.ink, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityHint(item.isDose ? "Long-press and drag to reorder" : "Long-press and drag to reorder, swipe left to remove")
    }
}
