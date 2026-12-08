import Testing
@testable import GymBro

struct GroundedLine: Sendable, CustomTestStringConvertible {
    var name: String
    var modelGrams: Double = 1
    var calories: Double = 1
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0
    var fiber: Double = 0
    var expectGrams: Double
    var expectCalories: Double
    var expectProtein: Double
    var expectLines: Int = 1
    var testDescription: String { "\(name) @ \(modelGrams)g" }
}

/// Differential, metamorphic, and adversarial checks. Each case is an oracle the table has to hit exactly.
struct FoodStrictTests {
    private static let lines: [GroundedLine] = [
        GroundedLine(name: "200 g chicken breast", expectGrams: 200, expectCalories: 330, expectProtein: 62),
        GroundedLine(name: "200g chicken breast", expectGrams: 200, expectCalories: 330, expectProtein: 62),
        GroundedLine(name: "200 grams chicken breast", expectGrams: 200, expectCalories: 330, expectProtein: 62),
        GroundedLine(name: "200 gramů kuřecího", expectGrams: 200, expectCalories: 330, expectProtein: 62),
        GroundedLine(name: "0,2 kg chicken breast", expectGrams: 200, expectCalories: 330, expectProtein: 62),
        GroundedLine(name: "0.2kg chicken breast", expectGrams: 200, expectCalories: 330, expectProtein: 62),
        GroundedLine(name: "chicken breast 200 grams", expectGrams: 200, expectCalories: 330, expectProtein: 62),
        GroundedLine(name: "200 grams of chicken breast", expectGrams: 200, expectCalories: 330, expectProtein: 62),
        GroundedLine(name: "1,5 kg rýže", expectGrams: 1500, expectCalories: 1950, expectProtein: 40.5),
        GroundedLine(name: "1.5 kg rice", expectGrams: 1500, expectCalories: 1950, expectProtein: 40.5),
        GroundedLine(name: "12,5 kg rice", expectGrams: 2000, expectCalories: 2600, expectProtein: 54),
        GroundedLine(name: "250 ml milk", expectGrams: 250, expectCalories: 117.5, expectProtein: 8.5),
        GroundedLine(name: "250ml mléko", expectGrams: 250, expectCalories: 117.5, expectProtein: 8.5),
        GroundedLine(name: "two eggs", modelGrams: 2, expectGrams: 100, expectCalories: 143, expectProtein: 13),
        GroundedLine(name: "two eggs", modelGrams: 50, expectGrams: 100, expectCalories: 143, expectProtein: 13),
        GroundedLine(name: "dvě vejce", modelGrams: 2, expectGrams: 100, expectCalories: 143, expectProtein: 13),
        GroundedLine(name: "pár vajec", modelGrams: 2, expectGrams: 100, expectCalories: 143, expectProtein: 13),
        GroundedLine(name: "2 eggs", modelGrams: 100, expectGrams: 100, expectCalories: 143, expectProtein: 13),
        GroundedLine(name: "2 eggs", modelGrams: 110, expectGrams: 110, expectCalories: 157.3, expectProtein: 14.3),
        GroundedLine(name: "2 eggs 180 g", modelGrams: 2, expectGrams: 180, expectCalories: 257.4, expectProtein: 23.4),
        GroundedLine(name: "one scoop whey", modelGrams: 1, expectGrams: 30, expectCalories: 120, expectProtein: 24),
        GroundedLine(name: "two scoops of whey", modelGrams: 2, expectGrams: 60, expectCalories: 240, expectProtein: 48),
        GroundedLine(name: "three bananas", modelGrams: 3, expectGrams: 360, expectCalories: 320.4, expectProtein: 3.96),
        GroundedLine(name: "pět rice cakes", modelGrams: 5, expectGrams: 45, expectCalories: 174.15, expectProtein: 3.6),
    ]

