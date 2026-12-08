import Testing
@testable import GymBro

struct LoggedMove: Sendable, CustomTestStringConvertible {
    var name: String
    var weight: Double = 0
    var reps: Int = 0
    var sets: Int = 0
    var expectName: String
    var expectWeight: Double
    var expectReps: Int
    var expectSets: Int
    var expectCount: Int = 1
    var testDescription: String { name }
}

/// Alias ownership, prescription repair, and adversarial workout sentences.
struct WorkoutGroundingTests {
    private static let aliases: [(String, String)] = WorkoutGrounding.all.flatMap { lift in
        lift.aliases.map { ($0, lift.id) }
    }

    private static let moves: [LoggedMove] = [
        LoggedMove(name: "bench 80 kg 5×5", weight: 5, reps: 80, sets: 100, expectName: "Bench Press", expectWeight: 80, expectReps: 5, expectSets: 5),
        LoggedMove(name: "bench 80 5x5", weight: 1, reps: 1, sets: 1, expectName: "Bench Press", expectWeight: 80, expectReps: 5, expectSets: 5),
        LoggedMove(name: "5 x 5 bench 80", expectName: "Bench Press", expectWeight: 80, expectReps: 5, expectSets: 5),
        LoggedMove(name: "3 sets of 8 bench 80", expectName: "Bench Press", expectWeight: 80, expectReps: 8, expectSets: 3),
        LoggedMove(name: "squat 225 lb 5x5", weight: 225, reps: 1, sets: 1, expectName: "Back Squat", expectWeight: 102.1, expectReps: 5, expectSets: 5),
        LoggedMove(name: "squat 135 pounds", weight: 0, reps: 5, sets: 3, expectName: "Back Squat", expectWeight: 61.2, expectReps: 5, expectSets: 3),
        LoggedMove(name: "dřep 100 5x3", weight: 5, reps: 100, sets: 3, expectName: "Back Squat", expectWeight: 100, expectReps: 3, expectSets: 5),
        LoggedMove(name: "5 sérií po 5 dřep 140", expectName: "Back Squat", expectWeight: 140, expectReps: 5, expectSets: 5),
        LoggedMove(name: "incline dumbbell press 22 kg 8 reps 3 sets", weight: 8, reps: 3, sets: 22, expectName: "Incline Dumbbell Press", expectWeight: 22, expectReps: 8, expectSets: 3),
        LoggedMove(name: "pull-ups 3x8", weight: 80, reps: 1, sets: 1, expectName: "Pull-Up", expectWeight: 0, expectReps: 8, expectSets: 3),
        LoggedMove(name: "weighted pull-up 20 kg 4x6", weight: 0, reps: 1, sets: 1, expectName: "Pull-Up", expectWeight: 20, expectReps: 6, expectSets: 4),
        LoggedMove(name: "shyby", weight: 60, reps: 8, sets: 3, expectName: "Pull-Up", expectWeight: 0, expectReps: 8, expectSets: 3),
        LoggedMove(name: "plank 60", weight: 60, reps: 1, sets: 1, expectName: "Plank", expectWeight: 0, expectReps: 50, expectSets: 1),
        LoggedMove(name: "12,5 kg curl", weight: 12, reps: 10, sets: 3, expectName: "Biceps Curl", expectWeight: 12.5, expectReps: 10, expectSets: 3),
        LoggedMove(name: "curl 8 kg", weight: 0, reps: 8, sets: 3, expectName: "Biceps Curl", expectWeight: 8, expectReps: 8, expectSets: 3),
        LoggedMove(name: "rdl 100 3x8", expectName: "Romanian Deadlift", expectWeight: 100, expectReps: 8, expectSets: 3),
        LoggedMove(name: "ohp 40 5x5", expectName: "Overhead Press", expectWeight: 40, expectReps: 5, expectSets: 5),
        LoggedMove(name: "farmer carry 40 kg 3x20", weight: 3, reps: 40, sets: 20, expectName: "farmer carry", expectWeight: 40, expectReps: 20, expectSets: 3),
        LoggedMove(name: "bench 5000 kg 1x1", expectName: "Bench Press", expectWeight: 500, expectReps: 1, expectSets: 1),
    ]

    @Test(arguments: WorkoutGroundingTests.aliases)
    func everyAliasBelongsToOneLift(_ alias: String, _ id: String) {
        #expect(WorkoutGrounding.match(alias)?.id == id)
    }

    @Test func longerLiftWins() {
        #expect(WorkoutGrounding.match("incline bench press")?.id == "incline-bench")
        #expect(WorkoutGrounding.match("INCLINE DUMBBELL PRESS")?.id == "incline-dumbbell")
        #expect(WorkoutGrounding.match("dumbbell bench press")?.id == "dumbbell-bench")
        #expect(WorkoutGrounding.match("bench")?.id == "bench-press")
        #expect(WorkoutGrounding.match("front squat")?.id == "front-squat")
        #expect(WorkoutGrounding.match("squat")?.id == "squat")
        #expect(WorkoutGrounding.match("romanian deadlift")?.id == "romanian-deadlift")
        #expect(WorkoutGrounding.match("deadlift")?.id == "deadlift")
        #expect(WorkoutGrounding.match("hammer curl")?.id == "hammer-curl")
        #expect(WorkoutGrounding.match("leg curl")?.id == "leg-curl")
        #expect(WorkoutGrounding.match("curl")?.id == "biceps-curl")
        #expect(WorkoutGrounding.match("shyby podhmatem")?.id == "chin-up")
        #expect(WorkoutGrounding.match("shyby")?.id == "pull-up")
        #expect(WorkoutGrounding.match("DŘEP")?.id == "squat")
        #expect(WorkoutGrounding.match("mrtvý tah")?.id == "deadlift")
        #expect(WorkoutGrounding.match("bench and squat") == nil)
        #expect(WorkoutGrounding.match("bench squat") == nil)
        #expect(WorkoutGrounding.match("") == nil)
        #expect(WorkoutGrounding.match("zzz") == nil)
    }

