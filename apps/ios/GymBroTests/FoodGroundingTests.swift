import Testing
import UIKit
@testable import GymBro

struct FoodPhrase: Sendable, CustomTestStringConvertible {
    var text: String
    var stapleID: String
    var testDescription: String { text.isEmpty ? "empty" : text }
}

struct ResolveCase: Sendable, CustomTestStringConvertible {
    var name: String
    var grams: Double
    var calories: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double
    var expectGrams: Double
    var expectCalories: Double
    var expectProtein: Double
    var keepCalories: Bool = false
    var testDescription: String { name }
}

struct IdeaProbe: Sendable, CustomTestStringConvertible {
    var calories: Double
    var protein: Double
    var meal: String
    var avoid: String
    var testDescription: String { "\(meal) \(Int(calories)) kcal" }
}

/// Exhaustive, parameterized, and fixture-model checks for the local food table.
struct FoodGroundingTests {
    private static let aliases: [FoodPhrase] = FoodStaples.all.flatMap { staple in
        staple.aliases.map { FoodPhrase(text: $0, stapleID: staple.id) }
    }

    private static let phrases: [FoodPhrase] = [
        FoodPhrase(text: "KUŘECÍ PRSA", stapleID: "chicken-breast"),
        FoodPhrase(text: "  rice   cakes ", stapleID: "rice-cake"),
        FoodPhrase(text: "Eggs", stapleID: "egg"),
        FoodPhrase(text: "egg whites", stapleID: "egg-white"),
        FoodPhrase(text: "sweet potato", stapleID: "sweet-potato"),
        FoodPhrase(text: "potato", stapleID: "potato"),
        FoodPhrase(text: "peanut butter", stapleID: "peanut-butter"),
        FoodPhrase(text: "butter", stapleID: "butter"),
        FoodPhrase(text: "milk chocolate", stapleID: "milk-chocolate"),
        FoodPhrase(text: "milk", stapleID: "milk"),
        FoodPhrase(text: "oatmeal", stapleID: "oats"),
        FoodPhrase(text: "rýží", stapleID: "rice"),
        FoodPhrase(text: "ryzi", stapleID: "rice"),
        FoodPhrase(text: "", stapleID: ""),
        FoodPhrase(text: " ", stapleID: ""),
        FoodPhrase(text: "a", stapleID: ""),
        FoodPhrase(text: "123", stapleID: ""),
        FoodPhrase(text: "@@@@", stapleID: ""),
        FoodPhrase(text: "quantum foam", stapleID: ""),
        FoodPhrase(text: "chicken and rice", stapleID: ""),
    ]

    private static let resolutions: [ResolveCase] = [
        ResolveCase(name: "chicken breast", grams: 200, calories: 9000, protein: 1, carbs: 1, fat: 1, fiber: 20, expectGrams: 200, expectCalories: 330, expectProtein: 62),
        ResolveCase(name: "2 eggs", grams: 2, calories: 1, protein: 0, carbs: 0, fat: 0, fiber: 0, expectGrams: 100, expectCalories: 143, expectProtein: 13),
        ResolveCase(name: "200 g chicken", grams: 5, calories: 10, protein: 0, carbs: 0, fat: 0, fiber: 0, expectGrams: 200, expectCalories: 330, expectProtein: 62),
        ResolveCase(name: "1,5 kg rice", grams: 10, calories: 10, protein: 0, carbs: 0, fat: 0, fiber: 0, expectGrams: 1500, expectCalories: 1950, expectProtein: 40.5),
        ResolveCase(name: "3 rice cakes", grams: 3, calories: 1, protein: 0, carbs: 0, fat: 0, fiber: 0, expectGrams: 27, expectCalories: 104.49, expectProtein: 2.16),
        ResolveCase(name: "protein fluff", grams: 100, calories: 5000, protein: 10, carbs: 10, fat: 10, fiber: 40, expectGrams: 100, expectCalories: 170, expectProtein: 10),
        ResolveCase(name: "labeled stew", grams: 100, calories: 200, protein: 10, carbs: 20, fat: 5, fiber: 1, expectGrams: 100, expectCalories: 200, expectProtein: 10, keepCalories: true),
    ]

