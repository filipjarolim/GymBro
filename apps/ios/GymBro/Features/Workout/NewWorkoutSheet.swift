import SwiftUI

struct NewWorkoutSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WorkoutStore.self) private var store

    @State private var name = ""
    @State private var presets: [WorkoutPreset] = []
    @State private var showEditor = false
    @State private var showSmartLog = false
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Workout name", text: $name)
                        .focused($nameFocused)
                        .submitLabel(.go)
                        .onSubmit { startWorkout() }
                    Button {
                        startWorkout()
                    } label: {
                        Label("Start empty workout", systemImage: "play.fill")
                    }
                }

                Section {
                    Button {
                        showSmartLog = true
                    } label: {
                        Label(L10n.text("Log from a sentence"), systemImage: "sparkles")
                    }
                } footer: {
                    Text(L10n.text("On-device model. Example: squat 100 kg 5×3."))
                }

                Section("Presets") {
                    if presets.isEmpty {
                        Text("Save a finished workout, or build a preset from exercises you like.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(presets) { preset in
                            Button {
                                GymBroHaptics.mediumImpact()
                                store.beginWorkout(from: preset)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(preset.name)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text(presetSummary(preset))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }

                    Button("New preset", systemImage: "plus") {
                        showEditor = true
                    }
                }
            }
            .navigationTitle("New workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .gymBroTapTarget()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { startWorkout() }
                        .fontWeight(.semibold)
                        .gymBroTapTarget()
                }
            }
            .gymBroKeyboardDismiss()
            .gymBroKeyboardToolbar()
            .sheet(isPresented: $showEditor) {
                PresetEditorSheet {
                    presets = WorkoutPersistence.loadPresets()
                }
            }
            .sheet(isPresented: $showSmartLog) {
                SmartLogSheet(mode: .workout) {
                    dismiss()
                }
            }
            .onAppear {
                presets = WorkoutPersistence.loadPresets()
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func presetSummary(_ preset: WorkoutPreset) -> String {
        let names = preset.exercises.map(\.name).joined(separator: ", ")
        return "\(preset.exercises.count) exercises · \(names)"
    }

    private func startWorkout() {
        GymBroHaptics.mediumImpact()
        store.beginWorkout(named: resolvedName)
        dismiss()
    }

    private var resolvedName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? L10n.text("Workout") : trimmed
    }
}

struct PresetEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WorkoutStore.self) private var store

    var onSave: () -> Void

    @State private var name = ""
    @State private var exercises: [WorkoutPresetExercise] = []
    @State private var showPicker = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Preset name", text: $name)
                }

                Section("Exercises") {
                    ForEach($exercises) { $exercise in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(exercise.name)
                                .font(.headline)
                            HStack {
                                TextField("kg", value: $exercise.targetWeightKg, format: .number)
                                    .keyboardType(.decimalPad)
                                TextField("reps", value: $exercise.targetReps, format: .number)
                                    .keyboardType(.numberPad)
                            }
                            .font(.subheadline)
                        }
                    }
                    .onDelete { exercises.remove(atOffsets: $0) }
                    .onMove { exercises.move(fromOffsets: $0, toOffset: $1) }

                    Button("Add exercise", systemImage: "plus") {
                        showPicker = true
                    }
                }
            }
            .navigationTitle("New preset")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(trimmedName.isEmpty || exercises.isEmpty)
                }
                ToolbarItem(placement: .bottomBar) {
                    EditButton()
                }
            }
            .gymBroKeyboardDismiss()
            .sheet(isPresented: $showPicker) {
                ExercisePickerView { pickedName, wgerID, groups, limb in
                    exercises.append(
                        WorkoutPresetExercise(
                            name: pickedName,
                            wgerExerciseID: wgerID,
                            muscleGroupRawValues: groups.map(\.rawValue),
                            limb: limb
                        )
                    )
                }
            }
        }
        .presentationDetents([.large])
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        let preset = WorkoutPreset(name: trimmedName, exercises: exercises)
        store.savePreset(preset)
        onSave()
        dismiss()
    }
}

/// Simple wrapping layout for template chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: proposal, subviews: subviews)
        for (index, frame) in result.frames.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .unspecified)
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var frames: [CGRect] = []

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }

        return (CGSize(width: maxWidth, height: y + rowHeight), frames)
    }
}
