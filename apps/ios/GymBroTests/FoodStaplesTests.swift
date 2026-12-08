import Testing
@testable import GymBro

struct FoodStaplesTests {
    @Test func matchesChickenBreastNotThigh() {
        #expect(FoodStaples.match("grilled chicken breast")?.id == "chicken-breast")
        #expect(FoodStaples.match("chicken thigh")?.id == "chicken-thigh")
    }

    @Test func riceCakesBeatRice() {
        #expect(FoodStaples.match("rice cakes")?.id == "rice-cake")
        #expect(FoodStaples.match("cooked rice")?.id == "rice")
    }

    @Test func eggsAndEggWhites() {
        #expect(FoodStaples.match("2 eggs")?.id == "egg")
        #expect(FoodStaples.match("egg whites")?.id == "egg-white")
    }

    @Test func czechChickenMatchesTheTable() {
        #expect(FoodStaples.match("kuřecí prsa")?.id == "chicken-breast")
    }

    @Test func combinedFoodsStayAnEstimate() {
        #expect(FoodStaples.match("chicken and rice") == nil)
    }

    @Test func scalesAChickenBreastPortion() throws {
        let staple = try #require(FoodStaples.match("chicken breast"))
        let portion = FoodStaples.portion(staple, grams: 200)
        #expect(portion.calories == 330.0)
        #expect(portion.protein == 62.0)
    }

    @Test func budgetUsesTheProteinTarget() {
        let budget = FoodMacroBudget.make(calorieGoal: 2400, proteinTarget: 160)
        let proteinKcal = min(160.0 * 4, 2400.0 * 0.5)
        let fatKcal = 2400.0 * 0.28
        let carbKcal = 2400.0 - proteinKcal - fatKcal
        #expect(budget.calories == 2400.0)
        #expect(budget.protein == proteinKcal / 4)
        #expect(budget.fat == fatKcal / 9)
        #expect(budget.carbs == carbKcal / 4)
    }

    @Test func budgetWithoutACalorieGoalSkipsTheSplit() {
        let budget = FoodMacroBudget.make(calorieGoal: nil, proteinTarget: 140)
        #expect(budget.calories == nil)
        #expect(budget.protein == 140)
        #expect(budget.carbs == nil)
        #expect(budget.fat == nil)
    }

    @Test func ideasStayInsideTheCaloriesLeft() {
        let ideas = FoodStaples.ideas(remainingCalories: 250, remainingProtein: 30, avoiding: "chicken breast", meal: "snack")
        #expect(!ideas.isEmpty)
        #expect(!ideas.contains { $0.name == "olive oil" })
        #expect(!ideas.contains { $0.name == "chicken breast" })
        let calories = ideas.reduce(0) { $0 + ($1.nutrients.calories ?? 0) }
        #expect(calories <= 260.0)
        #expect(Set(ideas.map(\.name)).count == ideas.count)
        for idea in ideas {
            #expect((idea.nutrients.calories ?? 0) <= 260.0)
            #expect(idea.grams >= 15)
        }
    }
}