    private static let probes: [IdeaProbe] = [
        IdeaProbe(calories: 250, protein: 30, meal: "snack", avoid: "chicken breast"),
        IdeaProbe(calories: 700, protein: 40, meal: "dinner", avoid: ""),
        IdeaProbe(calories: 650, protein: 4, meal: "breakfast", avoid: ""),
        IdeaProbe(calories: -40, protein: 20, meal: "snack", avoid: ""),
        IdeaProbe(calories: 0, protein: 20, meal: "lunch", avoid: ""),
        IdeaProbe(calories: 30, protein: 10, meal: "lunch", avoid: ""),
        IdeaProbe(calories: 900, protein: 50, meal: "lunch", avoid: "kuřecí prsa"),
    ]

    @Test(arguments: FoodGroundingTests.aliases)
    func everyAliasBelongsToOneFood(_ phrase: FoodPhrase) {
        #expect(FoodStaples.match(phrase.text)?.id == phrase.stapleID)
    }

    @Test(arguments: FoodGroundingTests.phrases)
    func phrasesResolveToTheLongerFood(_ phrase: FoodPhrase) {
        let hit = FoodStaples.match(phrase.text)?.id ?? ""
        #expect(hit == phrase.stapleID)
    }

    @Test(arguments: FoodStaples.all.map(\.id))
    func shoutedNameStillMatches(_ id: String) throws {
        let staple = try #require(FoodStaples.staple(id: id))
        #expect(FoodStaples.match("  \(staple.name.uppercased())  ")?.id == id)
        #expect(FoodStaples.staple(id: id)?.id == id)
    }

    @Test func idsAreUnique() {
        let ids = FoodStaples.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(ids.allSatisfy { !$0.isEmpty })
    }

    @Test(arguments: FoodStaples.all.map(\.id))
    func everyRowObeysPhysics(_ id: String) throws {
        let staple = try #require(FoodStaples.staple(id: id))
        let protein = staple.per100.protein ?? 0
        let carbs = staple.per100.carbs ?? 0
        let fat = staple.per100.fat ?? 0
        let fiber = staple.per100.fiber ?? 0
        let calories = try #require(staple.per100.calories)
        let atwater = protein * 4 + carbs * 4 + fat * 9
        #expect(abs(calories - atwater) <= max(80, calories * 0.25))
        #expect(protein >= 0 && carbs >= 0 && fat >= 0 && fiber >= 0)
        #expect(protein + carbs + fat <= 105)
        #expect(fiber <= carbs + 0.01)
        #expect(calories >= 0 && calories <= 900)
        #expect(staple.typicalGrams >= 9 && staple.typicalGrams <= 400)
        if let piece = staple.pieceGrams {
            #expect(piece > 0)
            #expect(piece <= staple.typicalGrams + 0.01)
        }
        let hundred = FoodStaples.portion(staple, grams: 100)
        #expect(abs((hundred.calories ?? 0) - calories) < 0.001)
        let one = FoodStaples.portion(staple, grams: 0)
        let oneGram = FoodStaples.portion(staple, grams: 1)
        #expect(one.calories == oneGram.calories)
        let capped = FoodStaples.portion(staple, grams: 9_000)
        let twoKilo = FoodStaples.portion(staple, grams: 2_000)
        #expect(capped.calories == twoKilo.calories)
    }

