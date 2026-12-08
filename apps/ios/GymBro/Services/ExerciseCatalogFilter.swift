import Foundation

enum ExerciseCatalogFilter {
    /// Drop therapy / novelty / non-gym clutter from the remote catalog.
    static func isPracticalGymExercise(_ exercise: WgerExerciseInfo) -> Bool {
        let name = ExerciseCatalogLogic.fold(exercise.displayName)
        guard name.count >= 3, name.count <= 56 else { return false }
        if name.split(separator: " ").count > 8 { return false }
        if blockedTokens.contains(where: { name.contains($0) }) { return false }
        if blockedExact.contains(name) { return false }
        // Skip near-empty metadata junk unless it looks like a known movement word.
        let quality = ExerciseCatalogLogic.qualityScore(exercise)
        if quality < 4, !hasGymVerb(name) { return false }
        return true
    }

    static func mergeCatalog(
        remote: [WgerExerciseInfo],
        custom: [CustomExercise]
    ) -> [WgerExerciseInfo] {
        var byKey: [String: WgerExerciseInfo] = [:]

        for exercise in remote where isPracticalGymExercise(exercise) {
            let key = ExerciseCatalogLogic.normalizedNameKey(exercise.displayName)
            guard !key.isEmpty else { continue }
            if let existing = byKey[key],
               ExerciseCatalogLogic.qualityScore(existing) >= ExerciseCatalogLogic.qualityScore(exercise) {
                continue
            }
            byKey[key] = exercise
        }

        for curated in ExerciseCatalogCurated.asExercises() {
            let key = ExerciseCatalogLogic.normalizedNameKey(curated.displayName)
            guard !key.isEmpty else { continue }
            // Skip when remote already has this name or a close variant
            // (e.g. "Incline Dumbbell Bench Press" covers "Incline Dumbbell Press").
            if byKey[key] != nil || hasCloseMatch(name: curated.displayName, in: byKey.values) {
                continue
            }
            byKey[key] = curated
        }

        for custom in custom {
            let key = ExerciseCatalogLogic.normalizedNameKey(custom.name)
            guard !key.isEmpty else { continue }
            byKey[key] = WgerExerciseInfo(
                localID: customLocalID(custom.id),
                name: custom.name,
                categoryName: "Custom",
                primaryMuscles: custom.muscleGroups
            )
        }

        return Array(byKey.values)
    }

    static func frequencyByName(from history: [WorkoutSession]) -> [String: Int] {
        var counts: [String: Int] = [:]
        for session in history {
            var seenInSession = Set<String>()
            for entry in session.exercises {
                let key = ExerciseCatalogLogic.normalizedNameKey(entry.name)
                guard !key.isEmpty, seenInSession.insert(key).inserted else { continue }
                counts[key, default: 0] += 1
            }
        }
        return counts
    }

    static func customLocalID(_ id: UUID) -> Int {
        var hasher = Hasher()
        hasher.combine(id)
        let hashed = hasher.finalize()
        let positive = abs(hashed == Int.min ? Int.max : hashed)
        return -(1_000_000 + (positive % 900_000_000))
    }

    // MARK: - Private

    private static func hasCloseMatch(name: String, in exercises: Dictionary<String, WgerExerciseInfo>.Values) -> Bool {
        let tokens = significantTokens(name)
        guard tokens.count >= 2 else { return false }
        for exercise in exercises {
            let other = significantTokens(exercise.displayName)
            if tokens.isSubset(of: other) || other.isSubset(of: tokens) {
                return true
            }
        }
        return false
    }

    private static func significantTokens(_ name: String) -> Set<String> {
        let noise: Set<String> = ["the", "a", "an", "and", "or", "with", "using"]
        return Set(
            ExerciseCatalogLogic.normalizedNameKey(name)
                .split(separator: " ")
                .map(String.init)
                .filter { $0.count > 1 && !noise.contains($0) }
        )
    }

    private static let blockedExact: Set<String> = [
        "stretch", "breathing", "meditation",
    ]

    private static let blockedTokens: [String] = [
        "physio", "therapy", "therapeutic", "rehab", "rehabilitation",
        "yoga", "pilates", "tai chi", "qigong",
        "stretching", "mobility drill", "warm up stretch",
        "isometric neck", "neck flexion", "neck extension", "neck rotation",
        "finger", "toe yoga", "eye",
        "pregnant", "prenatal", "postnatal",
        "wheelchair", "bedridden",
        "animal flow", "battle of the",
        "pronation", "supination only",
        "smovey", "trx suspension trainer stretch",
    ]

    private static let gymVerbs: [String] = [
        "press", "squat", "deadlift", "row", "curl", "raise", "pulldown", "pullup",
        "pull up", "chin", "lunge", "fly", "flye", "extension", "pushdown", "dip",
        "thrust", "carry", "shrug", "crunch", "plank", "bridge", "hack", "swing",
        "clean", "snatch", "jerk", "good morning", "hyperextension", "pullover",
    ]

    private static func hasGymVerb(_ foldedName: String) -> Bool {
        gymVerbs.contains { foldedName.contains($0) }
    }
}
