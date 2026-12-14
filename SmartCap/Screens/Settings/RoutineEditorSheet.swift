import AchooDesignSystem
import SwiftUI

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
