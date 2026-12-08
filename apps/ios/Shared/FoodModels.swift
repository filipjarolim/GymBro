import Foundation

enum MealSlot: String, Codable, CaseIterable, Sendable, Hashable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case snack

    var id: String { rawValue }

    var title: String {
        switch self {
        case .breakfast: L10n.text("Breakfast")
        case .lunch: L10n.text("Lunch")
        case .dinner: L10n.text("Dinner")
        case .snack: L10n.text("Snack")
        }
    }

    static func suggested(at date: Date = .now) -> MealSlot {
        switch Calendar.current.component(.hour, from: date) {
        case 5 ..< 11: .breakfast
        case 11 ..< 16: .lunch
        case 16 ..< 21: .dinner
        default: .snack
        }
    }

    var next: MealSlot {
        let all = Self.allCases
        let index = all.firstIndex(of: self) ?? 0
        return all[(index + 1) % all.count]
    }
}

struct FoodNutrients: Codable, Sendable, Hashable {
    var calories: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var saturatedFat: Double?
    var sugars: Double?
    var fiber: Double?
    var salt: Double?

    /// Uses labeled kcal when present, including a real zero. Estimates from macros only when the label is blank or zero while protein, carbs, or fat are set.
    var resolvedCaloriesPer100g: Double? {
        if let calories, calories > 0 { return calories }
        let estimate = (protein ?? 0) * 4 + (carbs ?? 0) * 4 + (fat ?? 0) * 9
        if estimate > 0 { return estimate }
        return calories == 0 ? 0 : nil
    }

    var caloriesAreEstimated: Bool {
        guard let calories else { return resolvedCaloriesPer100g != nil }
        return calories <= 0 && (resolvedCaloriesPer100g ?? 0) > 0
    }

    func scaled(toGrams grams: Double) -> FoodNutrients {
        multiplied(by: grams / 100)
    }

    func multiplied(by factor: Double) -> FoodNutrients {
        func scale(_ value: Double?) -> Double? { value.map { $0 * factor } }
        return FoodNutrients(
            calories: scale(calories),
            protein: scale(protein),
            carbs: scale(carbs),
            fat: scale(fat),
            saturatedFat: scale(saturatedFat),
            sugars: scale(sugars),
            fiber: scale(fiber),
            salt: scale(salt)
        )
    }

    func adding(_ other: FoodNutrients) -> FoodNutrients {
        func add(_ lhs: Double?, _ rhs: Double?) -> Double? {
            if lhs == nil, rhs == nil { return nil }
            return (lhs ?? 0) + (rhs ?? 0)
        }
        return FoodNutrients(
            calories: add(calories, other.calories),
            protein: add(protein, other.protein),
            carbs: add(carbs, other.carbs),
            fat: add(fat, other.fat),
            saturatedFat: add(saturatedFat, other.saturatedFat),
            sugars: add(sugars, other.sugars),
            fiber: add(fiber, other.fiber),
            salt: add(salt, other.salt)
        )
    }

    func fillingGaps(from other: FoodNutrients) -> FoodNutrients {
        FoodNutrients(
            calories: calories ?? other.calories,
            protein: protein ?? other.protein,
            carbs: carbs ?? other.carbs,
            fat: fat ?? other.fat,
            saturatedFat: saturatedFat ?? other.saturatedFat,
            sugars: sugars ?? other.sugars,
            fiber: fiber ?? other.fiber,
            salt: salt ?? other.salt
        )
    }
}

struct FoodDayTotals: Sendable, Hashable {
    var calories: Double = 0
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0
    var saturatedFat: Double = 0
    var sugars: Double = 0
    var fiber: Double = 0
    var salt: Double = 0

    static func summing(_ entries: [FoodLogEntry]) -> FoodDayTotals {
        entries.reduce(into: FoodDayTotals()) { totals, entry in
            totals.calories += entry.calories ?? 0
            totals.protein += entry.proteinG ?? 0
            totals.carbs += entry.carbsG ?? 0
            totals.fat += entry.fatG ?? 0
            totals.saturatedFat += entry.saturatedFatG ?? 0
            totals.sugars += entry.sugarsG ?? 0
            totals.fiber += entry.fiberG ?? 0
            totals.salt += entry.saltG ?? 0
        }
    }
}

