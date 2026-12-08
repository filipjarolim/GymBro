import SwiftUI
import UIKit

struct ActiveWorkoutView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(BroPresenceStore.self) private var bro
    @Environment(\.dismiss) private var dismiss

    @State private var showFinishConfirm = false
    @State private var showBodyMap = false
    @State private var showSessionSheet = true
    @State private var dockDetent: PresentationDetent = ActiveWorkoutDockDetent.compact
    @State private var muscleSide: MuscleBodySide = .front
    @State private var selectedMuscle: MuscleGroup?
    @State private var scrollTargetID: UUID?

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: GymBroSpacing.md) {
                        if session.exercises.isEmpty {
                            ContentUnavailableView(
                                "Add an exercise",
                                systemImage: GymBroIcon.dumbbell,
                                description: Text("Swipe the timer up, or tap + in the sheet.")
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, GymBroSpacing.xxl)
                        } else {
                            ForEach(Array(session.exercises.enumerated()), id: \.element.id) { index, exercise in
                                ActiveExerciseCard(
                                    exercise: exercise,
                                    isCurrent: store.currentExerciseID == exercise.id,
                                    highlightedMuscle: selectedMuscle
                                )
                                .id(exercise.id)
                                .gymBroAppearAnimation(index: index)
                            }
                        }
                    }
                    .gymBroScreenPadding()
                    .padding(.bottom, GymBroSpacing.Screen.bottomScrollClearance)
                    .animation(GymBroMotion.cardSwap, value: store.currentExerciseID)
                }
                .onChange(of: store.currentExerciseID) { _, id in
                    guard let id else { return }
                    withAnimation(.snappy) {
                        proxy.scrollTo(id, anchor: .center)
                    }
                }
                .onChange(of: scrollTargetID) { _, id in
                    guard let id else { return }
                    withAnimation(.snappy) {
                        proxy.scrollTo(id, anchor: .center)
                    }
                }
            }
            .gymBroKeyboardDismiss()
            .scrollIndicators(.hidden)
            .background(Color(.systemGroupedBackground))
            .gymBroChromeFades(bottomHeight: 120)
            .navigationTitle(session.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        store.isShowingActiveWorkout = false
                        dismiss()
                    } label: {
                        GymBroSymbol(name: GymBroIcon.minimize, size: 22)
                    }
                    .accessibilityLabel("Minimize workout")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showBodyMap = true
                        if !showSessionSheet {
                            showSessionSheet = true
                        }
                    } label: {
                        GymBroSymbol(name: GymBroIcon.bodyMap, size: 20)
                    }
                    .accessibilityLabel(L10n.text("Body map"))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if store.canUndoLastSet {
                        Button {
                            store.undoLastLoggedSet()
                        } label: {
                            GymBroSymbol(name: GymBroIcon.undo, size: 20)
                        }
                        .accessibilityLabel("Undo last set")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Session sheet", systemImage: "rectangle.bottomhalf.filled") {
                            showSessionSheet = true
                            dockDetent = .medium
                        }
                        Button("Finish workout", systemImage: GymBroIcon.finish) {
                            showFinishConfirm = true
                        }
                        Button("Discard", systemImage: GymBroIcon.discard, role: .destructive) {
                            store.discardActiveWorkout()
                            dismiss()
                        }
                        .gymBroDestructive()
                    } label: {
                        GymBroSymbol(name: GymBroIcon.more, size: 20)
                    }
                }
            }
            .gymBroKeyboardToolbar()
            .sheet(isPresented: $showSessionSheet) {
                sessionSheet
            }
            .confirmationDialog("Finish workout?", isPresented: $showFinishConfirm, titleVisibility: .visible) {
                Button("Finish") {
                    bro.celebrateBriefly()
                    store.finishWorkout()
                    dismiss()
                }
                Button("Save as preset and finish") {
                    bro.celebrateBriefly()
                    if let finished = store.finishWorkout() {
                        store.savePreset(from: finished)
                    }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("\(session.totalSets) sets logged")
            }
        }
        .interactiveDismissDisabled()
        .sensoryFeedback(.impact(weight: .light), trigger: store.actionTick)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            showSessionSheet = true
            dockDetent = ActiveWorkoutDockDetent.compact
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        // Keep the session dock alive — confirmation dialogs / background taps
        // can otherwise tear it down while a workout is still active.
        .onChange(of: showSessionSheet) { _, isPresented in
            guard !isPresented, store.activeSession != nil, !showFinishConfirm else { return }
            // Defer one runloop so SwiftUI finishes tearing down before re-presenting.
            DispatchQueue.main.async {
                guard store.activeSession != nil, !showFinishConfirm else { return }
                showSessionSheet = true
                dockDetent = ActiveWorkoutDockDetent.compact
            }
        }
        .onChange(of: store.currentExerciseID) { _, _ in
            guard store.activeSession != nil, !showFinishConfirm else { return }
            if !showSessionSheet {
                showSessionSheet = true
            }
        }
        .onChange(of: showFinishConfirm) { _, confirming in
            // After finish dialog closes, restore the dock if the session is still live.
            guard !confirming, store.activeSession != nil, !showSessionSheet else { return }
            DispatchQueue.main.async {
                showSessionSheet = true
            }
        }
    }

    private var sessionSheet: some View {
        ActiveWorkoutSessionSheet(
            session: session,
            detent: $dockDetent,
            onSelectExercise: { id in
                scrollTargetID = id
                store.setCurrentExercise(id)
            },
            onAdd: {},
            onFinish: { showFinishConfirm = true },
            onBodyMap: { showBodyMap = true }
        )
        .presentationDetents(ActiveWorkoutDockDetent.all, selection: $dockDetent)
        .presentationDragIndicator(.visible)
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        .presentationCornerRadius(GymBroSpacing.Radius.sheet)
        .interactiveDismissDisabled()
        .presentationContentInteraction(.scrolls)
        .sheet(isPresented: $showBodyMap) {
            ActiveWorkoutBodyMapSheet(
                session: session,
                selectedMuscle: $selectedMuscle,
                muscleSide: $muscleSide
            )
        }
    }

    private var session: WorkoutSession {
        store.activeSession ?? WorkoutSession(name: L10n.text("Workout"))
    }
}

