import Foundation
import Testing
@testable import GymBro

struct RecipeMathTests {
    @Test func splitsTheBatchAcrossServings() {
        let recipe = Recipe(
            id: UUID(),
            name: "Bowl",
            summary: nil,
            servings: 2,
            prepMinutes: 10,
            cookMinutes: 15,
            restMinutes: 5,
            difficulty: .easy,
            meal: .lunch,
            ingredients: [
                RecipeIngredient(
                    name: "Rice",
                    grams: 200,
                    per100g: FoodNutrients(calories: 130, protein: 2.7, carbs: 28, fat: 0.3)
                ),
                RecipeIngredient(
                    name: "Chicken",
                    grams: 150,
                    per100g: FoodNutrients(calories: 165, protein: 31, carbs: 0, fat: 3.6)
                ),
            ],
            steps: [RecipeStep(text: "Cook", minutes: 12, temperatureC: 180)],
            notes: nil,
            imageFile: nil,
            createdAt: .now,
            updatedAt: .now
        )

        let one = recipe.nutrients(servings: 1)
        #expect(abs((one.calories ?? 0) - 253.75) < 0.01)
        #expect(recipe.grams(servings: 1) == 175)
        #expect(recipe.scaledGrams(200, toServings: 1) == 100)
        #expect(recipe.totalMinutes == 30)
        #expect(recipe.timedSteps.count == 1)

        let data = try? JSONEncoder().encode(recipe)
        let decoded = data.flatMap { try? JSONDecoder().decode(Recipe.self, from: $0) }
        #expect(decoded?.ingredients.count == 2)
        #expect(decoded?.steps.first?.temperatureC == 180)
    }

    @Test func convertsAPortionIntoPer100g() {
        let banana = FoodNutrients(calories: 105, protein: 1.3, carbs: 27, fat: 0.4)
        let per100 = banana.multiplied(by: 100 / 118)
        #expect(per100.calories ?? 0 > 80)
        #expect(per100.calories ?? 0 < 100)
    }

    @Test func keepsAShortPorridgeRecipeWithRangesAndSecondTimers() {
        let vanilla = FoodNutrients(calories: 384, protein: 76, carbs: 6.4, fat: 6.1, salt: 0.62)
        let recipe = Recipe(
            id: UUID(),
            name: "Instant rice porridge",
            summary: "6 minute bowl",
            servings: 1,
            prepMinutes: 1,
            cookMinutes: 5,
            restMinutes: 0,
            difficulty: .easy,
            meal: .breakfast,
            ingredients: [
                RecipeIngredient(name: "Instant rice porridge", grams: 80, quantityLabel: "80 g", per100g: FoodNutrients()),
                RecipeIngredient(
                    name: "Rice Protein",
                    brand: "GymBeam",
                    grams: 25,
                    quantityLabel: "vanilla",
                    per100g: vanilla
                ),
                RecipeIngredient(
                    name: "Banana",
                    grams: 120,
                    quantityLabel: "1 larger piece, peeled",
                    note: "Half mashed, half sliced",
                    per100g: FoodNutrients()
                ),
                RecipeIngredient(
                    name: "Ceylon cinnamon",
                    grams: 2.5,
                    quantityLabel: "2–3 g",
                    note: "About 1/2 teaspoon",
                    per100g: FoodNutrients()
                ),
                RecipeIngredient(
                    name: "Water",
                    grams: 300,
                    quantityLabel: "280–320 ml",
                    note: "About 75–80°C",
                    per100g: FoodNutrients()
                ),
            ],
            steps: [
                RecipeStep(text: "Boil water, then rest it so it falls to about 75–80°C. Weigh the porridge.", minutes: 1, temperatureC: 80),
                RecipeStep(text: "Pour on about 250 ml and let the flakes soak.", minutes: 1, seconds: 30),
                RecipeStep(text: "Mash half the banana, stir in the protein and about 1 g cinnamon, then add the rest of the water.", minutes: 1, seconds: 30),
                RecipeStep(text: "Slice the other half into 5 mm coins and lay them on top.", minutes: 1, seconds: 30),
                RecipeStep(text: "Dust the surface with the remaining cinnamon and eat it now.", seconds: 30),
            ],
            notes: nil,
            imageFile: nil,
            createdAt: .now,
            updatedAt: .now
        )

        #expect(recipe.ingredients.map(\.grams) == [80, 25, 120, 2.5, 300])
        #expect(recipe.steps.map(\.durationSeconds) == [60, 90, 90, 90, 30])
        #expect(recipe.steps.first?.temperatureC == 80)
        #expect(recipe.steps.last?.hasContent == true)
        #expect(recipe.timedSteps.count == 5)
        #expect(recipe.grams(servings: 1) == 527.5)
        #expect(RecipeFormatting.duration(minutes: 1, seconds: 30) == "1 min 30 s")
        #expect(RecipeFormatting.duration(minutes: 0, seconds: 30) == "30 s")
        #expect(RecipeFormatting.clock(90) == "1:30")

        let one = recipe.nutrients(servings: 1)
        #expect(abs((one.calories ?? 0) - 96) < 0.01)
        #expect(abs((one.protein ?? 0) - 19) < 0.01)
        let half = recipe.nutrients(servings: 0.5)
        #expect(abs((half.calories ?? 0) - 48) < 0.01)

        let data = try? JSONEncoder().encode(recipe)
        let decoded = data.flatMap { try? JSONDecoder().decode(Recipe.self, from: $0) }
        #expect(decoded?.ingredients[3].grams == 2.5)
        #expect(decoded?.ingredients[3].quantityLabel == "2–3 g")
        #expect(decoded?.ingredients[4].note == "About 75–80°C")
        #expect(decoded?.steps[1].seconds == 30)
        #expect(decoded?.steps[1].durationSeconds == 90)
        #expect(decoded?.steps[4].minutes == 0)
        #expect(decoded?.steps[4].durationSeconds == 30)
    }

