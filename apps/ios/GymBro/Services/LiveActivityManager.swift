import ActivityKit
import Foundation

enum LiveActivityManager {
    nonisolated(unsafe) private static var activity: Activity<WorkoutActivityAttributes>?

    static func sync(session: WorkoutSession?, meta: ActiveWorkoutMeta) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        guard let session, session.isActive else {
            end()
            return
        }

        let exerciseIndex = currentExerciseIndex(session: session, meta: meta)
        let currentSets = session.exercises.indices.contains(exerciseIndex)
            ? session.exercises[exerciseIndex].sets.count
            : 0
        let state = WorkoutActivityAttributes.ContentState(
            workoutName: session.name,
            startedAt: session.startedAt,
            currentExerciseName: currentExerciseName(session: session, meta: meta),
            currentExerciseSets: currentSets,
            exerciseIndex: session.exercises.isEmpty ? 0 : exerciseIndex + 1,
            exerciseCount: session.exercises.count,
            totalSets: session.totalSets,
            volumeKg: sessionVolumeKg(session),
            restEndsAt: meta.restEndsAt,
            draftReps: meta.draftReps,
            draftWeightKg: meta.draftWeightKg,
            draftLimb: meta.draftLimb
        )

        if let activity {
            let content = ActivityContent(state: state, staleDate: meta.restEndsAt)
            Task {
                await activity.update(content)
            }
        } else {
            let attributes = WorkoutActivityAttributes(sessionID: session.id)
            do {
                activity = try Activity.request(
                    attributes: attributes,
                    content: ActivityContent(state: state, staleDate: meta.restEndsAt),
                    pushType: nil
                )
            } catch {
                activity = nil
            }
        }
    }

    static func end() {
        guard let activity else { return }
        let final = activity.content.state
        self.activity = nil
        Task {
            await activity.end(ActivityContent(state: final, staleDate: nil), dismissalPolicy: .immediate)
        }
    }

    private static func currentExerciseName(session: WorkoutSession, meta: ActiveWorkoutMeta) -> String {
        if let id = meta.currentExerciseID,
           let match = session.exercises.first(where: { $0.id == id })
        {
            return match.name
        }
        return session.currentExerciseName
    }

    private static func currentExerciseIndex(session: WorkoutSession, meta: ActiveWorkoutMeta) -> Int {
        if let id = meta.currentExerciseID,
           let index = session.exercises.firstIndex(where: { $0.id == id })
        {
            return index
        }
        return 0
    }

    private static func sessionVolumeKg(_ session: WorkoutSession) -> Double {
        session.exercises.reduce(0) { total, exercise in
            total + exercise.sets.reduce(0) { setTotal, set in
                setTotal + (set.weightKg ?? 0) * Double(set.reps)
            }
        }
    }
}