    @Test func idsAndAliasesAreUnique() {
        let ids = WorkoutGrounding.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        let aliases = WorkoutGrounding.all.flatMap { lift in
            lift.aliases.map { WorkoutGrounding.match($0)?.id }
        }
        #expect(aliases.allSatisfy { $0 != nil })
    }

    @Test(arguments: WorkoutGroundingTests.moves)
    func theSentenceBeatsASwappedModel(_ move: LoggedMove) throws {
        let resolved = WorkoutGrounding.ground([
            SmartWorkoutMove(name: move.name, weightKg: move.weight, reps: move.reps, sets: move.sets),
        ])
        #expect(resolved.count == move.expectCount)
        let logged = try #require(resolved.first)
        #expect(logged.name == move.expectName)
        #expect(abs(logged.weightKg - move.expectWeight) < 0.05)
        #expect(logged.reps == move.expectReps)
        #expect(logged.sets == move.expectSets)
        #expect(logged.sets >= 1 && logged.sets <= WorkoutGrounding.maxSets)
        #expect(logged.reps >= 1 && logged.reps <= WorkoutGrounding.maxReps)
        #expect(logged.weightKg >= 0 && logged.weightKg <= WorkoutGrounding.maxKg)
        let again = WorkoutGrounding.ground(resolved)
        #expect(again.map(\.name) == resolved.map(\.name))
        #expect(again.map(\.weightKg) == resolved.map(\.weightKg))
        #expect(again.map(\.reps) == resolved.map(\.reps))
        #expect(again.map(\.sets) == resolved.map(\.sets))
    }

    @Test func aDecimalCommaDoesNotSplitTheCurl() {
        let lines = WorkoutGrounding.ground([
            SmartWorkoutMove(name: "12,5 kg curl, bench 20 kg", weightKg: 1, reps: 1, sets: 1),
        ])
        #expect(lines.count == 2)
        #expect(lines.contains { $0.name == "Biceps Curl" && abs($0.weightKg - 12.5) < 0.05 })
        #expect(lines.contains { $0.name == "Bench Press" && abs($0.weightKg - 20) < 0.05 })
    }

    @Test func combinedLiftsKeepTheirOwnPrescription() {
        let lines = WorkoutGrounding.ground([
            SmartWorkoutMove(name: "bench 80 kg 5×5 and squat 100 kg 3x5", weightKg: 5, reps: 80, sets: 100),
        ])
        #expect(lines.count == 2)
        #expect(lines.contains { $0.name == "Bench Press" && $0.weightKg == 80 && $0.sets == 5 && $0.reps == 5 })
        #expect(lines.contains { $0.name == "Back Squat" && $0.weightKg == 100 && $0.sets == 3 && $0.reps == 5 })
    }

    @Test func garbageNumbersStayInsideTheLog() {
        let resolved = WorkoutGrounding.resolve(
            SmartWorkoutMove(name: "bench", weightKg: .nan, reps: 0, sets: -4)
        )
        #expect(resolved.name == "Bench Press")
        #expect(resolved.weightKg == 0)
        #expect(resolved.reps == 8)
        #expect(resolved.sets == 3)
        #expect(resolved.weightKg.isFinite)

        let huge = WorkoutGrounding.resolve(
            SmartWorkoutMove(name: "squat", weightKg: .infinity, reps: 9_000, sets: 9_000)
        )
        #expect(huge.weightKg == 0)
        #expect(huge.reps == 8)
        #expect(huge.sets == 3)
    }

    @Test(arguments: WorkoutGrounding.all.map(\.id))
    func everyLiftSurvivesALieAndASecondPass(_ id: String) throws {
        let known = try #require(WorkoutGrounding.lift(id: id))
        let once = WorkoutGrounding.resolve(
            SmartWorkoutMove(name: "\(known.name) 5x5", weightKg: 9_999, reps: -1, sets: 0)
        )
        #expect(once.name == known.name)
        #expect(once.sets == 5)
        #expect(once.reps == 5)
        #expect(once.weightKg >= 0 && once.weightKg <= WorkoutGrounding.maxKg)
        if known.equipment == .bodyweight {
            #expect(once.weightKg == 0)
        }
        let twice = WorkoutGrounding.resolve(once)
        #expect(twice.name == once.name)
        #expect(twice.weightKg == once.weightKg)
        #expect(twice.reps == once.reps)
        #expect(twice.sets == once.sets)
    }

    @Test func bodyweightEquipmentIsTheOnlyKindThatDropsABar() {
        let bodyweight = WorkoutGrounding.all.filter { $0.equipment == .bodyweight }.map(\.id)
        #expect(bodyweight == ["pull-up", "chin-up", "dip", "push-up", "plank"])
    }
}
