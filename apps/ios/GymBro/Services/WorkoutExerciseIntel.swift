import Foundation

enum WorkoutExerciseIntel {
    enum DraftCoach: Sendable, Equatable {
        case overload
        case backoff
        case none

        var message: String? {
            switch self {
            case .overload: L10n.text("Suggested overload")
            case .backoff: L10n.text("Backed off after failure")
            case .none: nil
            }
        }
    }

    struct Suggestion: Sendable, Equatable {
        var reps: Int
        var weightKg: Double?
        var limb: LimbLoad
        var sourceLabel: String
        var coach: DraftCoach = .none
    }

    enum SetComparison: Sendable, Equatable {
        case firstEver
        case firstInWorkout
        case sameAsLast
        case weightUp(byKg: Double)
        case weightDown(byKg: Double)
        case repsUp(by: Int)
        case repsDown(by: Int)
        case volumeUp
        case personalRecordWeight

        var systemImage: String? {
            switch self {
            case .firstEver, .firstInWorkout: nil
            case .sameAsLast: "equal"
            case .weightUp, .repsUp, .volumeUp, .personalRecordWeight: "arrow.up"
            case .weightDown, .repsDown: "arrow.down"
            }
        }

        var tintIsPositive: Bool {
            switch self {
            case .weightUp, .repsUp, .volumeUp, .personalRecordWeight: true
            case .weightDown, .repsDown: false
            default: false
            }
        }

        var headline: String {
            switch self {
            case .firstEver: L10n.text("First time logging this lift")
            case .firstInWorkout: L10n.text("First set this workout")
            case .sameAsLast: L10n.text("Matched your last set")
            case .weightUp(let delta): L10n.text("+\(formatKg(delta)) kg vs last time")
            case .weightDown(let delta): L10n.text("-\(formatKg(delta)) kg vs last time")
            case .repsUp(let delta): L10n.text("+\(delta) reps vs last time")
            case .repsDown(let delta): L10n.text("-\(delta) reps vs last time")
            case .volumeUp: L10n.text("More volume than last time")
            case .personalRecordWeight: L10n.text("New weight PR")
            }
        }

        private func formatKg(_ value: Double) -> String {
            value.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f", value)
                : String(format: "%.1f", value)
        }
    }

    struct LogInsight: Equatable, Sendable {
        let comparison: SetComparison
        let exerciseID: UUID
        let setID: UUID
    }

    static func suggestion(
        wgerExerciseID: Int?,
        name: String,
        index: ExerciseHistoryIndex,
        currentSessionSets: [WorkoutSet]
    ) -> Suggestion? {
        if let last = currentSessionSets.last(where: { $0.effort != .warmup }) ?? currentSessionSets.last {
            return Suggestion(
                reps: last.reps,
                weightKg: last.weightKg,
                limb: last.limbLoad,
                sourceLabel: L10n.text("Last set this workout")
            )
        }

        guard let baseline = index.lastSet(wgerExerciseID: wgerExerciseID, name: name) else {
            return Suggestion(reps: 10, weightKg: nil, limb: .bilateral, sourceLabel: L10n.text("Default starting point"))
        }

        return Suggestion(
            reps: baseline.reps,
            weightKg: baseline.weightKg,
            limb: baseline.limbLoad,
            sourceLabel: L10n.text("Last workout")
        )
    }