struct FoodLogEntry: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var productCode: String
    var name: String
    var brands: String?
    var loggedAt: Date
    var grams: Double
    var meal: MealSlot
    var calories: Double?
    var proteinG: Double?
    var carbsG: Double?
    var fatG: Double?
    var saturatedFatG: Double?
    var sugarsG: Double?
    var fiberG: Double?
    var saltG: Double?

    enum CodingKeys: String, CodingKey {
        case id, productCode, name, brands, loggedAt, grams, meal
        case calories, proteinG, carbsG, fatG, saturatedFatG, sugarsG, fiberG, saltG
    }

    init(
        id: UUID = UUID(),
        productCode: String,
        name: String,
        brands: String? = nil,
        loggedAt: Date = .now,
        grams: Double = 100,
        meal: MealSlot = .snack,
        calories: Double? = nil,
        proteinG: Double? = nil,
        carbsG: Double? = nil,
        fatG: Double? = nil,
        saturatedFatG: Double? = nil,
        sugarsG: Double? = nil,
        fiberG: Double? = nil,
        saltG: Double? = nil
    ) {
        self.id = id
        self.productCode = productCode
        self.name = name
        self.brands = brands
        self.loggedAt = loggedAt
        self.grams = grams
        self.meal = meal
        self.calories = calories
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
        self.saturatedFatG = saturatedFatG
        self.sugarsG = sugarsG
        self.fiberG = fiberG
        self.saltG = saltG
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        productCode = try container.decode(String.self, forKey: .productCode)
        name = try container.decode(String.self, forKey: .name)
        brands = try container.decodeIfPresent(String.self, forKey: .brands)
        loggedAt = try container.decode(Date.self, forKey: .loggedAt)
        grams = try container.decode(Double.self, forKey: .grams)
        meal = try container.decodeIfPresent(MealSlot.self, forKey: .meal) ?? .snack
        calories = try container.decodeIfPresent(Double.self, forKey: .calories)
        proteinG = try container.decodeIfPresent(Double.self, forKey: .proteinG)
        carbsG = try container.decodeIfPresent(Double.self, forKey: .carbsG)
        fatG = try container.decodeIfPresent(Double.self, forKey: .fatG)
        saturatedFatG = try container.decodeIfPresent(Double.self, forKey: .saturatedFatG)
        sugarsG = try container.decodeIfPresent(Double.self, forKey: .sugarsG)
        fiberG = try container.decodeIfPresent(Double.self, forKey: .fiberG)
        saltG = try container.decodeIfPresent(Double.self, forKey: .saltG)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(productCode, forKey: .productCode)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(brands, forKey: .brands)
        try container.encode(loggedAt, forKey: .loggedAt)
        try container.encode(grams, forKey: .grams)
        try container.encode(meal, forKey: .meal)
        try container.encodeIfPresent(calories, forKey: .calories)
        try container.encodeIfPresent(proteinG, forKey: .proteinG)
        try container.encodeIfPresent(carbsG, forKey: .carbsG)
        try container.encodeIfPresent(fatG, forKey: .fatG)
        try container.encodeIfPresent(saturatedFatG, forKey: .saturatedFatG)
        try container.encodeIfPresent(sugarsG, forKey: .sugarsG)
        try container.encodeIfPresent(fiberG, forKey: .fiberG)
        try container.encodeIfPresent(saltG, forKey: .saltG)
    }
}

enum FoodPersistence {
    private static let logFileName = "food-log.json"
    private static let goalKey = "gymbro.food.calorieGoal"

    struct LogStamp: Equatable {
        var modified: TimeInterval
        var size: Int
    }

    static func logStamp() -> LogStamp {
        let values = try? fileURL(fileName: logFileName).resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        return LogStamp(
            modified: values?.contentModificationDate?.timeIntervalSinceReferenceDate ?? 0,
            size: values?.fileSize ?? 0
        )
    }

    static func loadLog() -> [FoodLogEntry] {
        load([FoodLogEntry].self, fileName: logFileName) ?? []
    }

    static func saveLog(_ entries: [FoodLogEntry]) {
        save(Array(entries.prefix(1000)), fileName: logFileName)
    }

    static func loadCalorieGoal() -> Double? {
        let value = UserDefaults.standard.double(forKey: goalKey)
        return value > 0 ? value : nil
    }

    static func saveCalorieGoal(_ goal: Double?) {
        if let goal, goal > 0 {
            UserDefaults.standard.set(goal, forKey: goalKey)
        } else {
            UserDefaults.standard.removeObject(forKey: goalKey)
        }
    }

    private static func containerURL() -> URL {
        if let group = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: GymBroSharedConstants.appGroupID
        ) {
            return group
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static func fileURL(fileName: String) -> URL {
        containerURL().appending(path: fileName)
    }

    private static func load<T: Decodable>(_ type: T.Type, fileName: String) -> T? {
        guard let data = try? Data(contentsOf: fileURL(fileName: fileName)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func save<T: Encodable>(_ value: T, fileName: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: fileURL(fileName: fileName), options: [.atomic])
    }
}
