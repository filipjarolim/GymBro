import Foundation

struct WorkoutSetLogResult: Sendable {
    let workoutName: String
    let exerciseName: String
    let setNumber: Int
    let reps: Int
    let limb: LimbLoad
    let weightKg: Double?
}

enum WorkoutSessionService {
    static func ensureActiveWorkout(named name: String? = nil) -> WorkoutSession {
        if let active = WorkoutPersistence.loadActive() {
            return active
        }
        let session = WorkoutSession(name: name ?? L10n.text("Quick session"))
        WorkoutPersistence.saveActive(session)
        var meta = WorkoutPersistence.loadMeta()
        GymBroUserPreferences.applyDefaultRest(to: &meta)
        WorkoutPersistence.saveMeta(meta)
        return session
    }

    /// Control Center / widgets often log before an exercise is picked — use recent or a placeholder.
    static func ensureCurrentExercise(session: inout WorkoutSession, meta: inout ActiveWorkoutMeta) {
        if let currentID = meta.currentExerciseID,
           session.exercises.contains(where: { $0.id == currentID })
        {
            return
        }
        if let last = session.exercises.last {
            meta.currentExerciseID = last.id
            return
        }

        let name = WorkoutPersistence.loadRecentExercises().first?.name ?? L10n.text("Quick lift")
        let entry = WorkoutExerciseEntry(name: name)
        session.exercises.append(entry)
        meta.currentExerciseID = entry.id
        WorkoutPersistence.saveActive(session)
    }

    static func addExercise(name: String, wgerExerciseID: Int?) {
        var session = ensureActiveWorkout()
        let entry = WorkoutExerciseEntry(wgerExerciseID: wgerExerciseID, name: name)
        session.exercises.append(entry)
        WorkoutPersistence.saveActive(session)

        var meta = WorkoutPersistence.loadMeta()
        meta.currentExerciseID = entry.id
        WorkoutPersistence.saveMeta(meta)

        rememberRecent(name: name, wgerExerciseID: wgerExerciseID)
        notifyChange()
    }

    static func setCurrentExercise(id: UUID) {
        var meta = WorkoutPersistence.loadMeta()
        meta.currentExerciseID = id
        WorkoutPersistence.saveMeta(meta)
        notifyChange()
    }

    static func logCurrentSet(
        reps: Int? = nil,
        weightKg: Double? = nil,
        limb: LimbLoad? = nil,
        restAfter: Bool = true
    ) throws -> WorkoutSetLogResult {
        var session = ensureActiveWorkout()
        var meta = WorkoutPersistence.loadMeta()
        ensureCurrentExercise(session: &session, meta: &meta)

        let exerciseIndex: Int
        if let currentID = meta.currentExerciseID,
           let idx = session.exercises.firstIndex(where: { $0.id == currentID })
        {
            exerciseIndex = idx
        } else {
            exerciseIndex = session.exercises.count - 1
            meta.currentExerciseID = session.exercises[exerciseIndex].id
        }

        let useReps = reps ?? meta.draftReps
        let useWeight = weightKg ?? meta.draftWeightKg
        let useLimb = limb ?? meta.draftLimb

        let set = WorkoutSet(weightKg: useWeight, reps: max(1, useReps), limbLoad: useLimb)
        session.exercises[exerciseIndex].sets.append(set)
        WorkoutPersistence.saveActive(session)

        meta.draftReps = useReps
        meta.draftWeightKg = useWeight
        meta.draftLimb = useLimb
        if let exerciseID = meta.currentExerciseID {
            meta.rememberDraft(for: exerciseID)
        }
        if restAfter {
            meta.restEndsAt = Date().addingTimeInterval(TimeInterval(meta.defaultRestSeconds))
        }
        WorkoutPersistence.saveMeta(meta)

        if let restEnd = meta.restEndsAt {
            WorkoutNotificationBridge.scheduleRestCompletion(
                at: restEnd,
                exerciseName: session.exercises[exerciseIndex].name,
                nextReps: useReps,
                nextWeightKg: useWeight
            )
        }

        notifyChange()

        let exercise = session.exercises[exerciseIndex]
        return WorkoutSetLogResult(
            workoutName: session.name,
            exerciseName: exercise.name,
            setNumber: exercise.sets.count,
            reps: useReps,
            limb: useLimb,
            weightKg: useWeight
        )
    }