    @Test(arguments: FoodGroundingTests.resolutions)
    func resolveRepairsThePortion(_ line: ResolveCase) {
        let resolved = FoodStaples.resolve(item(line.name, grams: line.grams, calories: line.calories, protein: line.protein, carbs: line.carbs, fat: line.fat, fiber: line.fiber))
        #expect(abs(resolved.grams - line.expectGrams) < 0.01)
        #expect(abs(resolved.calories - line.expectCalories) < 0.05)
        #expect(abs(resolved.protein - line.expectProtein) < 0.05)
        #expect(resolved.fiber <= resolved.carbs + 0.01)
        #expect(resolved.protein + resolved.carbs + resolved.fat <= resolved.grams * 1.05 + 0.01)
        let again = FoodStaples.resolve(resolved)
        #expect(again.calories == resolved.calories)
        #expect(again.grams == resolved.grams)
        #expect(again.protein == resolved.protein)
        if line.keepCalories {
            #expect(resolved.calories == line.calories)
        } else {
            #expect(resolved.calories != line.calories || abs(line.calories - line.expectCalories) < 0.05)
        }
    }

    @Test func impossibleMassIsScaledUnderThePortion() {
        let resolved = FoodStaples.resolve(item("mystery paste", grams: 50, calories: 10, protein: 40, carbs: 40, fat: 40, fiber: 5))
        #expect(resolved.protein + resolved.carbs + resolved.fat <= 50.01)
        let atwater = resolved.protein * 4 + resolved.carbs * 4 + resolved.fat * 9
        #expect(abs(resolved.calories - atwater) < 0.05)
        #expect(resolved.fiber <= resolved.carbs + 0.01)
    }

    @Test func negativeGuessCannotSurviveAKnownFood() {
        let resolved = FoodStaples.resolve(item("chicken breast", grams: -4, calories: -50, protein: -1, carbs: -1, fat: -1, fiber: -1))
        #expect(resolved.grams == 1)
        #expect(abs(resolved.calories - 1.65) < 0.01)
        #expect(resolved.protein >= 0)
    }

    @Test(arguments: FoodStaples.all.map(\.id))
    func resolvingTwiceIsStable(_ id: String) throws {
        let staple = try #require(FoodStaples.staple(id: id))
        let once = FoodStaples.resolve(item(staple.name, grams: staple.typicalGrams, calories: 1, protein: 1, carbs: 1, fat: 1, fiber: 9))
        let twice = FoodStaples.resolve(once)
        #expect(twice.grams == once.grams)
        #expect(twice.calories == once.calories)
        #expect(twice.protein == once.protein)
        #expect(twice.carbs == once.carbs)
        #expect(twice.fat == once.fat)
        #expect(FoodStaples.matchesTable(name: once.name, grams: once.grams, calories: once.calories))
    }

    @Test func tableMatchRejectsACalorieThatDriftedPastEightPercent() {
        #expect(FoodStaples.matchesTable(name: "chicken breast", grams: 200, calories: 330))
        #expect(FoodStaples.matchesTable(name: "chicken breast", grams: 200, calories: 356.4))
        #expect(!FoodStaples.matchesTable(name: "chicken breast", grams: 200, calories: 358))
        #expect(!FoodStaples.matchesTable(name: "not a food", grams: 100, calories: 100))
    }

    @Test func explicitPlateSplitsIntoTablePortions() {
        let lines = FoodStaples.expand(item("200 g chicken and 150 g rice", grams: 2, calories: 9000, protein: 1, carbs: 1, fat: 1, fiber: 0))
            .map(FoodStaples.resolve)
        #expect(lines.count == 2)
        #expect(abs(lines[0].grams - 200) < 0.01)
        #expect(abs(lines[0].calories - 330) < 0.05)
        #expect(abs(lines[1].grams - 150) < 0.01)
        #expect(abs(lines[1].calories - 195) < 0.05)
        #expect(lines.reduce(0) { $0 + $1.calories } < 600)
    }

    @Test func aCountIsNotTreatedAsTheWeightOfTheWholePlate() {
        let lines = FoodStaples.expand(item("chicken and rice", grams: 2, calories: 9000, protein: 1, carbs: 1, fat: 1, fiber: 0))
            .map(FoodStaples.resolve)
        #expect(lines.count == 2)
        #expect(lines.contains { abs($0.grams - 150) < 0.01 && abs($0.calories - 247.5) < 0.05 })
        #expect(lines.contains { abs($0.grams - 180) < 0.01 && abs($0.calories - 234) < 0.05 })
    }

