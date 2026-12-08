import Foundation
import Testing
@testable import GymBro

struct WorkoutExerciseIntelTests {
    @Test func plateStepDependsOnLimb() {
        #expect(WorkoutExerciseIntel.plateStep(for: .bilateral) == 2.5)
        #expect(WorkoutExerciseIntel.plateStep(for: .left) == 1.25)
        #expect(WorkoutExerciseIntel.plateStep(for: .right) == 1.25)
    }

    @Test func roundToPlateSnapsToStep() {
        #expect(WorkoutExerciseIntel.roundToPlate(61, step: 2.5) == 60)
        #expect(WorkoutExerciseIntel.roundToPlate(61.3, step: 2.5) == 62.5)
        #expect(WorkoutExerciseIntel.roundToPlate(50, step: 0) == 50)
    }

    @Test func weightTextOmitsUnitAndHandlesNil() {
        #expect(WorkoutExerciseIntel.weightText(for: nil) == "")
        #expect(WorkoutExerciseIntel.weightText(for: 60) == "60")
        #expect(WorkoutExerciseIntel.weightText(for: 62.5) == "62.5")
    }

    @Test func restSecondsScalesByEffort() {
        #expect(WorkoutExerciseIntel.restSeconds(for: .warmup, defaultRest: 90) == 30)
        #expect(WorkoutExerciseIntel.restSeconds(for: .mid, defaultRest: 90) == 90)
        #expect(WorkoutExerciseIntel.restSeconds(for: .failure, defaultRest: 90) == 113)
        #expect(WorkoutExerciseIntel.restSeconds(for: .mid, defaultRest: 10) == 30)
    }

    @Test func failureDraftBacksOffWeightAndReps() {
        let draft = WorkoutExerciseIntel.nextDraft(
            loggedReps: 8,
            loggedWeight: 100,
            limb: .bilateral,
            effort: .failure,
            wgerExerciseID: nil,
            name: "Bench",
            index: .empty,
            sessionSetsBeforeLog: []
        )
        #expect(draft.reps == 7)
        #expect(draft.weightKg == 90)
        #expect(draft.coach == .backoff)
    }

    @Test func midDraftOverloadsWhenMatchingHistory() {
        let historical = WorkoutSet(weightKg: 100, reps: 8, completedAt: .now.addingTimeInterval(-86_400))
        let older = WorkoutSession(
            name: "Push",
            startedAt: .now.addingTimeInterval(-86_400),
            endedAt: .now.addingTimeInterval(-85_000),
            exercises: [WorkoutExerciseEntry(name: "Bench", sets: [historical])]
        )
        let index = ExerciseHistoryIndex.build(from: [older])
        let draft = WorkoutExerciseIntel.nextDraft(
            loggedReps: 8,
            loggedWeight: 100,
            limb: .bilateral,
            effort: .mid,
            wgerExerciseID: nil,
            name: "Bench",
            index: index,
            sessionSetsBeforeLog: []
        )
        #expect(draft.coach == .overload)
        #expect(draft.weightKg == 102.5)
    }

    @Test func historyIndexPrefersChronologicallyNewestEvenIfArrayIsOldestFirst() {
        let olderSet = WorkoutSet(weightKg: 80, reps: 5, completedAt: Date(timeIntervalSince1970: 1_000))
        let newerSet = WorkoutSet(weightKg: 100, reps: 3, completedAt: Date(timeIntervalSince1970: 2_000))
        let older = WorkoutSession(
            name: "A",
            startedAt: Date(timeIntervalSince1970: 900),
            endedAt: Date(timeIntervalSince1970: 1_100),
            exercises: [WorkoutExerciseEntry(name: "Deadlift", sets: [olderSet])]
        )
        let newer = WorkoutSession(
            name: "B",
            startedAt: Date(timeIntervalSince1970: 1_900),
            endedAt: Date(timeIntervalSince1970: 2_100),
            exercises: [WorkoutExerciseEntry(name: "Deadlift", sets: [newerSet])]
        )
        // Oldest-first on purpose — previously broke “last set” via array index.
        let index = ExerciseHistoryIndex.build(from: [older, newer])
        #expect(index.lastSet(wgerExerciseID: nil, name: "Deadlift")?.weightKg == 100)
        #expect(index.bestWeight(wgerExerciseID: nil, name: "Deadlift", limb: .bilateral) == 100)
    }

    @Test func suggestionFallsBackToDefaultsWithoutHistory() {
        let suggestion = WorkoutExerciseIntel.suggestion(
            wgerExerciseID: nil,
            name: "Curl",
            index: .empty,
            currentSessionSets: []
        )
        #expect(suggestion?.reps == 10)
        #expect(suggestion?.weightKg == nil)
    }

    @Test func comparisonDetectsWeightAndRepChanges() {
        let baseline = WorkoutSet(weightKg: 60, reps: 10)
        let heavier = WorkoutExerciseIntel.comparisonForSet(
            at: 1,
            sets: [baseline, WorkoutSet(weightKg: 62.5, reps: 10)],
            wgerExerciseID: nil,
            name: "Curl",
            historyIndex: .empty
        )
        #expect(heavier == .weightUp(byKg: 2.5))

        let moreReps = WorkoutExerciseIntel.comparisonForSet(
            at: 1,
            sets: [baseline, WorkoutSet(weightKg: 60, reps: 12)],
            wgerExerciseID: nil,
            name: "Curl",
            historyIndex: .empty
        )
        #expect(moreReps == .repsUp(by: 2))
    }
}
