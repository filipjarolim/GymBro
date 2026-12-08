import SwiftUI

struct WorkoutHistoryRow: View {
    let session: WorkoutSession

    private var volume: Double {
        WorkoutAnalytics.volumeKg(of: session)
    }

    private var when: Date {
        session.endedAt ?? session.startedAt
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(session.name)
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(WorkoutFormatting.relativeDay(when))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Text(WorkoutFormatting.exercisePreview(of: session))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            HStack(spacing: 12) {
                Text(WorkoutFormatting.duration(session.duration))
                Text("\(session.totalSets) sets")
                if volume > 0 {
                    Text(DashboardFormat.volume(volume))
                }
                Spacer(minLength: 0)
                Text(WorkoutFormatting.clock(when))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            .font(.caption.weight(.medium).monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
    }
}

struct WorkoutHistoryDetailView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let session: WorkoutSession
    @State private var showShare = false
    @State private var showBodyMap = false
    @State private var muscleSide: MuscleBodySide = .front
    @State private var selectedMuscle: MuscleGroup?

    private var muscleIntensities: [MuscleGroup: Double] {
        WorkoutMuscleIntel.normalizedIntensities(
            from: WorkoutMuscleIntel.aggregateSetCounts(in: session.exercises)
        )
    }

    private var volume: Double {
        WorkoutAnalytics.volumeKg(of: session)
    }

    private var when: Date {
        session.endedAt ?? session.startedAt
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 16) {
                        summaryStat(WorkoutFormatting.duration(session.duration), label: L10n.text("Time"))
                        summaryStat("\(session.totalSets)", label: L10n.text("Sets"))
                        summaryStat("\(session.exercises.count)", label: L10n.text("Lifts"))
                        if volume > 0 {
                            summaryStat(DashboardFormat.volume(volume), label: L10n.text("Volume"))
                        }
                    }

                    Text("\(WorkoutFormatting.relativeDay(when)) · \(WorkoutFormatting.clock(when))")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if !session.exercises.isEmpty {
                        WorkoutTargetMusclesStrip(
                            exercises: session.exercises,
                            selected: $selectedMuscle
                        )
                    }

                    if session.endedAt != nil, store.activeSession == nil {
                        Button {
                            store.beginWorkout(repeating: session)
                            dismiss()
                        } label: {
                            Label(L10n.text("Repeat workout"), systemImage: "arrow.counterclockwise")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.gymBroGlassCompact)
                    }
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }
            .gymBroAppearAnimation(index: 0)

            ForEach(Array(session.exercises.enumerated()), id: \.element.id) { index, exercise in
                Section {
                    let groups = WorkoutMuscleIntel.groups(for: exercise)
                    if !groups.isEmpty {
                        MuscleTagPills(groups: groups, compact: true)
                            .listRowBackground(Color.clear)
                    }
                    if exercise.sets.isEmpty {
                        Text("No sets")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { setIndex, set in
                            historySetRow(exercise: exercise, set: set, index: setIndex)
                        }
                    }
                } header: {
                    HStack {
                        Text(exercise.name)
                        Spacer()
                        if let best = bestWorking(in: exercise) {
                            Text("\(WorkoutFormatting.weight(best.weightKg)) × \(best.reps)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .textCase(nil)
                        }
                    }
                }
                .gymBroAppearAnimation(index: min(index + 1, 12))
            }
        }
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if session.endedAt != nil {
                        Button("Share", systemImage: "square.and.arrow.up") {
                            showShare = true
                        }
                        Button("Body map", systemImage: "figure.stand") {
                            showBodyMap = true
                        }
                        if store.activeSession == nil {
                            Button("Repeat", systemImage: "arrow.counterclockwise") {
                                store.beginWorkout(repeating: session)
                                dismiss()
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showShare) {
            ShareActivitySheet(session: session)
        }
        .sheet(isPresented: $showBodyMap) {
            NavigationStack {
                ScrollView {
                    MuscleBodyMapView(
                        side: $muscleSide,
                        intensities: muscleIntensities,
                        selected: $selectedMuscle,
                        compact: false,
                        showsSelectionCaption: true
                    )
                    .padding(20)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Body map")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showBodyMap = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sensoryFeedback(.selection, trigger: selectedMuscle)
        .onChange(of: selectedMuscle) { _, muscle in
            guard let muscle else { return }
            muscleSide = muscle.showsOnFront ? .front : .back
        }
    }

    private func summaryStat(_ value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func bestWorking(in exercise: WorkoutExerciseEntry) -> WorkoutSet? {
        let working = exercise.sets.filter { $0.effort != .warmup }
        return working.max { lhs, rhs in
            (lhs.weightKg ?? 0) < (rhs.weightKg ?? 0)
        } ?? exercise.sets.last
    }

    private func historySetRow(exercise: WorkoutExerciseEntry, set: WorkoutSet, index: Int) -> some View {
        let comparison = WorkoutExerciseIntel.comparisonForSet(
            at: index,
            sets: exercise.sets,
            wgerExerciseID: exercise.wgerExerciseID,
            name: exercise.name,
            historyIndex: store.historyIndexForUI
        )
        return HStack(spacing: 10) {
            SetEffortMark(effort: set.effort, size: 18)
            Text("\(index + 1)")
                .font(.caption2.weight(.bold).monospacedDigit())
                .foregroundStyle(.tertiary)
                .frame(width: 14, alignment: .trailing)
            if set.limbLoad != .bilateral {
                Text(set.limbLoad.shortSymbol)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
            }
            if let comparison, let icon = comparison.systemImage {
                Image(systemName: icon)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(comparison.tintIsPositive ? .green : .orange)
            }
            Spacer()
            Text("\(WorkoutFormatting.weight(set.weightKg)) × \(set.reps)")
                .font(.subheadline.monospacedDigit())
        }
        .padding(.vertical, 2)
    }
}