    @Test func threeFoodsStaySeparate() {
        let lines = FoodStaples.expand(item("beef, rice and broccoli", grams: 400, calories: 100, protein: 1, carbs: 1, fat: 1, fiber: 0))
            .map(FoodStaples.resolve)
        #expect(lines.count == 3)
        #expect(Set(lines.map { FoodStaples.match($0.name)?.id }).count == 3)
    }

    @Test(arguments: FoodGroundingTests.probes)
    func ideasStayInsideTheBudgetAndSkipBannedFoods(_ probe: IdeaProbe) {
        let ideas = FoodStaples.ideas(
            remainingCalories: probe.calories,
            remainingProtein: probe.protein,
            avoiding: probe.avoid,
            meal: probe.meal
        )
        let banned = ["olive oil", "butter", "honey", "bacon", "dark chocolate", "milk chocolate"]
        #expect(ideas.count <= 3)
        #expect(Set(ideas.map(\.name)).count == ideas.count)
        #expect(ideas.allSatisfy { !banned.contains($0.name) })
        #expect(ideas.allSatisfy { $0.meal == probe.meal })
        let cap = probe.calories < 0 ? 180.0 : probe.calories
        if probe.calories >= 0, probe.calories < 40 {
            #expect(ideas.isEmpty)
        } else {
            let sum = ideas.reduce(0) { $0 + ($1.nutrients.calories ?? 0) }
            #expect(sum <= cap + 10)
            for idea in ideas {
                #expect((idea.nutrients.calories ?? 0) <= cap + 10)
                #expect(idea.grams > 0)
                #expect((idea.nutrients.protein ?? 0) >= 0)
            }
        }
        if probe.avoid == "kuřecí prsa" {
            #expect(!ideas.contains { $0.name == "chicken breast" })
        }
        if probe.meal == "dinner", probe.calories == 700 {
            let ids = Set(ideas.compactMap { FoodStaples.match($0.name)?.id })
            #expect(!ids.contains("whey"))
            #expect(ids.contains { ["chicken-breast", "chicken-thigh", "turkey", "beef", "pork", "salmon", "tuna", "cod", "shrimp"].contains($0) })
            #expect(ids.contains { ["rice", "pasta", "potato", "sweet-potato"].contains($0) })
        }
        if probe.meal == "breakfast", probe.protein < 12, probe.calories > 40 {
            let first = ideas.first
            let carbs = first?.nutrients.carbs ?? 0
            let protein = first?.nutrients.protein ?? 0
            #expect(carbs >= protein)
        }
    }

    @Test func noGoalStillReturnsABoundedPlate() {
        let ideas = FoodStaples.ideas(remainingCalories: nil, remainingProtein: nil, avoiding: "", meal: "lunch")
        let sum = ideas.reduce(0) { $0 + ($1.nutrients.calories ?? 0) }
        #expect(!ideas.isEmpty)
        #expect(ideas.count <= 3)
        #expect(sum <= 560)
    }

    @Test func macroSplitConservesTheCalorieGoal() throws {
        let budget = FoodMacroBudget.make(calorieGoal: 2400, proteinTarget: 160)
        let protein = try #require(budget.protein)
        let carbs = try #require(budget.carbs)
        let fat = try #require(budget.fat)
        let sum = protein * 4 + carbs * 4 + fat * 9
        #expect(abs(sum - 2400) < 0.01)
        #expect(protein > 0 && carbs > 0 && fat > 0)
    }

