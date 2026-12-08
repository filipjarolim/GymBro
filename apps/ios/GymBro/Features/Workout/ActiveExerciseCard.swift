import SwiftUI

struct ActiveExerciseCard: View {
    @Environment(WorkoutStore.self) private var store
    let exercise: WorkoutExerciseEntry
    let isCurrent: Bool
    var highlightedMuscle: MuscleGroup?

    @State private var reps: Int
    @State private var weightText: String
    @State private var limb: LimbLoad
    @State private var effort: SetEffort = .mid
    @State private var liftedSetID: UUID?
    @State private var didSeedDrafts = false
    @ScaledMetric(relativeTo: .body) private var setRowHeight: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var liftedSetHeight: CGFloat = 96

    init(exercise: WorkoutExerciseEntry, isCurrent: Bool, highlightedMuscle: MuscleGroup? = nil) {
        self.exercise = exercise
        self.isCurrent = isCurrent
        self.highlightedMuscle = highlightedMuscle
        _reps = State(initialValue: 10)
        _limb = State(initialValue: .bilateral)
        _weightText = State(initialValue: "")
    }

    private var suggestion: WorkoutExerciseIntel.Suggestion? {
        store.suggestion(for: exercise)
    }

    private var workingSetCount: Int {
        exercise.sets.filter { $0.effort != .warmup }.count
    }

    private var priorExercise: WorkoutExerciseEntry? {
        store.priorExercise(matching: exercise)
    }

    private var priorWorkingCount: Int {
        priorExercise?.sets.filter { $0.effort != .warmup }.count ?? 0
    }

    private var showsLimbPicker: Bool {
        limb != .bilateral || exercise.sets.contains { $0.limbLoad != .bilateral }
    }

    var body: some View {
        Group {
            if isCurrent {
                expandedCard
            } else {
                compactCard
            }
        }
    }

    private var compactCard: some View {
        Button {
            store.setCurrentExercise(exercise.id)
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                        .font(GymBroType.callout)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    Text(compactSummary)
                        .font(GymBroType.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .gymBroGlassCard(cornerRadius: GymBroSpacing.Radius.card, padding: 0)
        .opacity(0.92)
    }

    private var compactSummary: String {
        if let last = exercise.sets.last {
            return "\(exercise.sets.count) sets · last \(WorkoutFormatting.weight(last.weightKg)) × \(last.reps)"
        }
        if let suggestion {
            return "\(WorkoutFormatting.weight(suggestion.weightKg)) × \(suggestion.reps)"
        }
        if let planned = exercise.plannedReps {
            return "Target \(WorkoutFormatting.weight(exercise.plannedWeightKg)) × \(planned)"
        }
        return "No sets yet"
    }

    private var expandedCard: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(exercise.name)
                    .font(GymBroType.exerciseTitle)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 6)
                if priorWorkingCount > 0 {
                    Text("\(min(workingSetCount, priorWorkingCount))/\(priorWorkingCount)")
                        .font(GymBroType.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Working sets versus last time")
                }
            }

            if let note = exercise.note, !note.isEmpty {
                Text(note)
                    .font(GymBroType.caption)
                    .foregroundStyle(.secondary)
            }

            if !exercise.sets.isEmpty {
                setList
            }

            if showsLimbPicker {
                Picker("Side", selection: $limb) {
                    ForEach(LimbLoad.allCases, id: \.self) { side in
                        Text(side.shortSymbol).tag(side)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: limb) { _, _ in GymBroHaptics.selection() }
            }

            HStack(spacing: GymBroSpacing.sm) {
                WorkoutDialWheel(
                    value: $reps,
                    range: 1...50,
                    unitLabel: L10n.text("reps")
                )

                WorkoutWeightDial(
                    weightText: $weightText,
                    plateStep: plateStep
                )
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: GymBroSpacing.sm) {
                    SetEffortPicker(effort: $effort)
                    Spacer(minLength: GymBroSpacing.sm)
                    logSetButton
                }
                VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
                    SetEffortPicker(effort: $effort)
                    logSetButton
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .gymBroGlassCard(cornerRadius: GymBroSpacing.Radius.panel, padding: 14)
        .overlay {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.panel, style: .continuous)
                .strokeBorder(.gymBroAccent(opacity: 0.35), lineWidth: 1)
        }
        .onAppear {
            if !didSeedDrafts {
                syncDraftsFromStore()
                didSeedDrafts = true
            }
        }
        .onChange(of: isCurrent) { _, nowCurrent in
            if nowCurrent { syncDraftsFromStore() }
        }
        .onChange(of: store.workoutMeta.draftReps) { _, _ in
            guard isCurrent else { return }
            syncDraftsFromStore()
        }
        .onChange(of: store.workoutMeta.draftWeightKg) { _, _ in
            guard isCurrent else { return }
            syncDraftsFromStore()
        }
        .onChange(of: store.workoutMeta.draftLimb) { _, _ in
            guard isCurrent else { return }
            syncDraftsFromStore()
        }
        .onChange(of: store.lastSetInsight?.setID) { _, _ in
            guard isCurrent else { return }
            syncDraftsFromStore()
        }
    }