    static func logSet(
        exerciseID: UUID,
        reps: Int,
        weightKg: Double?,
        limb: LimbLoad,
        restAfter: Bool = true
    ) throws -> WorkoutSetLogResult {
        var session = ensureActiveWorkout()
        guard let index = session.exercises.firstIndex(where: { $0.id == exerciseID }) else {
            throw WorkoutServiceError.noCurrentExercise
        }

        var meta = WorkoutPersistence.loadMeta()
        meta.currentExerciseID = exerciseID

        let set = WorkoutSet(weightKg: weightKg, reps: max(1, reps), limbLoad: limb)
        session.exercises[index].sets.append(set)
        WorkoutPersistence.saveActive(session)

        meta.draftReps = reps
        meta.draftWeightKg = weightKg
        meta.draftLimb = limb
        if restAfter {
            meta.restEndsAt = Date().addingTimeInterval(TimeInterval(meta.defaultRestSeconds))
        }
        WorkoutPersistence.saveMeta(meta)

        if let restEnd = meta.restEndsAt {
            WorkoutNotificationBridge.scheduleRestCompletion(
                at: restEnd,
                exerciseName: session.exercises[index].name,
                nextReps: reps,
                nextWeightKg: weightKg
            )
        }

        notifyChange()

        return WorkoutSetLogResult(
            workoutName: session.name,
            exerciseName: session.exercises[index].name,
            setNumber: session.exercises[index].sets.count,
            reps: reps,
            limb: limb,
            weightKg: weightKg
        )
    }

    static func skipRest() {
        var meta = WorkoutPersistence.loadMeta()
        meta.restEndsAt = nil
        WorkoutPersistence.saveMeta(meta)
        WorkoutNotificationBridge.cancelRestNotification()
        notifyChange()
    }

    static func adjustRest(bySeconds delta: Int) {
        var meta = WorkoutPersistence.loadMeta()
        if let end = meta.restEndsAt, end > .now {
            let next = end.addingTimeInterval(TimeInterval(delta))
            if next <= .now {
                skipRest()
                return
            }
            meta.restEndsAt = next
        } else {
            meta.restEndsAt = Date().addingTimeInterval(TimeInterval(max(15, delta)))
        }
        WorkoutPersistence.saveMeta(meta)
        if let end = meta.restEndsAt {
            let name = WorkoutPersistence.loadActive().flatMap { session -> String? in
                if let id = meta.currentExerciseID,
                   let match = session.exercises.first(where: { $0.id == id })
                {
                    return match.name
                }
                return session.exercises.last?.name
            } ?? L10n.text("Exercise")
            WorkoutNotificationBridge.scheduleRestCompletion(
                at: end,
                exerciseName: name,
                nextReps: meta.draftReps,
                nextWeightKg: meta.draftWeightKg
            )
        }
        notifyChange()
    }

    static func rememberRecent(name: String, wgerExerciseID: Int?) {
        var recent = WorkoutPersistence.loadRecentExercises()
        let pick = RecentExercisePick(wgerExerciseID: wgerExerciseID, name: name)
        recent.removeAll { $0.name == name }
        recent.insert(pick, at: 0)
        if recent.count > 24 {
            recent = Array(recent.prefix(24))
        }
        WorkoutPersistence.saveRecentExercises(recent)
    }

    static func notifyChange() {
        LiveActivityUpdater.refresh()
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: GymBroNotifications.workoutDidChange, object: nil)
        }
    }
}

enum WorkoutServiceError: Error, LocalizedError {
    case noCurrentExercise
    case noActiveWorkout

    var errorDescription: String? {
        switch self {
        case .noCurrentExercise:
            L10n.text("Add an exercise to your workout first.")
        case .noActiveWorkout:
            L10n.text("No active workout.")
        }
    }
}