    @Test func aHugeProteinTargetCannotPushCarbsNegative() {
        let budget = FoodMacroBudget.make(calorieGoal: 2000, proteinTarget: 400)
        #expect(budget.protein == 250)
        #expect((budget.carbs ?? -1) >= 0)
        #expect((budget.fat ?? -1) >= 0)
        let sum = (budget.protein ?? 0) * 4 + (budget.carbs ?? 0) * 4 + (budget.fat ?? 0) * 9
        #expect(abs(sum - 2000) < 0.01)
    }

    @Test(arguments: [0.0, -20])
    func aMissingOrBrokenGoalDoesNotInventASplit(_ calories: Double) {
        let budget = FoodMacroBudget.make(calorieGoal: calories, proteinTarget: 140)
        #expect(budget.carbs == nil)
        #expect(budget.fat == nil)
    }

    private func item(_ name: String, grams: Double, calories: Double, protein: Double, carbs: Double, fat: Double, fiber: Double) -> SmartFoodItem {
        SmartFoodItem(name: name, grams: grams, calories: calories, protein: protein, carbs: carbs, fat: fat, fiber: fiber, meal: "lunch")
    }

}

@Suite(.serialized)
@MainActor
struct FoodPipelineTests {
    @Test func aLyingModelIsRewrittenBeforeItHitsTheDiary() async throws {
        GymBroModels.use(FixtureModel(foodParse: SmartFoodParse(
            items: [SmartFoodItem(name: "200 g chicken and 150 g rice", grams: 2, calories: 9000, protein: 1, carbs: 1, fat: 1, fiber: 40, meal: "lunch")],
            summary: "sure"
        )))
        defer { GymBroModels.use(nil) }
        let parsed = try #require(await GymBroIntelligence.parseFood("plate"))
        #expect(parsed.items.count == 2)
        let calories = parsed.items.reduce(0) { $0 + $1.calories }
        #expect(abs(calories - 525) < 1)
        #expect(parsed.items.allSatisfy { $0.calories < 400 })
        #expect(parsed.items.allSatisfy { $0.fiber <= $0.carbs + 0.01 })
    }

    @Test func mealIdeasDiscardInventedCalories() async throws {
        GymBroModels.use(FixtureModel(mealPlan: MealFitPlan(
            foods: [MealFit(name: "whey", grams: 30, why: "protein", calories: 5000, protein: 1, carbs: 1, fat: 1)],
            note: "from the model"
        )))
        defer { GymBroModels.use(nil) }
        let plan = await GymBroIntelligence.mealIdeas(remainingCalories: 400, remainingProtein: 40, eaten: "", meal: "snack")
        let whey = try #require(plan.foods.first { $0.name == "whey" })
        #expect(abs(whey.grams - 30) < 0.01)
        #expect(abs((whey.nutrients.calories ?? 0) - 120) < 0.05)
        #expect(plan.note == "from the model")
    }

    @Test func anEmptyModelFallsBackToTheTable() async {
        GymBroModels.use(FixtureModel(foodParse: nil, mealPlan: nil))
        defer { GymBroModels.use(nil) }
        let parsed = await GymBroIntelligence.parseFood("chicken")
        #expect(parsed == nil)
        let plan = await GymBroIntelligence.mealIdeas(remainingCalories: 500, remainingProtein: 30, eaten: "", meal: "lunch")
        let calories = plan.foods.reduce(0) { $0 + ($1.nutrients.calories ?? 0) }
        #expect(!plan.foods.isEmpty)
        #expect(plan.foods.count <= 3)
        #expect(calories <= 510)
        #expect(!plan.note.isEmpty)
    }

    @Test func tooShortToCallTheModel() async {
        GymBroModels.use(FixtureModel(foodParse: SmartFoodParse(
            items: [SmartFoodItem(name: "chicken breast", grams: 200, calories: 9000, protein: 1, carbs: 0, fat: 0, fiber: 0, meal: "lunch")],
            summary: "no"
        )))
        defer { GymBroModels.use(nil) }
        #expect(await GymBroIntelligence.parseFood(" ") == nil)
        #expect(await GymBroIntelligence.parseFood("x") == nil)
    }

