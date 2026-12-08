import Foundation

enum FoodLogBuilder {
    static func entry(from product: FoodProduct, grams: Double, meal: MealSlot) -> FoodLogEntry {
        let scaled = product.per100g.scaled(toGrams: grams)
        return FoodLogEntry(
            productCode: product.id,
            name: product.name,
            brands: product.brand,
            grams: grams,
            meal: meal,
            calories: scaled.calories,
            proteinG: scaled.protein,
            carbsG: scaled.carbs,
            fatG: scaled.fat,
            saturatedFatG: scaled.saturatedFat,
            sugarsG: scaled.sugars,
            fiberG: scaled.fiber,
            saltG: scaled.salt
        )
    }

    static func entry(from recipe: Recipe, servings: Double, meal: MealSlot) -> FoodLogEntry {
        let nutrients = recipe.nutrients(servings: servings)
        return FoodLogEntry(
            productCode: recipe.id.uuidString,
            name: recipe.name,
            grams: recipe.grams(servings: servings),
            meal: meal,
            calories: nutrients.calories,
            proteinG: nutrients.protein,
            carbsG: nutrients.carbs,
            fatG: nutrients.fat,
            saturatedFatG: nutrients.saturatedFat,
            sugarsG: nutrients.sugars,
            fiberG: nutrients.fiber,
            saltG: nutrients.salt
        )
    }

    static func shareText(entries: [FoodLogEntry], goal: Double?, on day: Date) -> (title: String, summary: String) {
        let totals = FoodDayTotals.summing(entries)
        let dayLabel = day.formatted(date: .abbreviated, time: .omitted)
        var lines = ["\(format(totals.calories, digits: 0)) kcal"]
        if let goal {
            lines[0] += " of \(format(goal, digits: 0))"
        }
        lines.append(
            "Protein \(format(totals.protein, digits: 0)) g · Carbs \(format(totals.carbs, digits: 0)) g · Fat \(format(totals.fat, digits: 0)) g"
        )
        lines.append(
            "Fiber \(format(totals.fiber, digits: 1)) g · Sugars \(format(totals.sugars, digits: 1)) g · Sat. fat \(format(totals.saturatedFat, digits: 1)) g · Salt \(format(totals.salt, digits: 2)) g"
        )
        for meal in MealSlot.allCases {
            let items = entries.filter { $0.meal == meal }
            guard !items.isEmpty else { continue }
            let names = items.map { "\($0.name) \(Int($0.grams)) g" }.joined(separator: ", ")
            lines.append("\(meal.title): \(names)")
        }
        let summary = String(lines.joined(separator: "\n").prefix(2000))
        return ("Food · \(dayLabel)", summary)
    }

    static func dayKey(for date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 0
        let month = parts.month ?? 0
        let day = parts.day ?? 0
        return String(format: "food-%04d-%02d-%02d", year, month, day)
    }

    private static func format(_ value: Double, digits: Int) -> String {
        String(format: "%.\(digits)f", value)
    }
}
