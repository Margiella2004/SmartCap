import SwiftUI

/// E2. Routine location. Every activity has already been matched to a room from
/// its name. The list is grouped by room: collapsed, a room is one summary line;
/// "Edit" opens it in place, with a checkbox on each activity so it can be moved
/// to another room or removed.
struct RoutineLocationScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var query = ""
    @State private var editingRoom: RoomKind?
    @State private var selection: Set<UUID> = []

    var body: some View {
        let groups = visibleGroups

        Screen(
            title: "Routine location",
            message: "We matched each activity to a room. Tap Edit to move or remove one."
        ) {
            VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
                SearchField(text: $query, prompt: "Search activities")
                    .padding(.bottom, 4)

                if groups.isEmpty {
                    HelperText(isSearching ? "No activities match \"\(trimmedQuery)\"." : "Go back to add an activity.")
                        .padding(.top, 8)
                }

                ForEach(groups) { group in
                    RoomGroupCard(
                        group: group,
                        isEditing: editingRoom == group.room,
                        showsActivities: isSearching,
                        selection: $selection,
                        onEdit: { toggleEditing(group.room) },
                        onMove: { room in move(to: room) },
                        onRemove: remove
                    )
                }

                if let hint {
                    HelperText(hint)
                        .padding(.top, 4)
                }
            }
            .animation(.cap, value: model.routine)
            .animation(.cap, value: editingRoom)
            .animation(.cap, value: isSearching)
        } footer: {
            PrimaryButton("Continue") { model.advance() }
                .disabled(!model.hasEnoughActivities)
        }
        .onChange(of: model.routine) {
            // A room that has been emptied closes itself.
            if let editingRoom, !model.routineGroups.contains(where: { $0.room == editingRoom }) {
                self.editingRoom = nil
                selection = []
            }
        }
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool { !trimmedQuery.isEmpty }

    /// The rooms in scan order, each narrowed to the activities that match the search.
    private var visibleGroups: [RoutineGroup] {
        guard isSearching else { return model.routineGroups }
        return model.routineGroups.compactMap { group in
            let matches = group.items.filter { $0.name.localizedCaseInsensitiveContains(trimmedQuery) }
            return matches.isEmpty ? nil : RoutineGroup(room: group.room, items: matches)
        }
    }

    private var hint: String? {
        if !model.hasEnoughActivities {
            return "You need at least 3 activities. Go back to add more."
        }
        if model.routineGroups.contains(where: { $0.room == .other }) {
            return "Unassigned activities aren't used to choose rooms to scan. Tap Edit to give them a room."
        }
        return nil
    }

    private func toggleEditing(_ room: RoomKind) {
        selection = []
        editingRoom = editingRoom == room ? nil : room
        Haptics.play(.select)
    }

    private func move(to room: RoomKind) {
        guard !selection.isEmpty else { return }
        model.moveActivities(selection, to: room)
        selection = []
        Haptics.play(.drop)
    }

    private func remove() {
        guard !selection.isEmpty else { return }
        model.removeActivities(selection)
        selection = []
        Haptics.play(.drop)
    }
}

/// One room: a summary line, or its activities with checkboxes while editing.
private struct RoomGroupCard: View {
    @Environment(\.palette) private var palette

    let group: RoutineGroup
    let isEditing: Bool
    /// While searching, the matching activities are listed even when collapsed.
    let showsActivities: Bool
    @Binding var selection: Set<UUID>
    let onEdit: () -> Void
    let onMove: (RoomKind) -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if isEditing {
                ForEach(group.items) { item in
                    divider
                    checkboxRow(item)
                }
                divider
                actions
            } else if showsActivities {
                ForEach(group.items) { item in
                    divider
                    Text(item.name)
                        .font(.body)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .foregroundStyle(palette.ink)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
                .strokeBorder(isEditing ? palette.ink : palette.hairline, lineWidth: isEditing ? 2 : 1)
        )
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text(isEditing ? group.room.groupTitle : group.summary)
                .font(.rowTitle)
                .contentTransition(.opacity)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button(isEditing ? "Done" : "Edit", action: onEdit)
                .font(.body.weight(.medium))
                .foregroundStyle(palette.ink)
                .frame(minWidth: 44, minHeight: 48)
                .contentShape(Rectangle())
                .buttonStyle(.plain)
                .accessibilityLabel(isEditing ? "Done editing \(group.room.groupTitle)" : "Edit \(group.room.groupTitle)")
        }
    }

    private var divider: some View {
        Rectangle().fill(palette.hairline).frame(height: 1)
    }

    private func checkboxRow(_ item: RoutineItem) -> some View {
        let isSelected = selection.contains(item.id)
        return Button {
            if isSelected {
                selection.remove(item.id)
            } else {
                selection.insert(item.id)
            }
            Haptics.play(.select)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .accessibilityHidden(true)
                Text(item.name)
                    .font(.body)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Select to move or remove")
    }

    /// What to do with the ticked activities.
    private var actions: some View {
        let isEmpty = selection.isEmpty

        return HStack(spacing: 8) {
            Menu {
                ForEach(RoomKind.assignable.filter { $0 != group.room }) { room in
                    Button(room.name) { onMove(room) }
                }
                if group.room != .other {
                    Button("Unassigned") { onMove(.other) }
                }
            } label: {
                HStack(spacing: 6) {
                    Text("Move to")
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .accessibilityHidden(true)
                }
                .font(.body.weight(.medium))
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Move selected activities to another room")

            Spacer(minLength: 8)

            Button("Remove", action: onRemove)
                .font(.body.weight(.medium))
                .frame(minHeight: 48)
                .contentShape(Rectangle())
                .buttonStyle(.plain)
                .accessibilityLabel("Remove selected activities")
        }
        .foregroundStyle(isEmpty ? palette.disabled : palette.ink)
        .disabled(isEmpty)
    }
}
