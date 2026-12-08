import Foundation
import Testing
@testable import GymBro

struct FoodCatalogLogicTests {
    @Test func ranksExactNameFirst() {
        let exact = FoodProduct(
            source: .usda,
            code: "1",
            name: "Greek yogurt",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 100, protein: 10, carbs: 4, fat: 2)
        )
        let other = FoodProduct(
            source: .usda,
            code: "2",
            name: "Yogurt drink",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 80, protein: 4, carbs: 12, fat: 1)
        )
        let ranked = FoodCatalogLogic.rankProducts(query: "greek yogurt", products: [other, exact], limit: 2)
        #expect(ranked.first?.code == "1")
    }

    @Test func deduplicatesByCodeAndName() {
        let a = FoodProduct(
            source: .openFoodFacts,
            code: "123",
            name: "Oats",
            brand: "Brand",
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients()
        )
        let b = FoodProduct(
            source: .openFoodFacts,
            code: "123",
            name: "Oats duplicate",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients()
        )
        #expect(FoodCatalogLogic.deduplicated([a, b]).count == 1)
    }

    @Test func collapsesPackSizesAndKeepsThePhoto() {
        let photo = URL(string: "https://images.openfoodfacts.org/oats.jpg")
        let thin = FoodProduct(
            source: .openFoodFacts,
            code: "1",
            name: "Oats 500g",
            brand: nil,
            imageURL: photo,
            nutriScore: nil,
            per100g: FoodNutrients()
        )
        let rich = FoodProduct(
            source: .openFoodFacts,
            code: "2",
            name: "Oats",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 389, protein: 13, carbs: 66, fat: 7)
        )
        let result = FoodCatalogLogic.deduplicated([thin, rich])
        #expect(result.count == 1)
        #expect(result[0].code == "2")
        #expect(result[0].imageURL == photo)
        #expect(result[0].per100g.calories == 389)
    }

    @Test func mergesUnbrandedPackagePhotoOntoGenericFood() {
        let photo = URL(string: "https://images.openfoodfacts.org/yogurt.jpg")
        let generic = FoodProduct(
            source: .usda,
            code: "10",
            name: "Greek yogurt",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 97, protein: 9, carbs: 3.9, fat: 5),
            dataType: "Foundation"
        )
        let packaged = FoodProduct(
            source: .openFoodFacts,
            code: "20",
            name: "Greek yogurt",
            brand: nil,
            imageURL: photo,
            nutriScore: "A",
            per100g: FoodNutrients(calories: 100, protein: 9, carbs: 4, fat: 5)
        )
        let branded = FoodProduct(
            source: .openFoodFacts,
            code: "21",
            name: "Greek yogurt",
            brand: "Fage",
            imageURL: photo,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 97, protein: 9, carbs: 4, fat: 5)
        )
        let merged = FoodCatalogLogic.merged(packaged: [packaged, branded], generic: [generic])
        #expect(merged.count == 2)
        let usda = merged.first { $0.source == .usda }
        #expect(usda?.imageURL == photo)
        #expect(usda?.nutriScore == "A")
        #expect(usda?.per100g.calories == 97)
        #expect(merged.contains { $0.brand == "Fage" })
    }

    @Test func keepsFoodsWhoseCaloriesDisagree() {
        let generic = FoodProduct(
            source: .usda,
            code: "1",
            name: "Oat milk",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 48, protein: 1, carbs: 7, fat: 1.5)
        )
        let packaged = FoodProduct(
            source: .openFoodFacts,
            code: "2",
            name: "Oat milk",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 220, protein: 3, carbs: 30, fat: 9)
        )
        #expect(FoodCatalogLogic.merged(packaged: [packaged], generic: [generic]).count == 2)
    }

    @Test func completeMatchOutranksACalorieLessExactName() {
        let exact = FoodProduct(
            source: .openFoodFacts,
            code: "1",
            name: "Banana",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients()
        )
        let complete = FoodProduct(
            source: .openFoodFacts,
            code: "2",
            name: "Banana chips",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 519, protein: 2, carbs: 58, fat: 34)
        )
        let ranked = FoodCatalogLogic.rankProducts(query: "banana", products: [exact, complete], limit: 2)
        #expect(ranked.first?.code == "2")
    }

    @Test func hidesIncompleteFoodsOnceEnoughCompleteMatchesExist() {
        let complete = (0 ..< 8).map { index in
            FoodProduct(
                source: .usda,
                code: "\(index)",
                name: "Oats \(index)",
                brand: nil,
                imageURL: nil,
                nutriScore: nil,
                per100g: FoodNutrients(calories: 389, protein: 17, carbs: 66, fat: 7)
            )
        }
        let incomplete = FoodProduct(
            source: .openFoodFacts,
            code: "missing",
            name: "Oats",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients()
        )
        let hidden = FoodCatalogLogic.preferComplete(complete + [incomplete])
        #expect(hidden.count == 8)
        #expect(hidden.allSatisfy { $0.per100g.resolvedCaloriesPer100g != nil })
        #expect(FoodCatalogLogic.preferComplete(Array(complete.prefix(3)) + [incomplete]).count == 4)
    }

    @Test func plainRiceBeatsABrandThatOnlyStartsWithTheSameWord() {
        let brand = FoodProduct(
            source: .openFoodFacts,
            code: "brand",
            name: "Ryze Mushroom Coffee",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 400, protein: 2, carbs: 40, fat: 10)
        )
        let rice = FoodProduct(
            source: .openFoodFacts,
            code: "rice",
            name: "Thajská jasmínová rýže",
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 350, protein: 7, carbs: 77, fat: 1)
        )
        let ranked = FoodCatalogLogic.rankProducts(query: "ryze", products: [brand, rice], limit: 2)
        #expect(ranked.first?.code == "rice")
        #expect(FoodCatalogLogic.searchPhrases(for: "kureci prsa").contains("chicken breast"))
    }

    @Test func matchesShuffledPartialAndHyphenatedWords() {
        let rice = FoodProduct(
            source: .openFoodFacts,
            code: "rice",
            name: "Rice Protein",
            brand: "GymBeam",
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 386, protein: 80, carbs: 7, fat: 6)
        )
        let whey = FoodProduct(
            source: .openFoodFacts,
            code: "whey",
            name: "Whey protein",
            brand: "GymBeam",
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 384, protein: 74, carbs: 8, fat: 6)
        )
        #expect(FoodCatalogLogic.catalogPhrase(for: "gym-beam protein ric") == "gymbeam protein rice")
        for query in ["protein rice gymbeam", "gym-beam protein ric", "gymbe rice pro"] {
            let ranked = FoodCatalogLogic.rankProducts(query: query, products: [whey, rice], limit: 2)
            #expect(ranked.first?.code == "rice")
            #expect(ranked.contains { $0.code == "whey" } == false)
        }
    }

    @Test func brandAndEveryWordOutrankADifferentProduct() {
        let rice = FoodProduct(
            source: .openFoodFacts,
            code: "rice",
            name: "Rice Protein",
            brand: "GymBeam",
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 386, protein: 80, carbs: 4, fat: 6)
        )
        let cream = FoodProduct(
            source: .openFoodFacts,
            code: "cream",
            name: "Protein Cream of Rice chocolate",
            brand: "GymBeam",
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 328, protein: 35, carbs: 50, fat: 4)
        )
        let whey = FoodProduct(
            source: .openFoodFacts,
            code: "whey",
            name: "Whey protein - GymBeam",
            brand: "GymBeam",
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 384, protein: 74, carbs: 8, fat: 6)
        )
        let ranked = FoodCatalogLogic.rankProducts(query: "gymbeam rice protein", products: [whey, cream, rice], limit: 3)
        #expect(ranked.first?.code == "rice")
        #expect(ranked.contains { $0.code == "whey" } == false)
    }

    @Test func groupsFlavoursOfTheSameProduct() {
        func powder(_ code: String, _ name: String) -> FoodProduct {
            FoodProduct(
                source: .openFoodFacts,
                code: code,
                name: name,
                brand: "GymBeam",
                imageURL: nil,
                nutriScore: nil,
                per100g: FoodNutrients(calories: 370, protein: 74, carbs: 6, fat: 6)
            )
        }
        let rows = FoodCatalogLogic.rows(from: [
            powder("1", "True Whey Protein Chocolate"),
            powder("2", "True Whey protein - Vanilla"),
            powder("3", "True Whey Protein"),
            powder("4", "Rice Protein"),
        ])
        let whey = rows.first { $0.flavors.count > 1 }
        #expect(whey?.flavors.count == 3)
        #expect(whey?.flavors.contains { $0.name == "Original" } == true)
        #expect(rows.contains { $0.product.code == "4" && $0.flavors.isEmpty })
    }

    @Test func groupsBrandFlavoursAndLeavesDifferentFoodsApart() {
        func item(_ code: String, _ name: String, _ brand: String) -> FoodProduct {
            FoodProduct(
                source: .openFoodFacts,
                code: code,
                name: name,
                brand: brand,
                imageURL: nil,
                nutriScore: nil,
                per100g: FoodNutrients(calories: 80, protein: 4, carbs: 10, fat: 2)
            )
        }
        let rows = FoodCatalogLogic.rows(from: [
            item("a", "Activia Jahoda", "Activia"),
            item("b", "Activia Vanilka", "Activia"),
            item("c", "Banana chips", "Nestle"),
            item("d", "Chocolate chips", "Nestle"),
        ])
        #expect(rows.contains { $0.flavors.count == 2 && $0.flavors.contains { $0.name == "Strawberry" } })
        #expect(rows.filter { $0.product.code == "c" || $0.product.code == "d" }.allSatisfy { $0.flavors.isEmpty })
    }

    @Test func matchesCreatineUnderItsCzechName() {
        let creatine = FoodProduct(
            source: .gymbeam,
            code: "8586028126011",
            name: "100% Creatine Monohydrate",
            brand: "GymBeam",
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(calories: 0, protein: 0, carbs: 0, fat: 0)
        )
        let czech = FoodProduct(
            source: .gymbeam,
            code: "czech",
            name: "100 % Kreatin monohydrát",
            brand: "GymBeam",
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients()
        )
        let ranked = FoodCatalogLogic.rankProducts(query: "gymbeam creatine", products: [czech, creatine], limit: 2)
        #expect(ranked.contains { $0.code == "8586028126011" })
        #expect(ranked.contains { $0.code == "czech" })
    }

    @Test func groupsCatalogFlavoursThatShareALine() {
        func item(_ code: String, _ flavor: String) -> FoodProduct {
            FoodProduct(
                source: .gymbeam,
                code: code,
                name: "Rice Protein",
                brand: "GymBeam",
                imageURL: nil,
                nutriScore: nil,
                per100g: FoodNutrients(calories: 370, protein: 74, carbs: 8, fat: 6),
                lineID: "gymbeam:8665",
                flavorName: flavor
            )
        }
        let rows = FoodCatalogLogic.rows(from: [
            item("1", "Chocolate"),
            item("2", "Vanilla"),
            item("3", "Unflavored"),
        ])
        #expect(rows.count == 1)
        #expect(rows[0].title == "Rice Protein")
        #expect(rows[0].flavors.map(\.name) == ["Unflavored", "Chocolate", "Vanilla"])
    }

    @Test func readsManufacturerNutritionTable() {
        let html = #"""
        "id":[0,8666],"title":[0,"Nutriční hodnoty"],"header":[1,[[0,"Nutriční hodnoty"],[0,"100 g"],[0,"1 odměrka (35 g)"],[0,"*RI"]]],"rows":[1,[[1,[[0,"Energetická hodnota"],[0,"1563 kJ / 370 kcal"],[0,"547 kJ / 130 kcal"],[0,"6.5 %"]]],[1,[[0,"Tuky"],[0,"5.9 g"],[0,"2.1 g"],[0,"3 %"]]],[1,[[0,"Bílkoviny"],[0,"74 g"],[0,"26 g"],[0,"52 %"]]],[1,[[0,"Sůl"],[0,"0.58 g"],[0,"0.2 g"],[0,"3.3 %"]]]]]
        """#
        let table = GymBeamCatalog.nutritionTables(in: html)["8666"]
        #expect(table?.nutrients.calories == 370)
        #expect(table?.nutrients.protein == 74)
        #expect(table?.nutrients.fat == 5.9)
        #expect(table?.nutrients.salt == 0.58)
        #expect(table?.servingGrams == 35)
    }

    @Test func searchesEnglishAndTheActiveLanguage() {
        let czech = FoodCatalogLogic.searchPhrases(for: "kuřecí prsa", languageCode: "cs")
        #expect(czech.contains("chicken breast"))
        #expect(czech.contains { FoodCatalogLogic.fold($0) == "kureci prsa" })

        let englishQuery = FoodCatalogLogic.searchPhrases(for: "chicken breast", languageCode: "cs")
        #expect(englishQuery.contains("chicken breast"))
        #expect(englishQuery.contains { FoodCatalogLogic.fold($0) == "kureci prsa" })

        let englishOnly = FoodCatalogLogic.searchPhrases(for: "chicken breast", languageCode: "en")
        #expect(englishOnly.contains("chicken breast"))
        #expect(englishOnly.contains { FoodCatalogLogic.fold($0) == "kureci prsa" } == false)

        #expect(FoodCatalogLogic.translatedPhrase("protein rýže gymbeam", languageCode: "en") == "protein rice gymbeam")
        #expect(FoodCatalogLogic.translatedPhrase("gymbeam rice protein", languageCode: "cs") == "gymbeam rýžový protein")

        let shown = FoodCatalogLogic.preferredName(
            localized: "Rýže",
            english: "Rice",
            generic: "Rice",
            languageCode: "cs"
        )
        #expect(shown.name == "Rýže")
        #expect(shown.searchNames == "Rice")
        let english = FoodCatalogLogic.preferredName(
            localized: "Rýže",
            english: "Rice",
            generic: "Rice",
            languageCode: "en"
        )
        #expect(english.name == "Rice")
        #expect(english.searchNames == "Rýže")
    }
}
