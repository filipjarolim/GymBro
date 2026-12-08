import Testing
@testable import GymBro

struct MuscleGroupMappingTests {
    @Test func mapsPrimaryWgerIDs() {
        #expect(MuscleGroup.fromWgerMuscle(id: 4) == .chest)
        #expect(MuscleGroup.fromWgerMuscle(id: 12) == .lats)
        #expect(MuscleGroup.fromWgerMuscle(id: 13) == .biceps)
    }

    @Test func resolvesWithoutDuplicates() {
        let groups = MuscleGroup.resolve(fromWgerMuscleIDs: [4, 4, 12, 12])
        #expect(groups == [.chest, .lats])
    }
}