    @Test(arguments: FoodStrictTests.lines)
    func everySpellingLandsOnTheSamePortion(_ line: GroundedLine) throws {
        let resolved = FoodStaples.expand(item(line)).map(FoodStaples.resolve)
        #expect(resolved.count == line.expectLines)
        let food = try #require(resolved.first)
        #expect(abs(food.grams - line.expectGrams) < 0.01)
        #expect(abs(food.calories - line.expectCalories) < 0.05)
        #expect(abs(food.protein - line.expectProtein) < 0.05)
        #expect(food.fiber <= food.carbs + 0.01)
        #expect(FoodStaples.matchesTable(name: food.name, grams: food.grams, calories: food.calories))
        let again = FoodStaples.expand(food).map(FoodStaples.resolve)
        #expect(again.map(\.grams) == resolved.map(\.grams))
        #expect(again.map(\.calories) == resolved.map(\.calories))
    }

    @Test func amountsAreReadWithoutSwallowingTheFoodName() {
        #expect(FoodStaples.statedGrams(in: "2 eggs") == nil)
        #expect(FoodStaples.statedGrams(in: "two eggs") == nil)
        #expect(FoodStaples.statedGrams(in: "200 grams") == 200)
        #expect(FoodStaples.statedGrams(in: "200 gramů") == 200)
        #expect(FoodStaples.statedGrams(in: "1,5 kg") == 1500)
        #expect(FoodStaples.statedGrams(in: "1.5kg") == 1500)
        #expect(FoodStaples.statedGrams(in: "250ml") == 250)
        #expect(FoodStaples.statedGrams(in: "0.2 kg") == 200)
        #expect(FoodStaples.displayName("200 grams of chicken breast") == "chicken breast")
        #expect(FoodStaples.displayName("two eggs") == "eggs")
        #expect(FoodStaples.displayName("dvě vejce") == "vejce")
        #expect(FoodStaples.displayName("12,5 kg rice") == "rice")
    }

    @Test func aDecimalCommaIsNotASecondFood() {
        let rice = FoodStaples.expand(item(GroundedLine(name: "12,5 kg rice", expectGrams: 0, expectCalories: 0, expectProtein: 0)))
        #expect(rice.count == 1)
        let plate = FoodStaples.expand(item(GroundedLine(name: "1,5 kg rice, broccoli", modelGrams: 10, calories: 10, expectGrams: 0, expectCalories: 0, expectProtein: 0)))
            .map(FoodStaples.resolve)
        #expect(plate.count == 2)
        #expect(plate.contains { abs($0.grams - 1500) < 0.01 && abs($0.calories - 1950) < 0.05 })
        #expect(plate.contains { FoodStaples.match($0.name)?.id == "broccoli" })
    }

    @Test func twoFoodsAreNotAssignedToWhicheverAliasSortsFirst() {
        #expect(FoodStaples.match("beef rice") == nil)
        #expect(FoodStaples.match("beef, rice") == nil)
        #expect(FoodStaples.match("tuna steak") == nil)
        #expect(FoodStaples.match("chicken + rice") == nil)
        #expect(FoodStaples.match("sweet potato")?.id == "sweet-potato")
        #expect(FoodStaples.match("grilled chicken")?.id == "chicken-breast")
        #expect(FoodStaples.match("grilled chicken breast")?.id == "chicken-breast")
        #expect(FoodStaples.match("grilled chicken thigh")?.id == "chicken-thigh")
        #expect(FoodStaples.match("kuřecí stehno")?.id == "chicken-thigh")
        let joined = FoodStaples.expand(item(GroundedLine(name: "chicken+rice", modelGrams: 2, calories: 9000, expectGrams: 0, expectCalories: 0, expectProtein: 0)))
            .map(FoodStaples.resolve)
        #expect(joined.count == 2)
        #expect(Set(joined.compactMap { FoodStaples.match($0.name)?.id }) == ["chicken-breast", "rice"])
    }

