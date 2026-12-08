import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class WorkoutStore {
    var snapshot: WorkoutSnapshot
    private(set) var actionTick = 0
    private(set) var history: [WorkoutSession] = []
    private(set) var activeSession: WorkoutSession?
    private(set) var workoutMeta = ActiveWorkoutMeta.default

    private(set) var canUndoLastSet = false
    private var undoLastSetTarget: (exerciseID: UUID, setID: UUID)?
    private var undoRestEndsAtBeforeLog: Date?
    private(set) var lastSetInsight: WorkoutExerciseIntel.LogInsight?
    /// Brief coaching chip after a smart draft change (overload / backoff).
    private(set) var draftCoachMessage: String?
    private(set) var musclePulseTick = 0
    private(set) var lastLoggedMuscleGroups: [MuscleGroup] = []
    private var historyIndex = ExerciseHistoryIndex.empty
    /// 28-day muscle heat for Home. Rebuilt only when history changes.
    private(set) var recentMuscleIntensities: [MuscleGroup: Double] = [:]
    private var diskStamp = WorkoutPersistence.stamp()
    private var insightClearTask: Task<Void, Never>?
    private var coachClearTask: Task<Void, Never>?
    private var restDeadline: Task<Void, Never>?

    var defaultRestSeconds: Int {
        get { GymBroUserPreferences.defaultRestSeconds }
        set {
            GymBroUserPreferences.defaultRestSeconds = newValue
            workoutMeta.defaultRestSeconds = GymBroUserPreferences.defaultRestSeconds
            persistMeta()
        }
    }

    var restEndsAt: Date? {
        workoutMeta.restEndsAt
    }

    var isShowingActiveWorkout = false

    init() {
        snapshot = WorkoutSnapshot.load()
        reloadFromDisk()
    }

    var hasActiveWorkout: Bool { activeSession != nil }

    var isRestActive: Bool {
        guard let restEndsAt else { return false }
        return restEndsAt > .now
    }

    var restRemaining: TimeInterval {
        guard let restEndsAt else { return 0 }
        return max(0, restEndsAt.timeIntervalSinceNow)
    }

    var currentExerciseID: UUID? {
        workoutMeta.currentExerciseID
    }

    func refreshFromSharedStorage() {
        let stamp = WorkoutPersistence.stamp()
        guard stamp != diskStamp else {
            reconcileRestFromDisk()
            return
        }
        snapshot = WorkoutSnapshot.load()
        reloadFromDisk()
    }

    func reloadFromDisk() {
        var loaded = WorkoutPersistence.loadHistory().sorted { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }
        #if DEBUG
        let seeded = WorkoutSampleSessions.merging(into: loaded)
        if seeded.count != loaded.count {
            loaded = seeded
            WorkoutPersistence.saveHistory(loaded)
        }
        #endif
        history = loaded
        activeSession = WorkoutPersistence.loadActive()
        workoutMeta = WorkoutPersistence.loadMeta()
        diskStamp = WorkoutPersistence.stamp()
        refreshDerivedHistory()
        reconcileRestFromDisk()
        armRestDeadline()
        syncSnapshotFromHistory()
        LiveActivityUpdater.refresh(session: activeSession, meta: workoutMeta)
        clearUndoState()
    }

    func suggestion(for exercise: WorkoutExerciseEntry) -> WorkoutExerciseIntel.Suggestion? {
        WorkoutExerciseIntel.suggestion(
            wgerExerciseID: exercise.wgerExerciseID,
            name: exercise.name,
            index: historyIndex,
            currentSessionSets: exercise.sets
        )
    }

    func comparison(at setIndex: Int, exercise: WorkoutExerciseEntry) -> WorkoutExerciseIntel.SetComparison? {
        WorkoutExerciseIntel.comparisonForSet(
            at: setIndex,
            sets: exercise.sets,
            wgerExerciseID: exercise.wgerExerciseID,
            name: exercise.name,
            historyIndex: historyIndex
        )
    }

    private func refreshDerivedHistory() {
        historyIndex = ExerciseHistoryIndex.build(from: history)
        let levels = WorkoutAnalytics.muscleSetLevels(from: history, periodDays: 28)
        recentMuscleIntensities = Dictionary(uniqueKeysWithValues: levels.map { ($0.group, $0.intensity) })
    }

    private func persistActive() {
        WorkoutPersistence.saveActive(activeSession)
    }

    private func persistMeta() {
        WorkoutPersistence.saveMeta(workoutMeta)
    }

    private func persistHistory() {
        WorkoutPersistence.saveHistory(history)
        diskStamp = WorkoutPersistence.stamp()
    }

    private func syncSnapshotFromHistory() {
        var next = WorkoutSnapshot.load()
        let newStreak = WorkoutStreakCalculator.streakDays(from: history)
        let newTitle = history.first?.name ?? activeSession?.name ?? next.lastWorkoutTitle
        guard next.streakDays != newStreak || next.lastWorkoutTitle != newTitle else {
            snapshot = next
            return
        }
        next.streakDays = newStreak
        next.lastWorkoutTitle = newTitle
        next.save()
        WidgetCenter.shared.reloadAllTimelines()
        snapshot = next
    }

    private func bumpAction() {
        actionTick &+= 1
    }

    private func syncLiveActivityAndNotify() {
        persistActive()
        persistMeta()
        diskStamp = WorkoutPersistence.stamp()
        LiveActivityUpdater.refresh(session: activeSession, meta: workoutMeta)
    }

    private func currentExerciseName() -> String {
        guard let session = activeSession else { return L10n.text("Exercise") }
        if let id = workoutMeta.currentExerciseID,
           let match = session.exercises.first(where: { $0.id == id })
        {
            return match.name
        }
        return session.currentExerciseName
    }

    /// One sleep until rest ends. The clock label ticks on its own; the store does not republish every second.
    private func armRestDeadline() {
        restDeadline?.cancel()
        restDeadline = nil
        guard let end = workoutMeta.restEndsAt else { return }
        guard let delay = RestDeadline.wait(until: end, now: .now) else {
            reconcileRestFromDisk()
            return
        }
        restDeadline = Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay + 0.02))
            guard !Task.isCancelled else { return }
            reconcileRestFromDisk()
        }
    }

    private func reconcileRestFromDisk() {
        guard let end = workoutMeta.restEndsAt else { return }
        if end <= .now {
            restDeadline?.cancel()
            restDeadline = nil
            let exerciseName = currentExerciseName()
            workoutMeta.restEndsAt = nil
            persistMeta()
            if isShowingActiveWorkout {
                GymBroHaptics.success()
            }
            LiveActivityUpdater.refresh(
                session: activeSession,
                meta: workoutMeta,
                alert: .restComplete(
                    exerciseName: exerciseName,
                    draftLabel: WorkoutActivityAttributes.ContentState.formatLoad(
                        weightKg: workoutMeta.draftWeightKg,
                        reps: workoutMeta.draftReps
                    )
                )
            )
            bumpAction()
        }
    }

    // MARK: - Session lifecycle

    func beginWorkout(from preset: WorkoutPreset) {
        reloadFromDisk()
        guard activeSession == nil else {
            isShowingActiveWorkout = true
            return
        }
        beginWorkout(named: preset.name)

        for item in preset.exercises {
            let groups = item.muscleGroupRawValues.compactMap(MuscleGroup.init(rawValue:))
            addExercise(
                name: item.name,
                wgerExerciseID: item.wgerExerciseID,
                muscleGroups: groups,
                note: item.note,
                plannedReps: item.targetReps,
                plannedWeightKg: item.targetWeightKg,
                plannedLimb: item.limb
            )
        }

        if let firstID = activeSession?.exercises.first?.id {
            workoutMeta.currentExerciseID = firstID
            if let first = activeSession?.exercises.first {
                applySuggestion(from: first)
            }
            persistMeta()
            bumpAction()
        }
    }

    /// Same exercises + last working targets — the usual “I’m doing that session again” path.
    func beginWorkout(repeating session: WorkoutSession) {
        beginWorkout(from: WorkoutPreset(from: session))
    }

    func deleteSession(id: UUID) {
        let before = history.count
        history.removeAll { $0.id == id }
        guard history.count != before else { return }
        refreshDerivedHistory()
        persistHistory()
        syncSnapshotFromHistory()
        GymBroHaptics.warning()
        bumpAction()
    }

    /// Most recent finished exercise matching this lift (for “last time” progress).
    func priorExercise(matching exercise: WorkoutExerciseEntry) -> WorkoutExerciseEntry? {
        for session in history where session.isStrengthWorkout {
            if let match = session.exercises.first(where: { candidate in
                if let id = exercise.wgerExerciseID, candidate.wgerExerciseID == id { return true }
                return candidate.name.compare(
                    exercise.name,
                    options: [.caseInsensitive, .diacriticInsensitive]
                ) == .orderedSame
            }) {
                return match
            }
        }
        return nil
    }

    var historyIndexForUI: ExerciseHistoryIndex { historyIndex }

    func savePreset(from session: WorkoutSession) {
        var presets = WorkoutPersistence.loadPresets()
        let built = WorkoutPreset(from: session)
        if let index = presets.firstIndex(where: {
            $0.name.compare(built.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }) {
            presets[index].exercises = built.exercises
        } else {
            presets.insert(built, at: 0)
        }
        WorkoutPersistence.savePresets(presets)
    }

    func savePreset(_ preset: WorkoutPreset) {
        var presets = WorkoutPersistence.loadPresets()
        if let index = presets.firstIndex(where: { $0.id == preset.id }) {
            presets[index] = preset
        } else if let index = presets.firstIndex(where: {
            $0.name.compare(preset.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }) {
            presets[index].exercises = preset.exercises
            presets[index].name = preset.name
        } else {
            presets.insert(preset, at: 0)
        }
        WorkoutPersistence.savePresets(presets)
    }

    func beginWorkout(named name: String) {
        reloadFromDisk()
        if activeSession != nil {
            isShowingActiveWorkout = true
            return
        }

        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        activeSession = WorkoutSession(name: trimmed.isEmpty ? L10n.text("Workout") : trimmed, activityKind: .strength)
        var meta = ActiveWorkoutMeta()
        GymBroUserPreferences.applyDefaultRest(to: &meta)
        workoutMeta = meta
        syncLiveActivityAndNotify()
        isShowingActiveWorkout = true
        GymBroHaptics.mediumImpact()
        bumpAction()
    }

    func resumeActiveWorkout() {
        reloadFromDisk()
        guard activeSession != nil else { return }
        isShowingActiveWorkout = true
        GymBroHaptics.lightImpact()
    }

    @discardableResult
    func finishWorkout() -> WorkoutSession? {
        guard var session = activeSession else { return nil }
        workoutMeta.restEndsAt = nil
        lastSetInsight = nil
        WorkoutNotificationScheduler.cancelRestNotification()
        session.endedAt = .now
        backfillMuscleTags(in: &session)
        history.insert(session, at: 0)
        refreshDerivedHistory()
        activeSession = nil
        WorkoutPersistence.clearMeta()
        workoutMeta = ActiveWorkoutMeta()
        GymBroUserPreferences.applyDefaultRest(to: &workoutMeta)
        persistActive()
        persistHistory()

        var snap = WorkoutSnapshot.load()
        snap.lastWorkoutTitle = session.name
        snap.streakDays = WorkoutStreakCalculator.streakDays(from: history)
        snap.commit()
        snapshot = WorkoutSnapshot.load()

        LiveActivityUpdater.endAll(summarySession: session)
        isShowingActiveWorkout = false
        GymBroHaptics.success()
        bumpAction()

        if session.isStrengthWorkout {
            Task {
                await HealthKitService.shared.exportSession(session)
            }
        }
        return session
    }

    func discardActiveWorkout() {
        workoutMeta.restEndsAt = nil
        WorkoutNotificationScheduler.cancelRestNotification()
        activeSession = nil
        WorkoutPersistence.clearMeta()
        workoutMeta = ActiveWorkoutMeta()
        GymBroUserPreferences.applyDefaultRest(to: &workoutMeta)
        persistActive()
        LiveActivityUpdater.endAll(summarySession: nil)
        isShowingActiveWorkout = false
        GymBroHaptics.warning()
        bumpAction()
    }

    // MARK: - Exercises & sets

    func setCurrentExercise(_ id: UUID) {
        guard workoutMeta.currentExerciseID != id else { return }
        if let previous = workoutMeta.currentExerciseID {
            workoutMeta.rememberDraft(for: previous)
        }
        workoutMeta.currentExerciseID = id
        if workoutMeta.restoreDraft(for: id) {
            // Keep restored per-exercise drafts.
        } else if let exercise = activeSession?.exercises.first(where: { $0.id == id }) {
            applySuggestion(from: exercise)
        }
        workoutMeta.rememberDraft(for: id)
        syncLiveActivityAndNotify()
        GymBroHaptics.selection()
        bumpAction()
    }

    func moveExercises(from source: IndexSet, to destination: Int) {
        guard var session = activeSession else { return }
        session.exercises.move(fromOffsets: source, toOffset: destination)
        activeSession = session
        syncLiveActivityAndNotify()
        GymBroHaptics.softImpact()
        bumpAction()
    }

    /// Live reorder helper — move one exercise to an absolute index.
    func moveExercise(id: UUID, toIndex: Int) {
        guard var session = activeSession,
              let from = session.exercises.firstIndex(where: { $0.id == id })
        else { return }
        let clamped = min(max(toIndex, 0), session.exercises.count - 1)
        guard from != clamped else { return }
        let item = session.exercises.remove(at: from)
        session.exercises.insert(item, at: clamped)
        activeSession = session
        syncLiveActivityAndNotify()
        GymBroHaptics.selection()
        bumpAction()
    }

    func clearLastSetInsight() {
        lastSetInsight = nil
        bumpAction()
    }

    func clearDraftCoachMessage() {
        draftCoachMessage = nil
    }

    /// Advance focus to the next unfinished exercise, if any.
    @discardableResult
    func advanceToNextExercise() -> Bool {
        guard let session = activeSession,
              let currentID = workoutMeta.currentExerciseID,
              let index = session.exercises.firstIndex(where: { $0.id == currentID })
        else { return false }

        let nextIndex = session.exercises.index(after: index)
        guard nextIndex < session.exercises.endIndex else { return false }
        setCurrentExercise(session.exercises[nextIndex].id)
        return true
    }

    var nextExerciseHint: (id: UUID, name: String)? {
        guard let session = activeSession,
              let currentID = workoutMeta.currentExerciseID,
              let index = session.exercises.firstIndex(where: { $0.id == currentID })
        else { return nil }
        let nextIndex = session.exercises.index(after: index)
        guard nextIndex < session.exercises.endIndex else { return nil }
        let next = session.exercises[nextIndex]
        return (next.id, next.name)
    }

    func addExercise(
        name: String,
        wgerExerciseID: Int? = nil,
        muscleGroups: [MuscleGroup] = [],
        note: String? = nil,
        plannedReps: Int? = nil,
        plannedWeightKg: Double? = nil,
        plannedLimb: LimbLoad? = nil
    ) {
        if activeSession == nil {
            beginWorkout(named: L10n.text("Workout"))
        }
        guard var session = activeSession else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var tags = muscleGroups.map(\.rawValue)
        if tags.isEmpty, let wgerExerciseID {
            tags = ExerciseMuscleCache.groups(forWgerExerciseID: wgerExerciseID).map(\.rawValue)
        }

        let entry = WorkoutExerciseEntry(
            wgerExerciseID: wgerExerciseID,
            name: trimmed,
            muscleGroupRawValues: tags,
            note: note,
            plannedReps: plannedReps,
            plannedWeightKg: plannedWeightKg,
            plannedLimb: plannedLimb
        )
        if let previous = workoutMeta.currentExerciseID {
            workoutMeta.rememberDraft(for: previous)
        }
        session.exercises.append(entry)
        activeSession = session
        workoutMeta.currentExerciseID = entry.id
        applySuggestion(from: entry)
        workoutMeta.rememberDraft(for: entry.id)
        WorkoutSessionService.rememberRecent(name: trimmed, wgerExerciseID: wgerExerciseID)
        syncLiveActivityAndNotify()
        GymBroHaptics.selection()
        bumpAction()

        if tags.isEmpty, let wgerExerciseID {
            enrichMuscleTags(for: entry.id, wgerExerciseID: wgerExerciseID)
        } else if !muscleGroups.isEmpty, let wgerExerciseID {
            ExerciseMuscleCache.store(groups: muscleGroups, forWgerExerciseID: wgerExerciseID)
        }
    }

    private func enrichMuscleTags(for exerciseID: UUID, wgerExerciseID: Int) {
        Task {
            let groups = await ExerciseMuscleResolver.shared.fetchAndCache(wgerExerciseID: wgerExerciseID)
            guard !groups.isEmpty else { return }
            await MainActor.run {
                applyMuscleGroups(groups, to: exerciseID)
            }
        }
    }

    private func applyMuscleGroups(_ groups: [MuscleGroup], to exerciseID: UUID) {
        guard var session = activeSession else { return }
        guard let index = session.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        session.exercises[index].muscleGroupRawValues = groups.map(\.rawValue)
        activeSession = session
        persistActive()
        bumpAction()
    }

    private func backfillMuscleTags(in session: inout WorkoutSession) {
        for index in session.exercises.indices {
            guard session.exercises[index].muscleGroupRawValues.isEmpty else { continue }
            guard let wgerID = session.exercises[index].wgerExerciseID else { continue }
            let cached = ExerciseMuscleCache.groups(forWgerExerciseID: wgerID)
            guard !cached.isEmpty else { continue }
            session.exercises[index].muscleGroupRawValues = cached.map(\.rawValue)
        }
    }

    private func applySuggestion(from exercise: WorkoutExerciseEntry) {
        if let suggestion = suggestion(for: exercise) {
            workoutMeta.draftReps = suggestion.reps
            workoutMeta.draftWeightKg = suggestion.weightKg
            workoutMeta.draftLimb = exercise.plannedLimb ?? suggestion.limb
            return
        }
        if let plannedReps = exercise.plannedReps {
            workoutMeta.draftReps = plannedReps
            workoutMeta.draftWeightKg = exercise.plannedWeightKg
            workoutMeta.draftLimb = exercise.plannedLimb ?? .bilateral
            return
        }
        workoutMeta.draftReps = 10
        workoutMeta.draftWeightKg = nil
        workoutMeta.draftLimb = exercise.plannedLimb ?? .bilateral
    }

    func logSet(
        exerciseID: UUID,
        reps: Int,
        weightKg: Double?,
        limb: LimbLoad,
        effort: SetEffort = .mid,
        restAfter: Bool = true
    ) {
        guard var session = activeSession else { return }
        guard let index = session.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }

        if let previous = workoutMeta.currentExerciseID, previous != exerciseID {
            workoutMeta.rememberDraft(for: previous)
        }
        workoutMeta.currentExerciseID = exerciseID

        undoRestEndsAtBeforeLog = workoutMeta.restEndsAt
        let set = WorkoutSet(weightKg: weightKg, reps: max(1, reps), limbLoad: limb, effort: effort)
        let exercise = session.exercises[index]
        let setsBefore = exercise.sets
        lastSetInsight = WorkoutExerciseIntel.insightForLogging(
            exerciseID: exerciseID,
            setID: set.id,
            wgerExerciseID: exercise.wgerExerciseID,
            name: exercise.name,
            index: historyIndex,
            existingSets: setsBefore,
            newReps: set.reps,
            newWeight: set.weightKg,
            limb: set.limbLoad
        )
        scheduleInsightClear(for: set.id)

        let next = WorkoutExerciseIntel.nextDraft(
            loggedReps: set.reps,
            loggedWeight: set.weightKg,
            limb: set.limbLoad,
            effort: effort,
            wgerExerciseID: exercise.wgerExerciseID,
            name: exercise.name,
            index: historyIndex,
            sessionSetsBeforeLog: setsBefore
        )
        workoutMeta.draftReps = next.reps
        workoutMeta.draftWeightKg = next.weightKg
        workoutMeta.draftLimb = next.limb
        workoutMeta.rememberDraft(for: exerciseID)

        if let coach = next.coach.message {
            showDraftCoach(coach)
        } else {
            draftCoachMessage = nil
        }

        session.exercises[index].sets.append(set)
        activeSession = session
        undoLastSetTarget = (exerciseID, set.id)
        canUndoLastSet = true

        let loggedGroups = WorkoutMuscleIntel.groups(for: session.exercises[index])
        if !loggedGroups.isEmpty {
            lastLoggedMuscleGroups = loggedGroups
            musclePulseTick &+= 1
        }

        if restAfter {
            let seconds = WorkoutExerciseIntel.restSeconds(
                for: effort,
                defaultRest: workoutMeta.defaultRestSeconds
            )
            startRestTimer(seconds: seconds)
        } else {
            syncLiveActivityAndNotify()
        }
        GymBroHaptics.logSet(comparison: lastSetInsight?.comparison ?? .sameAsLast)
        bumpAction()
    }

    private func scheduleInsightClear(for setID: UUID) {
        insightClearTask?.cancel()
        insightClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3.5))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.lastSetInsight?.setID == setID else { return }
                self.lastSetInsight = nil
                self.bumpAction()
            }
        }
    }

    private func showDraftCoach(_ message: String) {
        draftCoachMessage = message
        coachClearTask?.cancel()
        coachClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.draftCoachMessage == message else { return }
                self.draftCoachMessage = nil
                self.bumpAction()
            }
        }
    }

    func updateSetEffort(exerciseID: UUID, setID: UUID, effort: SetEffort) {
        guard var session = activeSession else { return }
        guard let exerciseIndex = session.exercises.firstIndex(where: { $0.id == exerciseID }),
              let setIndex = session.exercises[exerciseIndex].sets.firstIndex(where: { $0.id == setID })
        else { return }
        session.exercises[exerciseIndex].sets[setIndex].effort = effort
        activeSession = session
        persistActive()
        GymBroHaptics.selection()
        bumpAction()
    }

    func undoLastLoggedSet() {
        guard let target = undoLastSetTarget else { return }
        guard var session = activeSession else { return }
        guard let exerciseIndex = session.exercises.firstIndex(where: { $0.id == target.exerciseID }) else {
            clearUndoState()
            return
        }
        let hadSet = session.exercises[exerciseIndex].sets.contains { $0.id == target.setID }
        session.exercises[exerciseIndex].sets.removeAll { $0.id == target.setID }
        activeSession = session

        if hadSet {
            workoutMeta.restEndsAt = undoRestEndsAtBeforeLog
            if workoutMeta.restEndsAt == nil {
                WorkoutNotificationScheduler.cancelRestNotification()
            } else if let end = workoutMeta.restEndsAt {
                WorkoutNotificationScheduler.scheduleRestCompletion(
                    at: end,
                    exerciseName: currentExerciseName(),
                    nextReps: workoutMeta.draftReps,
                    nextWeightKg: workoutMeta.draftWeightKg
                )
            }
            syncLiveActivityAndNotify()
            GymBroHaptics.lightImpact()
            bumpAction()
        }
        clearUndoState()
    }

    private func clearUndoState() {
        undoLastSetTarget = nil
        undoRestEndsAtBeforeLog = nil
        canUndoLastSet = false
        lastSetInsight = nil
        draftCoachMessage = nil
        insightClearTask?.cancel()
        coachClearTask?.cancel()
    }

    func logSetForExercise(
        named name: String,
        wgerExerciseID: Int? = nil,
        reps: Int? = nil,
        weightKg: Double? = nil,
        limb: LimbLoad? = nil,
        restAfter: Bool = true
    ) {
        if activeSession == nil {
            beginWorkout(named: L10n.text("Quick session"))
        }
        guard var session = activeSession else { return }

        let useReps = reps ?? workoutMeta.draftReps
        let useWeight = weightKg ?? workoutMeta.draftWeightKg
        let useLimb = limb ?? workoutMeta.draftLimb

        if let wgerExerciseID,
           let index = session.exercises.firstIndex(where: { $0.wgerExerciseID == wgerExerciseID })
        {
            logSet(exerciseID: session.exercises[index].id, reps: useReps, weightKg: useWeight, limb: useLimb, restAfter: restAfter)
            return
        }

        if let index = session.exercises.firstIndex(where: { $0.name == name }) {
            logSet(exerciseID: session.exercises[index].id, reps: useReps, weightKg: useWeight, limb: useLimb, restAfter: restAfter)
            return
        }

        addExercise(name: name, wgerExerciseID: wgerExerciseID)
        guard let entry = activeSession?.exercises.last else { return }
        logSet(exerciseID: entry.id, reps: useReps, weightKg: useWeight, limb: useLimb, restAfter: restAfter)
    }

    func logSmartWorkout(_ parse: SmartWorkoutParse) {
        let moves = WorkoutGrounding.ground(parse.exercises)
        for (moveIndex, move) in moves.enumerated() {
            let sets = min(max(move.sets, 1), WorkoutGrounding.maxSets)
            let reps = min(max(move.reps, 1), WorkoutGrounding.maxReps)
            let weight = move.weightKg > 0 ? min(move.weightKg, WorkoutGrounding.maxKg) : nil
            for setIndex in 0..<sets {
                let isLast = moveIndex == moves.count - 1 && setIndex == sets - 1
                logSetForExercise(
                    named: move.name,
                    reps: reps,
                    weightKg: weight,
                    restAfter: isLast
                )
            }
        }
    }

    func logSmartFood(_ items: [SmartFoodItem], into food: FoodDiaryStore) {
        for item in items {
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard name.count >= 2 else { continue }
            let grams = min(max(item.grams, 1), 2000)
            let meal = MealSlot(rawValue: item.meal.lowercased()) ?? MealSlot.suggested()
            let calories = min(max(item.calories, 0), 4000)
            let fromTable = FoodStaples.matchesTable(name: name, grams: grams, calories: calories)
            food.log(
                FoodLogEntry(
                    productCode: fromTable ? "local-staple" : "on-device-estimate",
                    name: name,
                    brands: fromTable ? L10n.text("Local food table") : L10n.text("On-device estimate"),
                    grams: grams,
                    meal: meal,
                    calories: calories,
                    proteinG: min(max(item.protein, 0), 300),
                    carbsG: min(max(item.carbs, 0), 500),
                    fatG: min(max(item.fat, 0), 300),
                    fiberG: min(max(item.fiber, 0), 80)
                )
            )
        }
    }

    func logCurrentSetFromShortcut(limb: LimbLoad, reps: Int? = nil) {
        if activeSession == nil {
            beginWorkout(named: L10n.text("Quick session"))
        }
        do {
            _ = try WorkoutSessionService.logCurrentSet(reps: reps, limb: limb)
            reloadFromDisk()
            GymBroHaptics.success()
            bumpAction()
        } catch {
            GymBroHaptics.warning()
        }
    }

    func removeSet(exerciseID: UUID, setID: UUID) {
        guard var session = activeSession else { return }
        guard let exerciseIndex = session.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        session.exercises[exerciseIndex].sets.removeAll { $0.id == setID }
        activeSession = session
        if undoLastSetTarget?.setID == setID {
            clearUndoState()
        }
        syncLiveActivityAndNotify()
        GymBroHaptics.lightImpact()
        bumpAction()
    }

    // MARK: - Rest timer

    func startRestTimer(seconds: Int) {
        workoutMeta.restEndsAt = Date().addingTimeInterval(TimeInterval(max(5, seconds)))
        syncLiveActivityAndNotify()
        WorkoutNotificationScheduler.scheduleRestCompletion(
            at: workoutMeta.restEndsAt!,
            exerciseName: currentExerciseName(),
            nextReps: workoutMeta.draftReps,
            nextWeightKg: workoutMeta.draftWeightKg
        )
        armRestDeadline()
        GymBroHaptics.lightImpact()
    }

    func adjustRest(bySeconds delta: Int) {
        if let end = workoutMeta.restEndsAt, end > .now {
            let next = end.addingTimeInterval(TimeInterval(delta))
            if next <= .now {
                skipRest()
                return
            }
            workoutMeta.restEndsAt = next
        } else {
            startRestTimer(seconds: max(15, delta))
            return
        }
        syncLiveActivityAndNotify()
        if let end = workoutMeta.restEndsAt {
            WorkoutNotificationScheduler.scheduleRestCompletion(
                at: end,
                exerciseName: currentExerciseName(),
                nextReps: workoutMeta.draftReps,
                nextWeightKg: workoutMeta.draftWeightKg
            )
        }
        armRestDeadline()
        GymBroHaptics.selection()
        bumpAction()
    }

    func skipRest() {
        restDeadline?.cancel()
        restDeadline = nil
        workoutMeta.restEndsAt = nil
        WorkoutNotificationScheduler.cancelRestNotification()
        syncLiveActivityAndNotify()
        GymBroHaptics.selection()
        bumpAction()
    }

    var isCardioPaused: Bool { workoutMeta.cardioPaused }

    func toggleCardioPause() {
        workoutMeta.cardioPaused.toggle()
        persistMeta()
        bumpAction()
    }

    func appendRoutePoint(latitude: Double, longitude: Double, speedMps: Double?) {
        guard var session = activeSession, !workoutMeta.cardioPaused else { return }
        let point = RouteCoordinate(latitude: latitude, longitude: longitude, recordedAt: .now)
        var route = session.route ?? []
        if let last = route.last {
            session.distanceMeters = (session.distanceMeters ?? 0) + Self.metersBetween(last, point)
        }
        route.append(point)
        session.route = route
        workoutMeta.lastSpeedMps = speedMps
        activeSession = session
        persistActive()
        persistMeta()
    }

    private static func metersBetween(_ start: RouteCoordinate, _ end: RouteCoordinate) -> Double {
        let earth = 6_371_000.0
        let lat1 = start.latitude * .pi / 180
        let lat2 = end.latitude * .pi / 180
        let dLat = (end.latitude - start.latitude) * .pi / 180
        let dLon = (end.longitude - start.longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earth * atan2(sqrt(a), sqrt(1 - a))
    }
}
