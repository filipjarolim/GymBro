import SwiftUI

enum ActiveWorkoutDockDetent {
    static let compact = PresentationDetent.height(132)
    static let all: Set<PresentationDetent> = [compact, .medium, .large]
}

private enum ExerciseRowMetrics {
    static let height: CGFloat = 56
    static let spacing: CGFloat = 6
    static var stride: CGFloat { height + spacing }
}

/// Persistent bottom session sheet — one continuous layout (no compact/expanded swap).
struct ActiveWorkoutSessionSheet: View {
    @Environment(WorkoutStore.self) private var store

    let session: WorkoutSession
    @Binding var detent: PresentationDetent
    var onSelectExercise: (UUID) -> Void
    var onAdd: () -> Void
    var onFinish: () -> Void
    var onBodyMap: () -> Void

    @State private var showExercisePicker = false
    @State private var showSmartLog = false
    @State private var draggingID: UUID?
    @State private var dragTranslation: CGFloat = 0
    @State private var dragOriginIndex: Int = 0
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 56

    private var isCompact: Bool {
        detent == ActiveWorkoutDockDetent.compact
    }

    private var volume: Double {
        WorkoutAnalytics.volumeKg(of: session)
    }

    private var currentExercise: WorkoutExerciseEntry? {
        if let id = store.currentExerciseID {
            return session.exercises.first(where: { $0.id == id })
        }
        return session.exercises.last
    }