    @Test func anUnknownPlateKeepsItsEnergyInsteadOfCopyingIt() {
        let honest = FoodStaples.expand(item(GroundedLine(
            name: "alpha stew and beta sauce", modelGrams: 200, calories: 400, protein: 20, carbs: 30, fat: 16, fiber: 4,
            expectGrams: 0, expectCalories: 0, expectProtein: 0
        ))).map(FoodStaples.resolve)
        #expect(honest.count == 2)
        #expect(abs(honest.reduce(0) { $0 + $1.calories } - 400) < 0.5)
        #expect(abs(honest.reduce(0) { $0 + $1.protein } - 20) < 0.05)

        let lying = FoodStaples.expand(item(GroundedLine(
            name: "alpha stew and beta sauce", modelGrams: 200, calories: 5000, protein: 20, carbs: 30, fat: 16, fiber: 4,
            expectGrams: 0, expectCalories: 0, expectProtein: 0
        ))).map(FoodStaples.resolve)
        #expect(abs(lying.reduce(0) { $0 + $1.calories } - 344) < 0.5)
        #expect(lying.allSatisfy { $0.calories < 200 })
        #expect(lying.allSatisfy { $0.fiber <= $0.carbs + 0.01 })
        #expect(lying.allSatisfy { $0.protein + $0.carbs + $0.fat <= $0.grams * 1.05 + 0.01 })
    }

    @Test func garbageNumbersCannotLeaveTheTable() {
        let chicken = FoodStaples.resolve(item(GroundedLine(
            name: "chicken breast", modelGrams: .nan, calories: .infinity, protein: .nan, carbs: -.infinity, fat: .nan, fiber: .nan,
            expectGrams: 0, expectCalories: 0, expectProtein: 0
        )))
        #expect(chicken.grams == 1)
        #expect(abs(chicken.calories - 1.65) < 0.01)
        #expect(chicken.protein.isFinite && chicken.protein >= 0)
        #expect(chicken.carbs.isFinite && chicken.fat.isFinite && chicken.fiber.isFinite)

        let paste = FoodStaples.resolve(item(GroundedLine(
            name: "mystery paste", modelGrams: .infinity, calories: .nan, protein: .nan, carbs: -5, fat: .infinity, fiber: 4,
            expectGrams: 0, expectCalories: 0, expectProtein: 0
        )))
        #expect(paste.grams == 1)
        #expect(paste.calories == 0)
        #expect(paste.protein == 0)
        #expect(paste.fat == 0)
        #expect(paste.fiber == 0)
    }

    @Test(arguments: FoodStaples.all.map(\.id))
    func portionScalesInAStraightLine(_ id: String) throws {
        let staple = try #require(FoodStaples.staple(id: id))
        let per100 = try #require(staple.per100.calories)
        for grams in [1.0, 37, 100, 250, 2_000] {
            let scaled = FoodStaples.portion(staple, grams: grams)
            #expect(abs((scaled.calories ?? 0) - per100 * grams / 100) < 0.02)
            #expect(abs((scaled.protein ?? 0) - (staple.per100.protein ?? 0) * grams / 100) < 0.02)
            #expect((scaled.fiber ?? 0) <= (scaled.carbs ?? 0) + 0.01)
        }
    }

    @Test(arguments: [80.0, 180, 250, 400, 700, 1200])
    func everyBudgetStaysInsideTheTable(_ cap: Double) throws {
        let banned = ["olive oil", "butter", "honey", "bacon", "dark chocolate", "milk chocolate"]
        for meal in ["breakfast", "lunch", "dinner", "snack"] {
            let ideas = FoodStaples.ideas(remainingCalories: cap, remainingProtein: 30, avoiding: "", meal: meal)
            let kept = FoodStaples.accepted(ideas, remainingCalories: cap, avoiding: "")
            #expect(kept.map(\.id) == ideas.map(\.id))
            #expect(ideas.count <= 3)
            #expect(Set(ideas.map(\.name)).count == ideas.count)
            let sum = ideas.reduce(0) { $0 + ($1.nutrients.calories ?? 0) }
            #expect(sum <= cap + 10)
            for idea in ideas {
                #expect(!banned.contains(idea.name))
                let staple = try #require(FoodStaples.match(idea.name))
                #expect(staple.suggestible)
                let scaled = FoodStaples.portion(staple, grams: idea.grams)
                #expect(abs((idea.nutrients.calories ?? 0) - (scaled.calories ?? 0)) < 0.01)
                #expect(abs((idea.nutrients.protein ?? 0) - (scaled.protein ?? 0)) < 0.01)
                #expect(idea.grams.isFinite && idea.grams >= 15)
                #expect((idea.nutrients.fiber ?? 0) <= (idea.nutrients.carbs ?? 0) + 0.01)
            }
            if meal == "dinner", cap >= 400 {
                let ids = Set(ideas.compactMap { FoodStaples.match($0.name)?.id })
                #expect(!ids.contains("whey"))
                #expect(!ids.contains("protein-bar"))
            }
        }
    }