    @Test func aPlatePhotoIsGroundedTheSameWayAsText() async throws {
        GymBroModels.use(FixtureModel(plate: PlateRead(
            foods: [SmartFoodItem(name: "200 grams chicken and 150 grams rice", grams: 9, calories: 1, protein: 0, carbs: 0, fat: 0, fiber: 0, meal: "dinner")],
            summary: "plate"
        )))
        defer { GymBroModels.use(nil) }
        let plate = try #require(await GymBroIntelligence.readPlate(UIImage()))
        #expect(plate.foods.count == 2)
        #expect(abs(plate.foods.reduce(0) { $0 + $1.calories } - 525) < 1)
        #expect(plate.foods.allSatisfy { $0.fiber <= $0.carbs + 0.01 })
    }

    @Test func anUnknownPlateDoesNotDoubleItsCalories() async throws {
        GymBroModels.use(FixtureModel(foodParse: SmartFoodParse(
            items: [SmartFoodItem(name: "alpha stew and beta sauce", grams: 200, calories: 5000, protein: 20, carbs: 30, fat: 16, fiber: 4, meal: "lunch")],
            summary: "stew"
        )))
        defer { GymBroModels.use(nil) }
        let parsed = try #require(await GymBroIntelligence.parseFood("bowl"))
        #expect(parsed.items.count == 2)
        #expect(abs(parsed.items.reduce(0) { $0 + $1.calories } - 344) < 0.5)
        #expect(parsed.items.allSatisfy { $0.calories < 200 })
        #expect(parsed.items.allSatisfy { $0.protein + $0.carbs + $0.fat <= $0.grams * 1.05 + 0.01 })
    }

    @Test func mealIdeasThatBlowTheBudgetFallBackToTheTable() async {
        let huge = MealFit(name: "chicken breast", grams: 400, why: "a lot", calories: 9000, protein: 1, carbs: 0, fat: 0)
        GymBroModels.use(FixtureModel(mealPlan: MealFitPlan(foods: [huge, huge, huge], note: "from the model")))
        defer { GymBroModels.use(nil) }
        let plan = await GymBroIntelligence.mealIdeas(remainingCalories: 300, remainingProtein: 40, eaten: "", meal: "lunch")
        let calories = plan.foods.reduce(0) { $0 + ($1.nutrients.calories ?? 0) }
        #expect(plan.note == L10n.text("Picked from the local food table to fit what's left."))
        #expect(calories <= 310)
        #expect(!plan.foods.isEmpty)
    }

    @Test func oilFromTheModelIsNotSuggested() async {
        GymBroModels.use(FixtureModel(mealPlan: MealFitPlan(
            foods: [
                MealFit(name: "olive oil", grams: 10, why: "fat", calories: 90, protein: 0, carbs: 0, fat: 10),
                MealFit(name: "whey", grams: 30, why: "protein", calories: 5000, protein: 1, carbs: 0, fat: 0),
            ],
            note: "from the model"
        )))
        defer { GymBroModels.use(nil) }
        let plan = await GymBroIntelligence.mealIdeas(remainingCalories: 400, remainingProtein: 30, eaten: "", meal: "snack")
        #expect(plan.note == "from the model")
        #expect(plan.foods.allSatisfy { $0.name != "olive oil" })
        #expect(plan.foods.contains { $0.name == "whey" })
    }

    @Test func aMixedIdeaIsTrimmedToWhatFits() async throws {
        GymBroModels.use(FixtureModel(mealPlan: MealFitPlan(
            foods: [MealFit(name: "chicken and rice", grams: 2, why: "plate", calories: 9000, protein: 1, carbs: 1, fat: 1)],
            note: "from the model"
        )))
        defer { GymBroModels.use(nil) }
        let plan = await GymBroIntelligence.mealIdeas(remainingCalories: 400, remainingProtein: 40, eaten: "", meal: "lunch")
        let only = try #require(plan.foods.first)
        #expect(plan.foods.count == 1)
        #expect(abs((only.nutrients.calories ?? 0) - 247.5) < 0.05)
        #expect(plan.note == "from the model")
    }