    private var completedExerciseCount: Int {
        session.exercises.filter { !$0.sets.isEmpty }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            if isCompact {
                compactHeader
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                expandedHeader
                    .padding(.horizontal, GymBroSpacing.Screen.horizontal)
                    .padding(.top, GymBroSpacing.sm)
                    .padding(.bottom, GymBroSpacing.xs)

                if store.isRestActive {
                    ActiveRestControls()
                        .padding(.horizontal, GymBroSpacing.md)
                        .padding(.bottom, GymBroSpacing.xs)
                }

                exerciseList
                    .frame(maxHeight: .infinity)

                actionBar
                    .padding(.horizontal, GymBroSpacing.Screen.horizontal)
                    .padding(.top, GymBroSpacing.xs)
                    .padding(.bottom, GymBroSpacing.sm)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(GymBroMotion.sheet, value: isCompact)
        .sensoryFeedback(.selection, trigger: detent)
        .sheet(isPresented: $showExercisePicker) {
            ExercisePickerView { name, wgerID, muscleGroups, limb in
                store.addExercise(
                    name: name,
                    wgerExerciseID: wgerID,
                    muscleGroups: muscleGroups,
                    plannedLimb: limb
                )
            }
        }
        .sheet(isPresented: $showSmartLog) {
            SmartLogSheet(mode: .workout)
        }
    }

    // MARK: - Compact

    private var compactHeader: some View {
        HStack(alignment: .center, spacing: GymBroSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                WorkoutElapsedTimerView(
                    startedAt: session.startedAt,
                    style: GymBroType.timerCompact
                )

                Text(compactSubtitle)
                    .font(GymBroType.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Spacer(minLength: GymBroSpacing.xs)

            if store.isRestActive {
                compactRestChip
            } else {
                GymBroSymbol(name: GymBroIcon.expandSheet, size: 16, weight: .bold)
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 34)
                    .background(
                        Color.primary.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
        }
        .padding(.horizontal, GymBroSpacing.Screen.horizontal)
        .padding(.vertical, GymBroSpacing.md)
        .contentShape(Rectangle())
        .onTapGesture {
            detent = .medium
            GymBroHaptics.selection()
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(L10n.text("Expand session sheet"))
    }

    private var compactSubtitle: String {
        if let current = currentExercise {
            return "\(current.name) · \(session.totalSets) sets"
        }
        return "\(session.totalSets) sets · \(session.exercises.count) lifts"
    }

    private var compactRestChip: some View {
        Button {
            store.skipRest()
        } label: {
            HStack(spacing: GymBroSpacing.xs) {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(WorkoutFormatting.duration(store.restRemaining))
                        .font(GymBroType.subheadline)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                GymBroSymbol(name: "forward.fill", size: 11, weight: .bold)
            }
            .foregroundStyle(.orange)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.orange.opacity(0.14), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Skip rest")
    }

    // MARK: - Expanded header

    private var expandedHeader: some View {
        HStack(alignment: .center, spacing: GymBroSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                WorkoutElapsedTimerView(
                    startedAt: session.startedAt,
                    style: GymBroType.timer
                )
                Text(session.name)
                    .font(GymBroType.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: GymBroSpacing.xs)

            VStack(alignment: .trailing, spacing: 1) {
                Text("\(session.totalSets) sets")
                    .font(GymBroType.callout)
                    .monospacedDigit()
                if volume > 0 {
                    Text(DashboardFormat.volume(volume))
                        .font(GymBroType.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
    }

    // MARK: - Live drag reorder list

    private var exerciseList: some View {
        Group {
            if session.exercises.isEmpty {
                ContentUnavailableView(
                    "No lifts yet",
                    systemImage: GymBroIcon.dumbbell,
                    description: Text("Tap Add to pick your first exercise.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: ExerciseRowMetrics.spacing) {
                        ForEach(Array(session.exercises.enumerated()), id: \.element.id) { index, exercise in
                            exerciseRow(index: index, exercise: exercise)
                                .frame(height: rowHeight)
                                .offset(y: offsetWhileDragging(for: index, id: exercise.id))
                                .zIndex(draggingID == exercise.id ? 20 : 0)
                                .scaleEffect(draggingID == exercise.id ? 1.04 : 1)
                                .shadow(
                                    color: draggingID == exercise.id ? Color.black.opacity(0.16) : .clear,
                                    radius: draggingID == exercise.id ? 18 : 0,
                                    y: draggingID == exercise.id ? 8 : 0
                                )
                                .animation(
                                    draggingID == nil ? GymBroMotion.sheet : .interactiveSpring(response: 0.28, dampingFraction: 0.86),
                                    value: session.exercises.map(\.id)
                                )
                                .animation(.interactiveSpring(response: 0.28, dampingFraction: 0.86), value: draggingID)
                        }
                    }
                    .padding(.horizontal, GymBroSpacing.Screen.horizontal)
                    .padding(.vertical, GymBroSpacing.xs)
                }
                .scrollIndicators(.hidden)
                .scrollDisabled(draggingID != nil)
            }
        }
    }

    /// Push neighbors aside while the dragged row follows the finger.
    private func offsetWhileDragging(for index: Int, id: UUID) -> CGFloat {
        guard let draggingID else { return 0 }
        if id == draggingID {
            return dragTranslation
        }
        let from = dragOriginIndex
        let predicted = predictedIndex(from: from, translation: dragTranslation)
        guard predicted != from else { return 0 }

        if from < predicted {
            // Dragging down — rows between shift up into the hole.
            if index > from && index <= predicted {
                return -rowStride
            }
        } else {
            // Dragging up — rows between shift down.
            if index >= predicted && index < from {
                return rowStride
            }
        }
        return 0
    }

    private func predictedIndex(from origin: Int, translation: CGFloat) -> Int {
        let shift = Int((translation / rowStride).rounded())
        return min(max(origin + shift, 0), session.exercises.count - 1)
    }

    private func exerciseRow(index: Int, exercise: WorkoutExerciseEntry) -> some View {
        let isCurrent = store.currentExerciseID == exercise.id
        let last = exercise.sets.last
        let isDragging = draggingID == exercise.id

        return HStack(spacing: GymBroSpacing.sm) {
            // Grip — only this starts the reorder drag (tap on row still selects).
            GymBroSymbol(name: GymBroIcon.reorder, size: 15, weight: .bold)
                .foregroundStyle(.tertiary)
                .frame(width: 28, height: rowHeight)
                .contentShape(Rectangle())
                .gesture(reorderGesture(for: exercise.id, at: index))
                .accessibilityLabel(L10n.text("Reorder"))

            Button {
                guard draggingID == nil else { return }
                onSelectExercise(exercise.id)
                GymBroHaptics.selection()
            } label: {
                HStack(spacing: GymBroSpacing.sm) {
                    Text("\(index + 1)")
                        .font(GymBroType.footnote)
                        .monospacedDigit()
                        .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)
                        .frame(width: 22, height: 22)
                        .background {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isCurrent ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.05))
                        }

                    VStack(alignment: .leading, spacing: 1) {
                        Text(exercise.name)
                            .font(isCurrent ? GymBroType.headline : GymBroType.callout)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        if let last {
                            Text("\(exercise.sets.count) · \(WorkoutFormatting.weight(last.weightKg)) × \(last.reps)")
                                .font(GymBroType.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        } else {
                            Text("Ready")
                                .font(GymBroType.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Spacer(minLength: 4)

                    if isCurrent {
                        Text("Now")
                            .font(GymBroType.caption)
                            .foregroundStyle(.gymBroAccent)
                    } else if !exercise.sets.isEmpty {
                        GymBroSymbol(name: GymBroIcon.log, size: 13)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.trailing, GymBroSpacing.sm)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isDragging)
        }
        .padding(.leading, 4)
        .background {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.control, style: .continuous)
                .fill(isCurrent ? Color.primary.opacity(0.07) : Color(.secondarySystemGroupedBackground).opacity(0.85))
        }
        .overlay {
            if isCurrent {
                RoundedRectangle(cornerRadius: GymBroSpacing.Radius.control, style: .continuous)
                    .strokeBorder(.gymBroAccent(opacity: 0.3), lineWidth: 1)
            }
        }
    }

    private func reorderGesture(for id: UUID, at index: Int) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .local)
            .onChanged { value in
                if draggingID == nil {
                    draggingID = id
                    dragOriginIndex = index
                    GymBroHaptics.softImpact()
                }
                guard draggingID == id else { return }

                let previousPredicted = predictedIndex(from: dragOriginIndex, translation: dragTranslation)
                dragTranslation = value.translation.height
                let nextPredicted = predictedIndex(from: dragOriginIndex, translation: dragTranslation)
                if nextPredicted != previousPredicted {
                    GymBroHaptics.selection()
                }
            }
            .onEnded { value in
                guard draggingID == id else { return }
                let target = predictedIndex(from: dragOriginIndex, translation: value.translation.height)
                withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.84)) {
                    if target != dragOriginIndex {
                        store.moveExercise(id: id, toIndex: target)
                    }
                    draggingID = nil
                    dragTranslation = 0
                }
            }
    }

    // MARK: - Actions

    private var rowStride: CGFloat { rowHeight + ExerciseRowMetrics.spacing }

    private var actionBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: GymBroSpacing.xs) {
                actionIcons
                finishButton
            }
            VStack(spacing: GymBroSpacing.xs) {
                HStack(spacing: GymBroSpacing.xs) {
                    actionIcons
                    Spacer(minLength: 0)
                }
                finishButton
            }
        }
    }

    @ViewBuilder
    private var actionIcons: some View {
        iconAction(systemImage: GymBroIcon.bodyMap, label: L10n.text("Body map"), action: onBodyMap)

        if store.canUndoLastSet {
            iconAction(systemImage: GymBroIcon.undo, label: L10n.text("Undo")) {
                store.undoLastLoggedSet()
            }
        }

        iconAction(systemImage: "sparkles", label: L10n.text("Smart log")) {
            showSmartLog = true
        }

        iconAction(systemImage: GymBroIcon.add, label: L10n.text("Add")) {
            showExercisePicker = true
            onAdd()
        }

        if store.advanceAvailable {
            iconAction(systemImage: GymBroIcon.next, label: L10n.text("Next")) {
                _ = store.advanceToNextExercise()
            }
        }
    }

    private var finishButton: some View {
        Button(action: onFinish) {
            Label(L10n.text("Finish"), systemImage: GymBroIcon.finish)
                .font(GymBroType.subheadline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .labelStyle(.titleAndIcon)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.regular)
    }

    private func iconAction(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            GymBroSymbol(name: systemImage, size: 17)
                .frame(width: 40, height: 36)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(label)
    }
}

extension WorkoutStore {
    var advanceAvailable: Bool {
        nextExerciseHint != nil
    }
}
