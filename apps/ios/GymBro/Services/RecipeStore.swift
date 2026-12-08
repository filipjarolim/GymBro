import Foundation
import Observation

@MainActor
@Observable
final class RecipeStore {
    private(set) var recipes: [Recipe] = []
    private(set) var foods: [CustomFood] = []
    private var stamp: RecipePersistence.Stamp?

    init() {
        reload()
    }

    func reload() {
        let next = RecipePersistence.stamp()
        guard next != stamp else { return }
        stamp = next
        recipes = RecipePersistence.loadRecipes().sorted { $0.updatedAt > $1.updatedAt }
        foods = RecipePersistence.loadFoods().sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    func recipe(id: UUID) -> Recipe? {
        recipes.first { $0.id == id }
    }

    func food(id: UUID) -> CustomFood? {
        foods.first { $0.id == id }
    }

    func save(_ recipe: Recipe) {
        var recipe = recipe
        recipe.name = recipe.name.trimmingCharacters(in: .whitespacesAndNewlines)
        recipe.updatedAt = .now
        recipe.servings = max(1, recipe.servings)
        if let index = recipes.firstIndex(where: { $0.id == recipe.id }) {
            recipes[index] = recipe
        } else {
            recipes.insert(recipe, at: 0)
        }
        recipes.sort { $0.updatedAt > $1.updatedAt }
        RecipePersistence.saveRecipes(recipes)
        stamp = RecipePersistence.stamp()
    }

    func deleteRecipe(id: UUID) {
        guard let recipe = recipe(id: id) else { return }
        RecipePersistence.deleteImage(fileName: recipe.imageFile)
        recipes.removeAll { $0.id == id }
        RecipePersistence.saveRecipes(recipes)
        stamp = RecipePersistence.stamp()
        GymBroHaptics.lightImpact()
    }

    func duplicate(_ recipe: Recipe) -> Recipe {
        var copy = recipe
        copy.id = UUID()
        copy.name = recipe.name.trimmingCharacters(in: .whitespacesAndNewlines) + " copy"
        copy.createdAt = .now
        copy.updatedAt = .now
        copy.ingredients = recipe.ingredients.map { ingredient in
            var ingredient = ingredient
            ingredient.id = UUID()
            return ingredient
        }
        copy.steps = recipe.steps.map { step in
            var step = step
            step.id = UUID()
            return step
        }
        copy.imageFile = nil
        if let file = recipe.imageFile,
           let url = imageURL(fileName: file),
           let data = try? Data(contentsOf: url) {
            copy.imageFile = RecipePersistence.writeImage(data)
        }
        save(copy)
        return copy
    }

    func save(_ food: CustomFood) {
        var food = food
        food.name = food.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = foods.firstIndex(where: { $0.id == food.id }) {
            foods[index] = food
        } else {
            foods.append(food)
        }
        foods.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        RecipePersistence.saveFoods(foods)
        stamp = RecipePersistence.stamp()
    }

    func deleteFood(id: UUID) {
        guard let food = food(id: id) else { return }
        RecipePersistence.deleteImage(fileName: food.imageFile)
        foods.removeAll { $0.id == id }
        RecipePersistence.saveFoods(foods)
        stamp = RecipePersistence.stamp()
        GymBroHaptics.lightImpact()
    }

    func containsFood(name: String, brand: String?) -> Bool {
        let needle = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let brandNeedle = brand?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return foods.contains { food in
            food.name.caseInsensitiveCompare(needle) == .orderedSame
                && (food.brand ?? "") == brandNeedle
        }
    }

    @discardableResult
    func saveFromCatalog(_ product: FoodProduct) -> Bool {
        guard !containsFood(name: product.name, brand: product.brand) else { return false }
        save(CustomFood.fromCatalog(product))
        return true
    }

    func recipes(matching query: String) -> [Recipe] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return recipes }
        return recipes.filter { recipe in
            let extra = ([recipe.summary] + recipe.ingredients.map(\.name)).compactMap { $0 }.joined(separator: " ")
            return FoodCatalogLogic.matches(needle, name: recipe.name, extra: extra)
        }
    }

    func foods(matching query: String) -> [CustomFood] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return foods }
        return foods.filter { food in
            FoodCatalogLogic.matches(needle, name: food.name, brand: food.brand)
        }
    }

    func products(matching query: String) -> [FoodProduct] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = needle.count >= 2 ? foods(matching: needle) : []
        return matches.map { food in
            food.asProduct(localImage: imageURL(fileName: food.imageFile))
        }
    }

    func imageURL(fileName: String?) -> URL? {
        guard let fileName, !fileName.isEmpty else { return nil }
        let url = RecipePersistence.imageURL(fileName: fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func storeImage(_ data: Data) -> String? {
        RecipePersistence.writeImage(data)
    }

    func deleteImage(fileName: String?) {
        RecipePersistence.deleteImage(fileName: fileName)
    }
}