    @Test func mealIdeasCountPiecesInsteadOfTrustingTwoGrams() async throws {
        GymBroModels.use(FixtureModel(mealPlan: MealFitPlan(
            foods: [MealFit(name: "two eggs", grams: 2, why: "breakfast", calories: 2, protein: 0, carbs: 0, fat: 0)],
            note: "from the model"
        )))
        defer { GymBroModels.use(nil) }
        let plan = await GymBroIntelligence.mealIdeas(remainingCalories: 400, remainingProtein: 20, eaten: "", meal: "breakfast")
        let eggs = try #require(plan.foods.first { $0.name.localizedCaseInsensitiveContains("egg") })
        #expect(abs(eggs.grams - 100) < 0.01)
        #expect(abs((eggs.nutrients.calories ?? 0) - 143) < 0.05)
        #expect(plan.note == "from the model")
    }

    @Test func aLyingWorkoutIsRewrittenBeforeItIsLogged() async throws {
        GymBroModels.use(FixtureModel(workoutParse: SmartWorkoutParse(
            exercises: [SmartWorkoutMove(name: "bench 80 kg 5×5 and dřep 100 kg 3x5", weightKg: 5, reps: 80, sets: 100)],
            summary: "done"
        )))
        defer { GymBroModels.use(nil) }
        let parsed = try #require(await GymBroIntelligence.parseWorkout("legs"))
        #expect(parsed.exercises.count == 2)
        let bench = try #require(parsed.exercises.first { $0.name == "Bench Press" })
        #expect(bench.weightKg == 80)
        #expect(bench.sets == 5)
        #expect(bench.reps == 5)
        let squat = try #require(parsed.exercises.first { $0.name == "Back Squat" })
        #expect(squat.weightKg == 100)
        #expect(squat.sets == 3)
        #expect(squat.reps == 5)
    }

    @Test func pullUpsDoNotInheritABarbell() async throws {
        GymBroModels.use(FixtureModel(workoutParse: SmartWorkoutParse(
            exercises: [SmartWorkoutMove(name: "pull-ups 3x8", weightKg: 80, reps: 3, sets: 8)],
            summary: "ups"
        )))
        defer { GymBroModels.use(nil) }
        let parsed = try #require(await GymBroIntelligence.parseWorkout("ups"))
        let move = try #require(parsed.exercises.first)
        #expect(move.name == "Pull-Up")
        #expect(move.weightKg == 0)
        #expect(move.sets == 3)
        #expect(move.reps == 8)
    }

    @Test func aBlankWorkoutModelStaysBlank() async {
        GymBroModels.use(FixtureModel(workoutParse: nil))
        defer { GymBroModels.use(nil) }
        #expect(await GymBroIntelligence.parseWorkout("bench") == nil)
        #expect(await GymBroIntelligence.parseWorkout(" ") == nil)
    }
}

private struct FixtureModel: GymBroModel {
    var foodParse: SmartFoodParse?
    var mealPlan: MealFitPlan?
    var plate: PlateRead?
    var workoutParse: SmartWorkoutParse?
    var id: String { "fixture" }
    var displayName: String { "Fixture" }
    var isAvailable: Bool { true }
    var supportsPlatePhotos: Bool { false }
    var unavailableReason: String? { nil }

    func text(_ request: GymBroPrompt) async -> String? { nil }
    func parseWorkout(_ text: String, instructions: String) async -> SmartWorkoutParse? { workoutParse }
    func parseFood(_ text: String, instructions: String) async -> SmartFoodParse? { foodParse }
    func readPlate(_ image: UIImage, instructions: String) async -> PlateRead? { plate }
    func mealIdeas(_ brief: String, instructions: String) async -> MealFitPlan? { mealPlan }
}
