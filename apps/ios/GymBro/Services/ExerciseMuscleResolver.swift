import Foundation

enum WorkoutMuscleIntel {
    static func groups(for exercise: WorkoutExerciseEntry) -> [MuscleGroup] {
        let stored = MuscleGroup.fromStored(rawValues: exercise.muscleGroupRawValues)
        if !stored.isEmpty { return stored }
        if let wgerID = exercise.wgerExerciseID {
            let cached = ExerciseMuscleCache.groups(forWgerExerciseID: wgerID)
            if !cached.isEmpty { return cached }
        }
        return []
    }

    static func aggregateSetCounts(in exercises: [WorkoutExerciseEntry]) -> [MuscleGroup: Int] {
        var totals: [MuscleGroup: Int] = [:]
        for exercise in exercises {
            let groups = groups(for: exercise)
            guard !groups.isEmpty else { continue }
            let setCount = exercise.sets.count
            guard setCount > 0 else { continue }
            for group in groups {
                totals[group, default: 0] += setCount
            }
        }
        return totals
    }

    static func normalizedIntensities(from setCounts: [MuscleGroup: Int]) -> [MuscleGroup: Double] {
        guard let peak = setCounts.values.max(), peak > 0 else { return [:] }
        return setCounts.mapValues { Double($0) / Double(peak) }
    }

    struct MuscleExerciseContribution: Identifiable, Sendable {
        let id: String
        let name: String
        let setCount: Int
    }

    static func contributions(
        for group: MuscleGroup,
        in sessions: [WorkoutSession],
        since start: Date
    ) -> [MuscleExerciseContribution] {
        var totals: [String: Int] = [:]
        for session in sessions where session.isStrengthWorkout {
            let ended = session.endedAt ?? session.startedAt
            guard ended >= start else { continue }
            for exercise in session.exercises {
                guard groups(for: exercise).contains(group) else { continue }
                let count = exercise.sets.count
                guard count > 0 else { continue }
                totals[exercise.name, default: 0] += count
            }
        }
        return totals
            .map { MuscleExerciseContribution(id: $0.key, name: $0.key, setCount: $0.value) }
            .sorted { $0.setCount > $1.setCount }
    }
}

actor ExerciseMuscleResolver {
    static let shared = ExerciseMuscleResolver()

    func fetchAndCache(wgerExerciseID: Int) async -> [MuscleGroup] {
        let cached = ExerciseMuscleCache.groups(forWgerExerciseID: wgerExerciseID)
        if !cached.isEmpty { return cached }

        guard let exercise = try? await WgerAPI.shared.fetchExercise(id: wgerExerciseID) else {
            return []
        }
        let groups = exercise.resolvedMuscleGroups
        if !groups.isEmpty {
            ExerciseMuscleCache.store(groups: groups, forWgerExerciseID: wgerExerciseID)
        }
        return groups
    }
}