    /// Smart next-set draft after logging — progressive overload / backoff by effort.
    static func nextDraft(
        loggedReps: Int,
        loggedWeight: Double?,
        limb: LimbLoad,
        effort: SetEffort,
        wgerExerciseID: Int?,
        name: String,
        index: ExerciseHistoryIndex,
        sessionSetsBeforeLog: [WorkoutSet]
    ) -> Suggestion {
        let step = plateStep(for: limb)

        switch effort {
        case .warmup:
            return Suggestion(
                reps: loggedReps,
                weightKg: loggedWeight,
                limb: limb,
                sourceLabel: L10n.text("Warm-up"),
                coach: .none
            )
        case .failure:
            let backedOff: Double? = {
                guard let loggedWeight, loggedWeight > 0 else { return loggedWeight }
                return roundToPlate(loggedWeight * 0.9, step: step)
            }()
            return Suggestion(
                reps: max(1, loggedReps - 1),
                weightKg: backedOff,
                limb: limb,
                sourceLabel: L10n.text("Backed off after failure"),
                coach: .backoff
            )
        case .mid:
            if let historical = index.lastSet(wgerExerciseID: wgerExerciseID, name: name),
               weightsMatch(loggedWeight, historical.weightKg),
               loggedReps >= historical.reps,
               let loggedWeight
            {
                return Suggestion(
                    reps: loggedReps,
                    weightKg: roundToPlate(loggedWeight + step, step: step),
                    limb: limb,
                    sourceLabel: L10n.text("Suggested overload"),
                    coach: .overload
                )
            }

            if let prior = sessionSetsBeforeLog.last(where: { $0.effort == .mid }),
               weightsMatch(loggedWeight, prior.weightKg),
               loggedReps >= prior.reps + 2,
               let loggedWeight
            {
                return Suggestion(
                    reps: prior.reps,
                    weightKg: roundToPlate(loggedWeight + step, step: step),
                    limb: limb,
                    sourceLabel: L10n.text("Suggested overload"),
                    coach: .overload
                )
            }

            return Suggestion(
                reps: loggedReps,
                weightKg: loggedWeight,
                limb: limb,
                sourceLabel: L10n.text("Repeat last set"),
                coach: .none
            )
        }
    }

    static func restSeconds(for effort: SetEffort, defaultRest: Int) -> Int {
        let base = max(30, defaultRest)
        switch effort {
        case .warmup: return min(45, max(20, base / 3))
        case .mid: return base
        case .failure: return min(240, Int((Double(base) * 1.25).rounded()))
        }
    }

    static func plateStep(for limb: LimbLoad) -> Double {
        limb == .bilateral ? 2.5 : 1.25
    }

    static func roundToPlate(_ kg: Double, step: Double = 2.5) -> Double {
        guard step > 0 else { return kg }
        return (kg / step).rounded() * step
    }

    private static func weightsMatch(_ lhs: Double?, _ rhs: Double?) -> Bool {
        abs((lhs ?? 0) - (rhs ?? 0)) < 0.06
    }

    static func insightForLogging(
        exerciseID: UUID,
        setID: UUID,
        wgerExerciseID: Int?,
        name: String,
        index: ExerciseHistoryIndex,
        existingSets: [WorkoutSet],
        newReps: Int,
        newWeight: Double?,
        limb: LimbLoad
    ) -> LogInsight {
        let comparison: SetComparison

        if existingSets.isEmpty {
            if index.lastSet(wgerExerciseID: wgerExerciseID, name: name) == nil {
                comparison = .firstEver
            } else {
                comparison = compareToHistorical(
                    wgerExerciseID: wgerExerciseID,
                    name: name,
                    index: index,
                    newReps: newReps,
                    newWeight: newWeight,
                    limb: limb
                ) ?? .firstInWorkout
            }
        } else if let last = existingSets.last {
            comparison = compare(newReps: newReps, newWeight: newWeight, to: last)
        } else {
            comparison = .firstInWorkout
        }

        return LogInsight(comparison: comparison, exerciseID: exerciseID, setID: setID)
    }

    static func comparisonForSet(
        at index: Int,
        sets: [WorkoutSet],
        wgerExerciseID: Int?,
        name: String,
        historyIndex: ExerciseHistoryIndex
    ) -> SetComparison? {
        guard index < sets.count else { return nil }
        let set = sets[index]
        if index > 0 {
            return compare(newReps: set.reps, newWeight: set.weightKg, to: sets[index - 1])
        }
        if let historical = historyIndex.lastSet(wgerExerciseID: wgerExerciseID, name: name) {
            return compare(newReps: set.reps, newWeight: set.weightKg, to: historical)
        }
        return nil
    }

    private static func compareToHistorical(
        wgerExerciseID: Int?,
        name: String,
        index: ExerciseHistoryIndex,
        newReps: Int,
        newWeight: Double?,
        limb: LimbLoad
    ) -> SetComparison? {
        guard let baseline = index.lastSet(wgerExerciseID: wgerExerciseID, name: name) else {
            return nil
        }
        if let pr = index.bestWeight(wgerExerciseID: wgerExerciseID, name: name, limb: limb),
           let newWeight,
           newWeight > pr + 0.05
        {
            return .personalRecordWeight
        }
        return compare(newReps: newReps, newWeight: newWeight, to: baseline)
    }