    @Test func ideasDoNotChangeBetweenCalls() {
        let first = FoodStaples.ideas(remainingCalories: 450, remainingProtein: 35, avoiding: "rice", meal: "dinner")
        let second = FoodStaples.ideas(remainingCalories: 450, remainingProtein: 35, avoiding: "rice", meal: "dinner")
        #expect(first.map(\.name) == second.map(\.name))
        #expect(first.map(\.grams) == second.map(\.grams))
        #expect(!first.contains { $0.name == "rice" })
    }

    @Test func avoidingAFoodRemovesThatFoodInEitherCase() {
        for staple in FoodStaples.all where staple.suggestible {
            let ideas = FoodStaples.ideas(
                remainingCalories: 500,
                remainingProtein: 20,
                avoiding: staple.name.uppercased(),
                meal: "lunch"
            )
            #expect(!ideas.contains { $0.name == staple.name })
        }
    }

    @Test func acceptedDropsOilDuplicatesAndPortionsThatDoNotFit() {
        let whey = SuggestedFood(
            id: "whey-a", name: "whey", grams: 30, why: "protein",
            nutrients: FoodNutrients(calories: 120, protein: 24, carbs: 1.8, fat: 2.1), meal: "snack"
        )
        let wheyAgain = SuggestedFood(
            id: "whey-b", name: "whey", grams: 30, why: "again",
            nutrients: FoodNutrients(calories: 120, protein: 24, carbs: 1.8, fat: 2.1), meal: "snack"
        )
        let oil = SuggestedFood(
            id: "oil", name: "olive oil", grams: 10, why: "fat",
            nutrients: FoodNutrients(calories: 88.4, protein: 0, carbs: 0, fat: 10), meal: "snack"
        )
        let chicken = SuggestedFood(
            id: "chicken", name: "chicken breast", grams: 400, why: "too much",
            nutrients: FoodNutrients(calories: 660, protein: 124, carbs: 0, fat: 14.4), meal: "snack"
        )
        let kept = FoodStaples.accepted([oil, whey, wheyAgain, chicken], remainingCalories: 400, avoiding: "kuřecí prsa")
        #expect(kept.map(\.name) == ["whey"])
    }

    @Test(arguments: FoodStaples.all.map(\.id))
    func lookupAgreesWithTheTable(_ id: String) async throws {
        let staple = try #require(FoodStaples.staple(id: id))
        let text = try await FoodLookupTool().call(arguments: FoodLookupTool.Arguments(food: staple.name))
        let kcal = Int((staple.per100.calories ?? 0).rounded())
        #expect(text.contains("\(staple.name) per 100 g: \(kcal) kcal"))
        #expect(text.contains("Typical portion \(Int(staple.typicalGrams.rounded())) g"))
        if let piece = staple.pieceGrams {
            #expect(text.contains("One piece is \(Int(piece.rounded())) g"))
        } else {
            #expect(!text.contains("One piece"))
        }
    }

    @Test func lookupRefusesAMixedPlateAndStillKnowsOil() async throws {
        let mixed = try await FoodLookupTool().call(arguments: FoodLookupTool.Arguments(food: "chicken and rice"))
        #expect(mixed.contains("No local record"))
        let oil = try await FoodLookupTool().call(arguments: FoodLookupTool.Arguments(food: "olivový olej"))
        #expect(oil.contains("olive oil per 100 g: 884 kcal"))
        let cakes = try await FoodLookupTool().call(arguments: FoodLookupTool.Arguments(food: "rice cakes"))
        #expect(cakes.contains("rice cake per 100 g"))
        #expect(cakes.contains("One piece is 9 g"))
    }

    private func item(_ line: GroundedLine) -> SmartFoodItem {
        SmartFoodItem(
            name: line.name,
            grams: line.modelGrams,
            calories: line.calories,
            protein: line.protein,
            carbs: line.carbs,
            fat: line.fat,
            fiber: line.fiber,
            meal: "lunch"
        )
    }
}
