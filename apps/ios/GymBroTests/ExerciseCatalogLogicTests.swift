import Foundation
import Testing
@testable import GymBro

struct ExerciseCatalogLogicTests {
    @Test func deduplicatesByNormalizedName() {
        let a = makeExercise(id: 1, name: "Bench Press")
        let b = makeExercise(id: 2, name: "bench   press")
        let result = ExerciseCatalogLogic.deduplicated([a, b])
        #expect(result.count == 1)
    }

    @Test func ranksPrefixBeforeContains() {
        let bench = makeExercise(id: 1, name: "Bench Press")
        let incline = makeExercise(id: 2, name: "Incline Bench Press")
        let fly = makeExercise(id: 3, name: "Chest Fly")
        let ranked = ExerciseCatalogLogic.rankSearchResults(query: "bench", exercises: [fly, incline, bench], limit: 3)
        #expect(ranked.first?.id == 1)
    }

    @Test func matchesWordsInAnyOrderAndCzechAliases() {
        let bench = makeExercise(id: 1, name: "Barbell Bench Press")
        let squat = makeExercise(id: 2, name: "Squat")
        let press = ExerciseCatalogLogic.rankSearchResults(query: "press bench", exercises: [squat, bench], limit: 2)
        #expect(press.first?.id == 1)
        let legs = ExerciseCatalogLogic.rankSearchResults(query: "dřep", exercises: [bench, squat], limit: 2)
        #expect(legs.first?.id == 2)
    }

    @Test func trimsLongDescriptions() {
        let long = String(repeating: "a", count: 400)
        let trimmed = ExerciseCatalogLogic.trimmedDescription("<p>\(long)</p>")
        #expect(trimmed.count <= ExerciseCatalogLogic.descriptionCharacterLimit + 1)
        #expect(trimmed.hasSuffix("…"))
    }

    private func makeExercise(id: Int, name: String) -> WgerExerciseInfo {
        let json = """
        {
          "id": \(id),
          "uuid": "00000000-0000-0000-0000-\(String(format: "%012d", id))",
          "category": { "id": 1, "name": "Chest" },
          "muscles": [{ "id": 4, "name_en": "Pectoralis major" }],
          "muscles_secondary": [],
          "translations": [{ "id": 1, "language": 2, "name": "\(name)", "description": "" }],
          "images": []
        }
        """
        return try! JSONDecoder().decode(WgerExerciseInfo.self, from: Data(json.utf8))
    }
}
