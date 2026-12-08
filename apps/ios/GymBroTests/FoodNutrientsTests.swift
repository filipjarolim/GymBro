import Testing
@testable import GymBro

struct FoodNutrientsTests {
    @Test func estimatesCaloriesFromMacros() {
        let nutrients = FoodNutrients(calories: nil, protein: 10, carbs: 5, fat: 2)
        #expect(nutrients.resolvedCaloriesPer100g == 78)
        #expect(nutrients.caloriesAreEstimated)
    }

    @Test func addsKnownNutrientsAndLeavesUnknownsBlank() {
        let rice = FoodNutrients(calories: 130, protein: 2.7, carbs: 28, fat: 0.3)
        let salt = FoodNutrients(salt: 0.1)
        let total = rice.adding(salt)
        #expect(total.calories == 130)
        #expect(total.salt == 0.1)
        #expect(total.fiber == nil)
    }

    @Test func keepsALabeledZero() {
        let creatine = FoodNutrients(calories: 0, protein: 0, carbs: 0, fat: 0)
        #expect(creatine.resolvedCaloriesPer100g == 0)
        #expect(!creatine.caloriesAreEstimated)
    }

    @Test func prefersLabeledCalories() {
        let nutrients = FoodNutrients(calories: 120, protein: 10, carbs: 5, fat: 2)
        #expect(nutrients.resolvedCaloriesPer100g == 120)
        #expect(!nutrients.caloriesAreEstimated)
    }
}
