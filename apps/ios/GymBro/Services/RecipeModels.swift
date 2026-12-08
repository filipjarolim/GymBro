import Foundation

enum RecipeDifficulty: String, Codable, CaseIterable, Sendable, Identifiable {
    case easy
    case medium
    case hard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .easy: L10n.text("Easy")
        case .medium: L10n.text("Medium")
        case .hard: L10n.text("Hard")
        }
    }
}

enum NutrientBasis: String, CaseIterable, Identifiable, Sendable {
    case per100g
    case perPortion

    var id: String { rawValue }

    var title: String {
        switch self {
        case .per100g: L10n.text("Per 100 g")
        case .perPortion: L10n.text("For this amount")
        }
    }
}

struct RecipeIngredient: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var name: String
    var brand: String?
    var grams: Double
    var quantityLabel: String?
    var note: String?
    var per100g: FoodNutrients
    var imageURL: String?
    var catalogID: String?
    var customFoodID: UUID?

    init(
        id: UUID = UUID(),
        name: String,
        brand: String? = nil,
        grams: Double,
        quantityLabel: String? = nil,
        note: String? = nil,
        per100g: FoodNutrients,
        imageURL: String? = nil,
        catalogID: String? = nil,
        customFoodID: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.grams = grams
        self.quantityLabel = quantityLabel
        self.note = note
        self.per100g = per100g
        self.imageURL = imageURL
        self.catalogID = catalogID
        self.customFoodID = customFoodID
    }

    init(product: FoodProduct, grams: Double, quantityLabel: String? = nil, note: String? = nil) {
        let label = quantityLabel?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.init(
            name: product.name,
            brand: product.brand,
            grams: grams,
            quantityLabel: label?.isEmpty == false ? label : nil,
            note: trimmedNote?.isEmpty == false ? trimmedNote : nil,
            per100g: product.per100g,
            imageURL: product.imageURL?.absoluteString,
            catalogID: product.source == .custom ? nil : product.id,
            customFoodID: product.source == .custom ? UUID(uuidString: product.code) : nil
        )
    }
}

struct RecipeStep: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var text: String
    var minutes: Int
    /// Extra seconds on top of `minutes`, so a 90 second wait can be stored.
    var seconds: Int
    var temperatureC: Int?

    var durationSeconds: Int { minutes * 60 + min(max(seconds, 0), 59) }

    var hasContent: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || durationSeconds > 0
            || temperatureC != nil
    }

    init(id: UUID = UUID(), text: String = "", minutes: Int = 0, seconds: Int = 0, temperatureC: Int? = nil) {
        self.id = id
        self.text = text
        self.minutes = minutes
        self.seconds = seconds
        self.temperatureC = temperatureC
    }

    enum CodingKeys: String, CodingKey {
        case id, text, minutes, seconds, temperatureC
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        minutes = try container.decodeIfPresent(Int.self, forKey: .minutes) ?? 0
        seconds = try container.decodeIfPresent(Int.self, forKey: .seconds) ?? 0
        temperatureC = try container.decodeIfPresent(Int.self, forKey: .temperatureC)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(text, forKey: .text)
        try container.encode(minutes, forKey: .minutes)
        try container.encode(seconds, forKey: .seconds)
        try container.encodeIfPresent(temperatureC, forKey: .temperatureC)
    }
}