    @Test func readsOlderStepsThatHaveNoSecondsField() {
        let json = """
        {"id":"11111111-1111-1111-1111-111111111111","text":"Rest","minutes":2,"temperatureC":75}
        """.data(using: .utf8)!
        let step = try? JSONDecoder().decode(RecipeStep.self, from: json)
        #expect(step?.seconds == 0)
        #expect(step?.durationSeconds == 120)
        #expect(step?.temperatureC == 75)
    }

    @Test func keepsATimerWhenTheStepTextIsEmpty() {
        var recipe = Recipe.draft()
        recipe.steps = [
            RecipeStep(text: "   ", minutes: 0, seconds: 0),
            RecipeStep(text: "", seconds: 30),
            RecipeStep(text: "Dust", temperatureC: 80),
        ]
        let kept = recipe.steps.filter(\.hasContent)
        #expect(kept.count == 2)
        #expect(kept[0].durationSeconds == 30)
        recipe.steps = kept
        #expect(recipe.timedSteps.count == 2)
    }

    @Test func parsesTypedGramsIncludingACzechComma() {
        #expect(NutrientParsing.double(from: "2,5") == 2.5)
        #expect(NutrientParsing.double(from: "2.5") == 2.5)
        #expect(NutrientParsing.double(from: "80") == 80)
        #expect(NutrientParsing.double(from: "  ") == nil)
        #expect(NutrientParsing.double(from: "0,5") == 0.5)
    }

    @Test func sumsDuplicateIngredientsAndIgnoresAnEmptyWaterLabel() {
        let oats = FoodNutrients(calories: 370, protein: 13, carbs: 60, fat: 7)
        let recipe = Recipe(
            id: UUID(),
            name: "Double oats",
            summary: nil,
            servings: 2,
            prepMinutes: 0,
            cookMinutes: 0,
            restMinutes: 0,
            difficulty: nil,
            meal: nil,
            ingredients: [
                RecipeIngredient(name: "Oats", grams: 40, per100g: oats),
                RecipeIngredient(name: "Oats", grams: 40, per100g: oats),
                RecipeIngredient(name: "Water", grams: 200, per100g: FoodNutrients()),
            ],
            steps: [],
            notes: String(repeating: "Stir. ", count: 80),
            imageFile: nil,
            createdAt: .now,
            updatedAt: .now
        )
        let batch = recipe.batchNutrients()
        #expect(abs((batch.calories ?? 0) - 296) < 0.01)
        #expect(recipe.grams(servings: 2) == 280)
        #expect(recipe.notes?.contains("Stir.") == true)

        let data = try? JSONEncoder().encode(recipe)
        let decoded = data.flatMap { try? JSONDecoder().decode(Recipe.self, from: $0) }
        #expect(decoded?.ingredients.count == 3)
        #expect(decoded?.notes?.count == recipe.notes?.count)
    }
}
