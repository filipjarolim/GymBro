import Foundation
import Testing
@testable import GymBro

struct ExerciseCatalogFilterTests {
    @Test func dropsTherapyAndYogaClutter() {
        let keep = makeExercise(id: 1, name: "Incline Dumbbell Press")
        let drop = makeExercise(id: 2, name: "Yoga Neck Stretch Therapy")
        #expect(ExerciseCatalogFilter.isPracticalGymExercise(keep))
        #expect(!ExerciseCatalogFilter.isPracticalGymExercise(drop))
    }

    @Test func injectsInclineDumbbellPressWhenMissing() {
        let remote = [makeExercise(id: 10, name: "Barbell Bench Press")]
        let merged = ExerciseCatalogFilter.mergeCatalog(remote: remote, custom: [])
        let names = Set(merged.map { ExerciseCatalogLogic.normalizedNameKey($0.displayName) })
        #expect(names.contains("incline dumbbell press"))
    }

    @Test func skipsCuratedWhenCloseRemoteExists() {
        let remote = [makeExercise(id: 11, name: "Incline Dumbbell Bench Press")]
        let merged = ExerciseCatalogFilter.mergeCatalog(remote: remote, custom: [])
        let incline = merged.filter {
            ExerciseCatalogLogic.normalizedNameKey($0.displayName).contains("incline")
                && ExerciseCatalogLogic.normalizedNameKey($0.displayName).contains("dumbbell")
        }
        #expect(incline.count == 1)
        #expect(incline.first?.id == 11)
    }

    @Test func customExercisesAlwaysPersistInMerge() {
        let custom = CustomExercise(name: "My Jungle Press", muscleGroups: [.chest])
        let merged = ExerciseCatalogFilter.mergeCatalog(remote: [], custom: [custom])
        #expect(merged.contains { $0.displayName == "My Jungle Press" })
    }

    @Test func searchFindsInclineDumbbellPressAlias() {
        let exercise = makeExercise(id: 12, name: "Incline Dumbbell Bench Press")
        let ranked = ExerciseCatalogLogic.rankSearchResults(
            query: "incline dumbbell press",
            exercises: [exercise],
            limit: 5
        )
        #expect(ranked.first?.id == 12)
    }

    private func makeExercise(id: Int, name: String) -> WgerExerciseInfo {
        let json = """
        {
          "id": \(id),
          "uuid": "00000000-0000-0000-0000-\(String(format: "%012d", id))",
          "category": { "id": 1, "name": "Chest" },
          "muscles": [{ "id": 4, "name_en": "Pectoralis major" }],
          "muscles_secondary": [],
          "equipment": [],
          "translations": [{ "id": 1, "language": 2, "name": "\(name)", "description": "" }],
          "images": []
        }
        """
        return try! JSONDecoder().decode(WgerExerciseInfo.self, from: Data(json.utf8))
    }
}