struct Recipe: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var name: String
    var summary: String?
    var servings: Int
    var prepMinutes: Int
    var cookMinutes: Int
    var restMinutes: Int
    var difficulty: RecipeDifficulty?
    var meal: MealSlot?
    var ingredients: [RecipeIngredient]
    var steps: [RecipeStep]
    var notes: String?
    var imageFile: String?
    var createdAt: Date
    var updatedAt: Date

    var totalMinutes: Int { prepMinutes + cookMinutes + restMinutes }

    var timedSteps: [RecipeStep] {
        steps.filter(\.hasContent)
    }

    func batchNutrients() -> FoodNutrients {
        ingredients.reduce(into: FoodNutrients()) { partial, ingredient in
            partial = partial.adding(ingredient.per100g.scaled(toGrams: ingredient.grams))
        }
    }

    func nutrients(servings eaten: Double) -> FoodNutrients {
        batchNutrients().multiplied(by: eaten / Double(max(servings, 1)))
    }

    func grams(servings eaten: Double) -> Double {
        let total = ingredients.reduce(0.0) { $0 + max($1.grams, 0) }
        return total * eaten / Double(max(servings, 1))
    }

    func scaledGrams(_ grams: Double, toServings target: Double) -> Double {
        grams * target / Double(max(servings, 1))
    }

    func coverURL(localFile: (String?) -> URL?) -> URL? {
        if let local = localFile(imageFile) { return local }
        return ingredients.lazy.compactMap { ingredient in
            ingredient.imageURL.flatMap { URL(string: $0) }
        }.first
    }

    static func draft() -> Recipe {
        Recipe(
            id: UUID(),
            name: "",
            summary: nil,
            servings: 2,
            prepMinutes: 0,
            cookMinutes: 0,
            restMinutes: 0,
            difficulty: nil,
            meal: nil,
            ingredients: [],
            steps: [],
            notes: nil,
            imageFile: nil,
            createdAt: .now,
            updatedAt: .now
        )
    }
}

struct CustomFood: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var name: String
    var brand: String?
    var notes: String?
    var per100g: FoodNutrients
    var servingLabel: String?
    var servingGrams: Double?
    var imageFile: String?
    var remoteImageURL: String?
    var createdAt: Date

    func asProduct(localImage: URL?) -> FoodProduct {
        let remote = remoteImageURL.flatMap { URL(string: $0) }
        return FoodProduct(
            source: .custom,
            code: id.uuidString,
            name: name,
            brand: brand,
            imageURL: localImage ?? remote,
            nutriScore: nil,
            per100g: per100g,
            servingGrams: servingGrams,
            servingLabel: servingLabel
        )
    }

    static func draft() -> CustomFood {
        CustomFood(
            id: UUID(),
            name: "",
            brand: nil,
            notes: nil,
            per100g: FoodNutrients(),
            servingLabel: nil,
            servingGrams: nil,
            imageFile: nil,
            remoteImageURL: nil,
            createdAt: .now
        )
    }

    static func fromCatalog(_ product: FoodProduct) -> CustomFood {
        CustomFood(
            id: UUID(),
            name: product.name,
            brand: product.brand,
            notes: nil,
            per100g: product.per100g,
            servingLabel: product.servingLabel,
            servingGrams: product.servingGrams,
            imageFile: nil,
            remoteImageURL: product.imageURL?.absoluteString,
            createdAt: .now
        )
    }
}

enum RecipeRoute: Hashable, Sendable {
    case detail(UUID)
    case cook(UUID)
}

enum RecipeFormatting {
    static func grams(_ value: Double) -> String {
        let rounded = value.rounded()
        if abs(value - rounded) < 0.05 {
            return "\(Int(rounded)) g"
        }
        return value.formatted(.number.precision(.fractionLength(1))) + " g"
    }

    static func minutes(_ value: Int) -> String {
        guard value > 0 else { return "0 min" }
        if value < 60 { return "\(value) min" }
        let hours = value / 60
        let rest = value % 60
        if rest == 0 { return "\(hours) h" }
        return "\(hours) h \(rest) min"
    }

    static func duration(minutes: Int, seconds: Int) -> String {
        let total = minutes * 60 + min(max(seconds, 0), 59)
        guard total > 0 else { return L10n.text("No timer") }
        let wholeMinutes = total / 60
        let remainder = total % 60
        if wholeMinutes == 0 { return "\(remainder) s" }
        if remainder == 0 { return Self.minutes(wholeMinutes) }
        return "\(wholeMinutes) min \(remainder) s"
    }

    static func servingCount(_ value: Double) -> String {
        let number = value.formatted(.number.precision(.fractionLength(0...1)).locale(AppLanguageController.resolvedLocale))
        return "\(number) \(servingWord(for: value))"
    }