struct ActiveWorkoutBodyMapSheet: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let session: WorkoutSession
    @Binding var selectedMuscle: MuscleGroup?
    @Binding var muscleSide: MuscleBodySide

    private var liveMuscleIntensities: [MuscleGroup: Double] {
        WorkoutMuscleIntel.normalizedIntensities(
            from: WorkoutMuscleIntel.aggregateSetCounts(in: session.exercises)
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                MuscleBodyMapView(
                    side: $muscleSide,
                    intensities: liveMuscleIntensities,
                    selected: $selectedMuscle,
                    pulseGroups: store.lastLoggedMuscleGroups,
                    pulseTrigger: store.musclePulseTick,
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
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onChange(of: selectedMuscle) { _, muscle in
            guard let muscle else { return }
            withAnimation(GymBroMotion.muscleHeat) {
                muscleSide = muscle.showsOnFront ? .front : .back
            }
        }
    }
}

struct ActiveRestControls: View {
    @Environment(WorkoutStore.self) private var store

    var body: some View {
        HStack(spacing: GymBroSpacing.sm) {
            restChip("−15") { store.adjustRest(bySeconds: -15) }

            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Text(WorkoutFormatting.duration(store.restRemaining))
                    .font(.subheadline.bold().monospacedDigit())
                    .contentTransition(.numericText())
                    .frame(minWidth: 52)
            }

            restChip("+15") { store.adjustRest(bySeconds: 15) }

            Spacer(minLength: GymBroSpacing.xxs)

            Button {
                store.skipRest()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.caption.weight(.bold))
                    .padding(GymBroSpacing.sm)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.mini)
            .accessibilityLabel("Skip rest")
        }
        .padding(.horizontal, GymBroSpacing.md)
        .padding(.vertical, GymBroSpacing.sm)
        .glassEffect(.regular, in: .rect(cornerRadius: GymBroSpacing.Radius.control))
    }

    private func restChip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.bold).monospacedDigit())
                .padding(.horizontal, GymBroSpacing.sm)
                .padding(.vertical, GymBroSpacing.xs)
        }
        .buttonStyle(.bordered)
        .controlSize(.mini)
    }
}