    private var setList: some View {
        List {
            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                setRow(index: index, set: set)
                    .listRowInsets(EdgeInsets(top: 3, leading: 0, bottom: 3, trailing: 0))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            store.removeSet(exerciseID: exercise.id, setID: set.id)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        ForEach(SetEffort.allCases) { option in
                    Button {
                                store.updateSetEffort(
                                    exerciseID: exercise.id,
                                    setID: set.id,
                                    effort: option
                                )
                                GymBroHaptics.selection()
                    } label: {
                                Label(option.title, systemImage: option.systemImage)
                            }
                            .tint(effortTint(option))
                        }
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDisabled(true)
        .frame(height: setListHeight)
        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: liftedSetID)
        .animation(GymBroMotion.cardSwap, value: exercise.sets.count)
    }

    private var setListHeight: CGFloat {
        exercise.sets.reduce(0) { partial, set in
            partial + (liftedSetID == set.id ? liftedSetHeight : setRowHeight)
        }
    }

    private func setRow(index: Int, set: WorkoutSet) -> some View {
        let comparison = store.comparison(at: index, exercise: exercise)
        let lifted = liftedSetID == set.id

        return VStack(alignment: .leading, spacing: lifted ? 10 : 0) {
            HStack(spacing: 8) {
                SetEffortMark(effort: set.effort, size: lifted ? 26 : 20)

                    Text("\(index + 1)")
                        .font(GymBroType.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                        .frame(width: 14, alignment: .trailing)

                    if set.limbLoad != .bilateral {
                        Text(set.limbLoad.shortSymbol)
                            .font(GymBroType.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let comparison, let icon = comparison.systemImage {
                        Image(systemName: icon)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(comparison.tintIsPositive ? .green : .orange)
                    }
                    Spacer(minLength: 4)
                    Text("\(WorkoutFormatting.weight(set.weightKg)) × \(set.reps)")
                        .font(GymBroType.setValue)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

            if lifted {
                HStack(spacing: 6) {
                    ForEach(SetEffort.allCases) { option in
                        Button {
                            store.updateSetEffort(
                                exerciseID: exercise.id,
                                setID: set.id,
                                effort: option
                            )
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                                liftedSetID = nil
                            }
                            GymBroHaptics.selection()
                        } label: {
                            Label(option.shortTitle, systemImage: option.systemImage)
                                .font(GymBroType.caption)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(
                                    option == set.effort
                                        ? Color.primary.opacity(0.1)
                                        : Color.primary.opacity(0.04),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .gymBroHitTarget(extra: 4)
                    }
                    Spacer(minLength: 0)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, lifted ? 12 : 6)
        .padding(.horizontal, lifted ? 10 : 2)
        .frame(maxWidth: .infinity, minHeight: lifted ? 78 : 34, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(lifted ? 0.07 : 0))
                .shadow(color: .black.opacity(lifted ? 0.12 : 0), radius: lifted ? 14 : 0, y: lifted ? 6 : 0)
        }
        .scaleEffect(lifted ? 1.03 : 1, anchor: .center)
        .offset(y: lifted ? -2 : 0)
        .zIndex(lifted ? 1 : 0)
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0.26) {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                liftedSetID = lifted ? nil : set.id
            }
            GymBroHaptics.softImpact()
        }
    }

    private func effortTint(_ effort: SetEffort) -> Color {
        switch effort {
        case .warmup: .orange
        case .mid: .accentColor
        case .failure: .red
        }
    }

    private var plateStep: Double {
        WorkoutExerciseIntel.plateStep(for: limb)
    }

    private var logSetButton: some View {
        Button {
            logCurrentDraft()
        } label: {
            Label(L10n.text("Log"), systemImage: GymBroIcon.log)
                .font(GymBroType.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.regular)
        .sensoryFeedback(.success, trigger: store.lastSetInsight?.setID)
    }

    private func logCurrentDraft() {
        KeyboardDismiss.endEditing()
        store.logSet(
            exerciseID: exercise.id,
            reps: reps,
            weightKg: parsedWeight,
            limb: limb,
            effort: effort
        )
    }

    private func syncDraftsFromStore() {
        reps = store.workoutMeta.draftReps
        limb = store.workoutMeta.draftLimb
        weightText = WorkoutExerciseIntel.weightText(for: store.workoutMeta.draftWeightKg)
    }

    private var parsedWeight: Double? {
        let normalized = weightText.replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty else { return nil }
        return Double(normalized)
    }
}
