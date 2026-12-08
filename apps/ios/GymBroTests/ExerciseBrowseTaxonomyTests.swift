import Foundation
import Testing
@testable import GymBro

struct ExerciseBrowseTaxonomyTests {
    @Test func classifiesCurlsAndPresses() {
        let curl = makeExercise(id: 1, name: "Dumbbell Hammer Curl")
        let press = makeExercise(id: 2, name: "Barbell Bench Press")
        #expect(ExerciseBrowseTaxonomy.classify(curl) == .curls)
        #expect(ExerciseBrowseTaxonomy.classify(press) == .presses)
    }

    @Test func groupsVariationsAndDedupes() {
        let a = makeExercise(id: 1, name: "Barbell Curl")
        let b = makeExercise(id: 2, name: "barbell   curl")
        let c = makeExercise(id: 3, name: "Dumbbell Hammer Curl")
        let tree = ExerciseBrowseTaxonomy.buildTree(from: [a, b, c])
        let curls = tree.families.first(where: { $0.family == .curls })?.variations ?? []
        #expect(curls.count == 2)
        let keys = Set(curls.map(\.key))
        #expect(keys.contains("barbell"))
        #expect(keys.contains("dumbbell hammer"))
    }

    private func makeExercise(id: Int, name: String) -> WgerExerciseInfo {
        let json = """
        {
          "id": \(id),
          "uuid": "00000000-0000-0000-0000-\(String(format: "%012d", id))",
          "category": { "id": 1, "name": "Arms" },
          "muscles": [],
          "muscles_secondary": [],
          "translations": [{ "id": 1, "language": 2, "name": "\(name)", "description": "" }],
          "images": []
        }
        """
        return try! JSONDecoder().decode(WgerExerciseInfo.self, from: Data(json.utf8))
    }
}