    private static func servingWord(for value: Double) -> String {
        switch AppLanguageController.resolvedCode {
        case "cs":
            if abs(value - 1) < 0.05 { return "porce" }
            let whole = Int(value)
            let teen = (whole % 100) / 10 == 1
            if abs(value - Double(whole)) < 0.05, (2 ... 4).contains(whole % 10), !teen {
                return "porce"
            }
            return "porcí"
        default:
            return abs(value - 1) < 0.001 ? "serving" : "servings"
        }
    }

    static func kcal(_ value: Double?) -> String {
        guard let value else { return "—" }
        return "\(Int(value.rounded())) kcal"
    }

    static func macroLine(_ nutrients: FoodNutrients) -> String {
        "\(L10n.text("Protein")) \(amount(nutrients.protein))  ·  \(L10n.text("Carbs")) \(amount(nutrients.carbs))  ·  \(L10n.text("Fat")) \(amount(nutrients.fat))"
    }

    static func amount(_ value: Double?) -> String {
        guard let value else { return "—" }
        return "\(Int(value.rounded())) g"
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    static func timeSummary(prep: Int, cook: Int, rest: Int) -> String {
        var parts: [String] = []
        if prep > 0 { parts.append("\(L10n.text("Prep")) \(minutes(prep))") }
        if cook > 0 { parts.append("\(L10n.text("Cooking")) \(minutes(cook))") }
        if rest > 0 { parts.append("\(L10n.text("Rest")) \(minutes(rest))") }
        let total = prep + cook + rest
        if total > 0 { parts.append("\(L10n.text("Total")) \(minutes(total))") }
        return parts.isEmpty ? L10n.text("No time set") : parts.joined(separator: " · ")
    }
}

enum RecipePersistence {
    private static let recipesFile = "recipes.json"
    private static let foodsFile = "custom-foods.json"
    private static let imageFolder = "recipe-images"

    struct Stamp: Equatable {
        var recipesModified: TimeInterval
        var recipesSize: Int
        var foodsModified: TimeInterval
        var foodsSize: Int
    }

    static func stamp() -> Stamp {
        Stamp(
            recipesModified: modified(recipesFile),
            recipesSize: size(recipesFile),
            foodsModified: modified(foodsFile),
            foodsSize: size(foodsFile)
        )
    }

    static func loadRecipes() -> [Recipe] {
        load([Recipe].self, fileName: recipesFile) ?? []
    }

    static func saveRecipes(_ recipes: [Recipe]) {
        save(Array(recipes.prefix(200)), fileName: recipesFile)
    }

    static func loadFoods() -> [CustomFood] {
        load([CustomFood].self, fileName: foodsFile) ?? []
    }

    static func saveFoods(_ foods: [CustomFood]) {
        save(Array(foods.prefix(400)), fileName: foodsFile)
    }

    static func imageURL(fileName: String) -> URL {
        containerURL().appending(path: imageFolder).appending(path: fileName)
    }

    static func writeImage(_ data: Data) -> String? {
        let name = "\(UUID().uuidString).jpg"
        let url = imageURL(fileName: name)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func deleteImage(fileName: String?) {
        guard let fileName, !fileName.isEmpty else { return }
        try? FileManager.default.removeItem(at: imageURL(fileName: fileName))
    }

    private static func modified(_ fileName: String) -> TimeInterval {
        let values = try? fileURL(fileName).resourceValues(forKeys: [.contentModificationDateKey])
        return values?.contentModificationDate?.timeIntervalSinceReferenceDate ?? 0
    }

    private static func size(_ fileName: String) -> Int {
        let values = try? fileURL(fileName).resourceValues(forKeys: [.fileSizeKey])
        return values?.fileSize ?? 0
    }

    private static func containerURL() -> URL {
        if let group = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: GymBroSharedConstants.appGroupID
        ) {
            return group
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static func fileURL(_ fileName: String) -> URL {
        containerURL().appending(path: fileName)
    }

    private static func load<T: Decodable>(_ type: T.Type, fileName: String) -> T? {
        guard let data = try? Data(contentsOf: fileURL(fileName)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func save<T: Encodable>(_ value: T, fileName: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: fileURL(fileName), options: [.atomic])
    }
}