    private static func compare(newReps: Int, newWeight: Double?, to baseline: WorkoutSet) -> SetComparison {
        let weightDelta = (newWeight ?? 0) - (baseline.weightKg ?? 0)
        let repsDelta = newReps - baseline.reps

        if abs(weightDelta) > 0.05 {
            return weightDelta > 0 ? .weightUp(byKg: weightDelta) : .weightDown(byKg: abs(weightDelta))
        }
        if repsDelta != 0 {
            return repsDelta > 0 ? .repsUp(by: repsDelta) : .repsDown(by: abs(repsDelta))
        }

        let newVolume = volume(reps: newReps, weight: newWeight)
        let baseVolume = volume(reps: baseline.reps, weight: baseline.weightKg)
        if newVolume > baseVolume + 0.5 {
            return .volumeUp
        }
        return .sameAsLast
    }

    private static func volume(reps: Int, weight: Double?) -> Double {
        guard let weight else { return Double(reps) }
        return weight * Double(reps)
    }

    static func weightText(for kg: Double?) -> String {
        guard let kg else { return "" }
        return kg.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f", kg)
            : String(format: "%.1f", kg)
    }
}

/// Newest set and best weight per exercise, built once when history loads.
struct ExerciseHistoryIndex: Sendable {
    private struct Bucket: Sendable {
        /// Chronological anchor — not array index (history order used to be required).
        var newestAt: Date
        var lastSet: WorkoutSet
        var bestWeight: [LimbLoad: Double]
    }

    private var byWger: [Int: Bucket] = [:]
    private var byName: [String: Bucket] = [:]

    static let empty = ExerciseHistoryIndex()

    static func build(from history: [WorkoutSession]) -> ExerciseHistoryIndex {
        var index = ExerciseHistoryIndex()
        for session in history {
            for exercise in session.exercises {
                guard let last = exercise.sets.last else { continue }
                var best: [LimbLoad: Double] = [:]
                for set in exercise.sets {
                    guard let weight = set.weightKg else { continue }
                    best[set.limbLoad] = max(best[set.limbLoad] ?? 0, weight)
                }
                if let id = exercise.wgerExerciseID {
                    merge(last: last, best: best, into: &index.byWger[id])
                }
                let key = exercise.name.folding(options: .caseInsensitive, locale: .current)
                merge(last: last, best: best, into: &index.byName[key])
            }
        }
        return index
    }

    func lastSet(wgerExerciseID: Int?, name: String) -> WorkoutSet? {
        let nameBucket = byName[name.folding(options: .caseInsensitive, locale: .current)]
        let idBucket = wgerExerciseID.flatMap { byWger[$0] }
        switch (idBucket, nameBucket) {
        case let (id?, nameMatch?) where id.newestAt >= nameMatch.newestAt:
            return id.lastSet
        case let (_, nameMatch?):
            return nameMatch.lastSet
        case let (id?, nil):
            return id.lastSet
        default:
            return nil
        }
    }

    func bestWeight(wgerExerciseID: Int?, name: String, limb: LimbLoad) -> Double? {
        let fromID = wgerExerciseID.flatMap { byWger[$0]?.bestWeight[limb] }
        let fromName = byName[name.folding(options: .caseInsensitive, locale: .current)]?.bestWeight[limb]
        switch (fromID, fromName) {
        case let (left?, right?): return max(left, right)
        case let (left?, nil): return left
        case let (nil, right?): return right
        default: return nil
        }
    }

    private static func merge(last: WorkoutSet, best: [LimbLoad: Double], into bucket: inout Bucket?) {
        if var existing = bucket {
            if last.completedAt >= existing.newestAt {
                existing.newestAt = last.completedAt
                existing.lastSet = last
            }
            for (limb, weight) in best {
                existing.bestWeight[limb] = max(existing.bestWeight[limb] ?? 0, weight)
            }
            bucket = existing
        } else {
            bucket = Bucket(newestAt: last.completedAt, lastSet: last, bestWeight: best)
        }
    }
}
