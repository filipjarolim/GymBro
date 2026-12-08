import Foundation

/// A common food with per-100 g numbers. Small enough to ship in the app, accurate enough to correct the on-device model.
struct FoodStaple: Sendable, Identifiable {
    var id: String
    var name: String
    var aliases: [String]
    var typicalGrams: Double
    /// Grams of one countable piece, such as one egg or one scoop. Nil when the food is only measured in grams.
    var pieceGrams: Double?
    var suggestible: Bool
    var per100: FoodNutrients
}

struct SuggestedFood: Sendable, Identifiable {
    var id: String
    var name: String
    var grams: Double
    var why: String
    var nutrients: FoodNutrients
    var meal: String

    var logItem: SmartFoodItem {
        SmartFoodItem(
            name: name,
            grams: grams,
            calories: nutrients.calories ?? 0,
            protein: nutrients.protein ?? 0,
            carbs: nutrients.carbs ?? 0,
            fat: nutrients.fat ?? 0,
            fiber: nutrients.fiber ?? 0,
            meal: meal
        )
    }
}

struct FoodSuggestions: Sendable {
    var foods: [SuggestedFood]
    var note: String
}

/// Calorie goal plus a protein target implies a carb and fat split. Protein stays the athlete's target.
struct FoodMacroBudget: Equatable, Sendable {
    var calories: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?

    static func make(calorieGoal: Double?, proteinTarget: Double?) -> FoodMacroBudget {
        guard let calorieGoal, calorieGoal > 0, let proteinTarget, proteinTarget > 0 else {
            return FoodMacroBudget(calories: calorieGoal, protein: proteinTarget, carbs: nil, fat: nil)
        }
        let proteinKcal = min(proteinTarget * 4, calorieGoal * 0.5)
        let fatKcal = calorieGoal * 0.28
        let carbKcal = max(0, calorieGoal - proteinKcal - fatKcal)
        return FoodMacroBudget(
            calories: calorieGoal,
            protein: proteinKcal / 4,
            carbs: carbKcal / 4,
            fat: fatKcal / 9
        )
    }
}

enum FoodStaples {
    static let all: [FoodStaple] = [
        food("chicken-breast", "chicken breast", 150, 165, 31, 0, 3.6, aliases: ["chicken breast", "chicken", "kuřecí prsa", "kureci prsa", "kuřecího", "kureciho", "kureci", "prsa"]),
        food("chicken-thigh", "chicken thigh", 150, 179, 25, 0, 8.5, aliases: ["chicken thigh", "kuřecí stehno", "kureci stehno", "stehno"]),
        food("turkey", "turkey breast", 150, 135, 30, 0, 1, aliases: ["turkey breast", "turkey", "krůtí", "kruti"]),
        food("beef", "beef", 150, 187, 29, 0, 7.5, aliases: ["beef", "steak", "hovězí", "hovezi"]),
        food("pork", "pork loin", 150, 143, 27, 0, 3.5, aliases: ["pork loin", "pork", "vepřová", "veprova"]),
        food("salmon", "salmon", 150, 208, 20, 0, 13, aliases: ["salmon", "losos"]),
        food("tuna", "tuna", 120, 116, 26, 0, 0.8, aliases: ["tuna", "tuňák", "tunak"]),
        food("cod", "cod", 150, 105, 23, 0, 0.9, aliases: ["cod", "white fish", "treska"]),
        food("shrimp", "shrimp", 120, 99, 24, 0.2, 0.3, aliases: ["shrimp", "prawn", "krevety"]),
        food("egg", "egg", 100, 143, 13, 0.7, 9.5, piece: 50, aliases: ["egg", "eggs", "vejce", "vajíčko", "vajicko", "vajec", "vajíčka", "vajicka"]),
        food("egg-white", "egg white", 120, 52, 11, 0.7, 0.2, piece: 33, aliases: ["egg white", "egg whites", "bílek", "bilek"]),
        food("greek-yogurt", "greek yogurt", 200, 59, 10, 3.6, 0.4, aliases: ["greek yogurt", "greek yoghurt", "yogurt", "yoghurt", "řecký jogurt", "recky jogurt"]),
        food("skyr", "skyr", 200, 63, 11, 4, 0.2, aliases: ["skyr"]),
        food("cottage", "cottage cheese", 200, 90, 12, 4, 2.5, aliases: ["cottage cheese", "cottage"]),
        food("tvaroh", "tvaroh", 200, 73, 12, 4, 0.2, aliases: ["tvaroh", "quark"]),
        food("milk", "milk", 250, 47, 3.4, 4.9, 1.5, aliases: ["milk", "mléko", "mleko"]),
        food("cheddar", "cheddar", 30, 403, 25, 1.3, 33, aliases: ["cheddar"]),
        food("eidam", "eidam", 30, 330, 27, 0, 24, aliases: ["eidam"]),
        food("mozzarella", "mozzarella", 60, 280, 28, 3, 17, aliases: ["mozzarella"]),
        food("cream-cheese", "cream cheese", 30, 342, 6, 4, 34, aliases: ["cream cheese", "lučina", "lucina"]),
        food("whey", "whey", 30, 400, 80, 6, 7, piece: 30, aliases: ["whey", "protein powder", "protein shake", "syrovátka", "syrovatka"]),
        food("protein-bar", "protein bar", 60, 400, 33, 35, 14, fiber: 4, piece: 60, aliases: ["protein bar", "proteinová tyčinka", "proteinova tycinka"]),
        food("oats", "oats", 60, 379, 13, 67, 7, fiber: 10, aliases: ["oats", "oatmeal", "oat", "ovesné vločky", "ovesne vlocky"]),
        food("rice", "rice", 180, 130, 2.7, 28, 0.3, aliases: ["rice", "white rice", "rýže", "ryze", "rýži", "ryzi", "rýží"]),
        food("rice-cake", "rice cake", 20, 387, 8, 81, 2.8, fiber: 4, piece: 9, aliases: ["rice cake", "rice cakes", "rýžový chlebíček", "ryzovy chlebicek"]),
        food("pasta", "pasta", 180, 131, 5, 25, 1.1, aliases: ["pasta", "spaghetti", "těstoviny", "testoviny", "špagety", "spagety"]),
        food("potato", "potato", 200, 87, 2, 20, 0.1, fiber: 1.8, aliases: ["potato", "potatoes", "brambory", "brambora", "brambor"]),
        food("sweet-potato", "sweet potato", 200, 90, 2, 21, 0.2, fiber: 3, aliases: ["sweet potato", "batát", "batat"]),
        food("bread", "bread", 60, 265, 9, 49, 3.2, fiber: 2.7, piece: 30, aliases: ["bread", "toast", "chléb", "chleb", "chleba"]),
        food("roll", "roll", 50, 297, 9, 56, 3.5, piece: 50, aliases: ["rohlík", "rohlik", "bread roll"]),
        food("banana", "banana", 120, 89, 1.1, 23, 0.3, fiber: 2.6, piece: 120, aliases: ["banana", "banán", "banan"]),
        food("apple", "apple", 180, 52, 0.3, 14, 0.2, fiber: 2.4, piece: 180, aliases: ["apple", "jablko"]),
        food("orange", "orange", 150, 47, 0.9, 12, 0.1, fiber: 2.4, piece: 150, aliases: ["orange", "pomeranč", "pomeranc"]),
        food("broccoli", "broccoli", 150, 34, 2.8, 7, 0.4, fiber: 2.6, aliases: ["broccoli", "brokolice"]),
        food("tomato", "tomato", 100, 18, 0.9, 3.9, 0.2, aliases: ["tomato", "rajče", "rajce"]),
        food("avocado", "avocado", 80, 160, 2, 8.5, 15, fiber: 6.7, aliases: ["avocado", "avokádo", "avokado"]),
        food("almonds", "almonds", 30, 579, 21, 22, 50, fiber: 12, aliases: ["almonds", "almond", "mandle"]),
        food("peanut-butter", "peanut butter", 20, 588, 25, 20, 50, fiber: 6, aliases: ["peanut butter", "arašídové máslo", "arasidove maslo"]),
        food("tofu", "tofu", 150, 76, 8, 1.9, 4.8, aliases: ["tofu"]),
        food("lentils", "lentils", 180, 116, 9, 20, 0.4, fiber: 8, aliases: ["lentils", "lentil", "čočka", "cocka"]),
        food("beans", "beans", 180, 127, 8.7, 23, 0.5, fiber: 6.4, aliases: ["beans", "fazole"]),
        food("quinoa", "quinoa", 180, 120, 4.4, 21, 1.9, fiber: 2.8, aliases: ["quinoa"]),
        food("granola", "granola", 50, 471, 10, 64, 20, fiber: 8, aliases: ["granola"]),
        food("muesli", "muesli", 50, 367, 9, 66, 6, fiber: 8, aliases: ["muesli", "müsli", "musli"]),
        food("ham", "ham", 60, 115, 18, 1.5, 4, aliases: ["ham", "šunka", "sunka"]),
        food("olive-oil", "olive oil", 10, 884, 0, 0, 100, suggest: false, aliases: ["olive oil", "olivový olej", "olivovy olej"]),
        food("butter", "butter", 10, 717, 0.9, 0.1, 81, suggest: false, aliases: ["butter", "máslo", "maslo"]),
        food("honey", "honey", 15, 304, 0.3, 82, 0, suggest: false, aliases: ["honey", "med"]),
        food("bacon", "bacon", 30, 450, 30, 1, 37, suggest: false, aliases: ["bacon", "slanina"]),
        food("dark-chocolate", "dark chocolate", 20, 598, 8, 46, 43, fiber: 11, suggest: false, aliases: ["dark chocolate", "hořká čokoláda", "horka cokolada"]),
        food("milk-chocolate", "milk chocolate", 20, 535, 8, 59, 30, suggest: false, aliases: ["milk chocolate", "mléčná čokoláda", "mlecna cokolada"]),
    ]

    static var namesForPrompt: String {
        all.map(\.name).joined(separator: ", ")
    }

    static func staple(id: String) -> FoodStaple? {
        byID[id]
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ"))
            .lowercased()
    }

    /// Longest alias wins, so "rice cakes" does not become rice and "egg white" does not become a whole egg.
    /// Two different foods in one phrase match nothing, so a plate is split instead of assigned to whichever alias sorts first.
    static func match(_ raw: String) -> FoodStaple? {
        let key = loose(fold(raw))
        guard key.count >= 2 else { return nil }
        if isCombined(key) { return nil }
        let hits = index.filter { alias in
            alias.folded.count >= 3 && containsPhrase(key, alias.folded)
        }
        guard let best = hits.first else { return nil }
        let outsiders = hits.filter { $0.staple.id != best.staple.id }
        if outsiders.isEmpty { return best.staple }
        let covered = outsiders.allSatisfy { best.folded.contains($0.folded) }
        return covered ? best.staple : nil
    }

    static func portion(_ staple: FoodStaple, grams: Double) -> FoodNutrients {
        staple.per100.scaled(toGrams: min(max(grams, 1), 2000))
    }

    /// Splits "200 g chicken and 150 g rice" into separate lines. A single food is returned unchanged.
    /// Calories copied onto every line are shared out by weight, so an unknown plate is not logged twice.
    static func expand(_ item: SmartFoodItem) -> [SmartFoodItem] {
        let parts = split(item.name)
        guard parts.count > 1 else { return [item] }
        let own = parts.map { part -> Double? in
            if let stated = statedGrams(in: part) { return stated }
            if let count = leadingCount(in: part),
               let piece = match(displayName(part))?.pieceGrams {
                return count * piece
            }
            return nil
        }
        let modelGrams = finite(item.grams)
        let gramsList: [Double]
        if own.allSatisfy({ $0 != nil }) {
            gramsList = own.map { $0 ?? modelGrams }
        } else {
            let typicals = parts.map { match(displayName($0))?.typicalGrams ?? max(modelGrams, 1) / Double(parts.count) }
            let sum = typicals.reduce(0, +)
            let modelLooksLikeATotal = own.allSatisfy { $0 == nil } && sum > 0 && modelGrams >= sum * 0.5 && modelGrams <= sum * 1.5
            gramsList = parts.enumerated().map { index, part in
                if let stated = own[index] { return stated }
                if modelLooksLikeATotal, sum > 0 { return typicals[index] / sum * modelGrams }
                if let typical = match(displayName(part))?.typicalGrams { return typical }
                return max(modelGrams / Double(parts.count), 1)
            }
        }
        let total = gramsList.reduce(0, +)
        return zip(parts, gramsList).map { part, grams in
            let share = total > 0 ? grams / total : 1 / Double(parts.count)
            return SmartFoodItem(
                name: part,
                grams: grams,
                calories: finite(item.calories) * share,
                protein: finite(item.protein) * share,
                carbs: finite(item.carbs) * share,
                fat: finite(item.fat) * share,
                fiber: finite(item.fiber) * share,
                meal: item.meal
            )
        }
    }

    /// Uses the local table when the name is one known food. Otherwise forces the guess into a physically possible portion.
    static func resolve(_ item: SmartFoodItem) -> SmartFoodItem {
        let original = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleaned = displayName(original)
        let name = cleaned.isEmpty ? original : cleaned
        let grams = chosenGrams(original: original, cleaned: name, modelGrams: item.grams)
        guard let staple = match(name) else {
            return reconcile(name: name, grams: grams, item: item)
        }
        let scaled = portion(staple, grams: grams)
        return SmartFoodItem(
            name: name,
            grams: grams,
            calories: scaled.calories ?? 0,
            protein: scaled.protein ?? 0,
            carbs: scaled.carbs ?? 0,
            fat: scaled.fat ?? 0,
            fiber: scaled.fiber ?? 0,
            meal: item.meal
        )
    }

    static func matchesTable(name: String, grams: Double, calories: Double) -> Bool {
        guard let staple = match(name) else { return false }
        let expected = portion(staple, grams: grams).calories ?? -1
        guard expected >= 0 else { return false }
        return abs(expected - calories) <= max(12, expected * 0.08)
    }

    /// Table-only meals. The three together stay inside the calories that are left, and a protein gap is paired with a carb instead of three copies of the densest powder.
    static func ideas(remainingCalories: Double?, remainingProtein: Double?, avoiding: String, meal: String) -> [SuggestedFood] {
        let avoid = fold(avoiding)
        let over = (remainingCalories ?? 1) < 0
        let cap = over ? 180.0 : (remainingCalories ?? 550)
        if !over, cap < 40 { return [] }
        let wantProtein = (remainingProtein ?? 25) > 12
        let pool = all.filter(\.suggestible).filter { !eaten($0, avoid: avoid) }
        var budget = cap
        var picked: [(FoodStaple, Double)] = []
        func take(_ role: MacroRole?) {
            guard picked.count < 3, budget >= 25 else { return }
            let used = Set(picked.map(\.0.id))
            let choice = pool
                .filter { staple in
                    guard !used.contains(staple.id) else { return false }
                    guard let role else { return true }
                    return roleOf(staple) == role
                }
                .compactMap { staple -> (FoodStaple, Double, Double)? in
                    guard let grams = grams(thatFit: staple, cap: budget) else { return nil }
                    return (staple, grams, score(staple, grams: grams, meal: meal, wantProtein: wantProtein))
                }
                .max { $0.2 < $1.2 }
            guard let choice else { return }
            picked.append((choice.0, choice.1))
            budget -= portion(choice.0, grams: choice.1).calories ?? 0
        }
        if wantProtein {
            take(.protein)
            take(.carb)
        } else {
            take(.carb)
            take(.protein)
        }
        take(nil)
        if picked.count < 3 { take(nil) }
        return picked.enumerated().map { index, pair in
            let nutrients = portion(pair.0, grams: pair.1)
            let why = over
                ? L10n.text("Small extra. You are already over the calorie goal.")
                : (wantProtein
                    ? L10n.text("High protein for what's left")
                    : L10n.text("Fits the calories that are left"))
            return SuggestedFood(
                id: "\(pair.0.id)#\(index)",
                name: pair.0.name,
                grams: pair.1,
                why: why,
                nutrients: nutrients,
                meal: meal
            )
        }
    }

    /// Keeps model ideas that are real foods, not duplicates, and that still fit the calories left once they are grounded.
    static func accepted(_ foods: [SuggestedFood], remainingCalories: Double?, avoiding: String) -> [SuggestedFood] {
        let avoid = fold(avoiding)
        let over = (remainingCalories ?? 1) < 0
        var budget = over ? 180.0 : (remainingCalories ?? 550)
        var seen: Set<String> = []
        var kept: [SuggestedFood] = []
        for food in foods {
            guard kept.count < 3 else { break }
            let identity = match(food.name)?.id ?? fold(food.name)
            guard !identity.isEmpty, seen.insert(identity).inserted else { continue }
            if let staple = match(food.name) {
                if !staple.suggestible || eaten(staple, avoid: avoid) { continue }
            }
            let kcal = food.nutrients.calories ?? 0
            guard kcal.isFinite, kcal >= 25, kcal <= budget + 10 else { continue }
            kept.append(food)
            budget -= kcal
        }
        return kept
    }

    private static let byID: [String: FoodStaple] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private static let index: [(staple: FoodStaple, folded: String)] = {
        all.flatMap { staple in
            staple.aliases.map { (staple, loose(fold($0))) }
        }
        .sorted { $0.folded.count > $1.folded.count }
    }()

    private static func food(
        _ id: String,
        _ name: String,
        _ typicalGrams: Double,
        _ kcal: Double,
        _ protein: Double,
        _ carbs: Double,
        _ fat: Double,
        fiber: Double = 0,
        suggest: Bool = true,
        piece: Double? = nil,
        aliases: [String]
    ) -> FoodStaple {
        FoodStaple(
            id: id,
            name: name,
            aliases: [name] + aliases,
            typicalGrams: typicalGrams,
            pieceGrams: piece,
            suggestible: suggest,
            per100: FoodNutrients(calories: kcal, protein: protein, carbs: carbs, fat: fat, fiber: fiber)
        )
    }

    private static func gramsClamp(_ value: Double) -> Double {
        guard value.isFinite else { return 1 }
        return min(max(value, 1), 2000)
    }

    private static func finite(_ value: Double) -> Double {
        value.isFinite ? value : 0
    }

    private static let numberWords: [String: Double] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
        "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "jeden": 1, "jedna": 1, "jedno": 1,
        "dva": 2, "dve": 2, "par": 2,
        "tri": 3, "ctyri": 4, "pet": 5, "sest": 6, "sedm": 7,
        "osm": 8, "devet": 9, "deset": 10,
    ]

    private static let unitWords: Set<String> = [
        "g", "gr", "gram", "grams", "gramme", "grammes", "gramu", "gramy", "gramum",
        "kg", "kilo", "kilogram", "kilograms", "kilogramu",
        "ml", "milliliter", "milliliters", "millilitre", "millilitres",
        "mililitr", "mililitru", "mililitry",
    ]

    private enum MacroRole {
        case protein
        case carb
        case mixed
    }

    private static func roleOf(_ staple: FoodStaple) -> MacroRole {
        let protein = staple.per100.protein ?? 0
        let carbs = staple.per100.carbs ?? 0
        if protein >= 10, carbs < 12 { return .protein }
        if carbs >= 15, protein < 12 { return .carb }
        return .mixed
    }

    private static func grams(thatFit staple: FoodStaple, cap: Double) -> Double? {
        let per100 = staple.per100.calories ?? 0
        guard per100 > 0, cap >= 25 else { return nil }
        let maxGrams = (cap + 10) / per100 * 100
        let grams = min(staple.typicalGrams, maxGrams)
        let floor = min(15, staple.typicalGrams)
        guard grams + 0.01 >= floor else { return nil }
        let kcal = per100 * grams / 100
        guard kcal <= cap + 10, kcal >= 25 else { return nil }
        return grams
    }

    private static func score(_ staple: FoodStaple, grams: Double, meal: String, wantProtein: Bool) -> Double {
        let nutrients = portion(staple, grams: grams)
        let kcal = max(nutrients.calories ?? 1, 1)
        var value = wantProtein ? (nutrients.protein ?? 0) / kcal * 100 : (nutrients.carbs ?? 0)
        if prefers(staple.id, meal: meal) { value *= 1.4 }
        if meal == "dinner", staple.id == "whey" || staple.id == "protein-bar" { value *= 0.35 }
        return value
    }

    private static func prefers(_ id: String, meal: String) -> Bool {
        switch meal {
        case "breakfast":
            ["egg", "egg-white", "oats", "greek-yogurt", "skyr", "tvaroh", "cottage", "whey", "banana", "bread", "roll", "muesli", "granola"].contains(id)
        case "dinner":
            ["chicken-breast", "chicken-thigh", "turkey", "beef", "pork", "salmon", "tuna", "cod", "shrimp", "rice", "pasta", "potato", "sweet-potato", "broccoli"].contains(id)
        case "snack":
            ["whey", "protein-bar", "greek-yogurt", "skyr", "cottage", "tvaroh", "apple", "banana", "rice-cake", "ham"].contains(id)
        default:
            ["chicken-breast", "rice", "tuna", "potato", "greek-yogurt", "bread", "beef"].contains(id)
        }
    }

    private static func replacing(_ item: SmartFoodItem, name: String, grams: Double) -> SmartFoodItem {
        SmartFoodItem(
            name: name,
            grams: grams,
            calories: item.calories,
            protein: item.protein,
            carbs: item.carbs,
            fat: item.fat,
            fiber: item.fiber,
            meal: item.meal
        )
    }

    private static func chosenGrams(original: String, cleaned: String, modelGrams: Double) -> Double {
        if let stated = statedGrams(in: original) { return gramsClamp(stated) }
        if let count = leadingCount(in: original), let piece = match(cleaned)?.pieceGrams {
            let counted = count * piece
            let model = finite(modelGrams)
            if model < 15 || abs(model - count) < 0.01 {
                return gramsClamp(counted)
            }
            let pieceWindow = max(8, piece * 0.2)
            if count > 1, abs(model - piece) <= pieceWindow, abs(model - counted) > abs(model - piece) {
                return gramsClamp(counted)
            }
        }
        return gramsClamp(max(finite(modelGrams), 1))
    }

    static func statedGrams(in text: String) -> Double? {
        let characters = Array(fold(text))
        var index = 0
        while index < characters.count {
            guard characters[index].isNumber else {
                index += 1
                continue
            }
            let start = index
            var separators = 0
            while index < characters.count {
                let character = characters[index]
                if character.isNumber {
                    index += 1
                } else if (character == "." || character == ","), separators == 0,
                          index + 1 < characters.count, characters[index + 1].isNumber {
                    separators += 1
                    index += 1
                } else {
                    break
                }
            }
            var unit = index
            while unit < characters.count, characters[unit] == " " { unit += 1 }
            let boundary = start == 0 || (!characters[start - 1].isLetter && !characters[start - 1].isNumber)
            if boundary, let parsedUnit = readUnit(characters, unit),
               let number = Double(String(characters[start..<index]).replacingOccurrences(of: ",", with: ".")),
               number > 0 {
                return parsedUnit == "kg" ? number * 1000 : number
            }
        }
        return nil
    }

    private static func readUnit(_ characters: [Character], _ index: Int) -> String? {
        guard index < characters.count, characters[index].isLetter else { return nil }
        var end = index
        while end < characters.count, characters[end].isLetter { end += 1 }
        guard unitBoundary(characters, end) else { return nil }
        let word = String(characters[index..<end])
        if ["kg", "kilo", "kilogram", "kilograms", "kilogramu"].contains(word) { return "kg" }
        if unitWords.contains(word) { return "g" }
        return nil
    }

    private static func unitBoundary(_ characters: [Character], _ index: Int) -> Bool {
        index >= characters.count || (!characters[index].isLetter && !characters[index].isNumber)
    }

    private static func leadingCount(in text: String) -> Double? {
        let tokens = loose(fold(text)).split(separator: " ")
        guard let first = tokens.first, tokens.count > 1 else { return nil }
        if first.allSatisfy(\.isNumber) { return Double(first) }
        return numberWords[String(first)]
    }

    static func displayName(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let amount = #"\d+(?:[.,]\d+)?\s*(?:kilograms?|kilogramů|kilogramu|kilo|kg|grammes?|grams?|gramů|gramy|gramu|milliliters?|millilitres?|mililitry|mililitrů|mililitru|ml|gr|g)\b"#
        while let range = text.range(of: amount, options: [.regularExpression, .caseInsensitive]) {
            text.removeSubrange(range)
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let counted = #"^(?:one|two|three|four|five|six|seven|eight|nine|ten|jeden|jedna|jedno|dva|dvě|tři|čtyři|pět|šest|sedm|osm|devět|deset|pár)\s+"#
        if let range = text.range(of: counted, options: [.regularExpression, .caseInsensitive]) {
            text.removeSubrange(range)
        }
        if let range = text.range(of: #"^\d+\s+"#, options: .regularExpression) {
            text.removeSubrange(range)
        }
        if text.lowercased().hasPrefix("of ") {
            text.removeFirst(3)
        }
        return text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func split(_ raw: String) -> [String] {
        let source = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else { return [] }
        let folded = fold(source)
        guard folded.count == source.count else { return [source] }
        let separators = [" and ", " with ", " a ", " s ", ",", " & ", " + ", "+"]
        for separator in separators {
            guard let range = firstSeparator(in: folded, separator: separator) else { continue }
            let start = source.index(source.startIndex, offsetBy: folded.distance(from: folded.startIndex, to: range.lowerBound))
            let end = source.index(start, offsetBy: separator.count)
            let left = source[..<start].trimmingCharacters(in: .whitespacesAndNewlines)
            let right = source[end...].trimmingCharacters(in: .whitespacesAndNewlines)
            let parts = (split(String(left)) + split(String(right))).filter { $0.count >= 2 }
            return parts.count > 1 ? parts : [source]
        }
        return [source]
    }

    private static func firstSeparator(in folded: String, separator: String) -> Range<String.Index>? {
        var search = folded.startIndex
        while let range = folded.range(of: separator, range: search..<folded.endIndex) {
            if separator == ",", isDecimalComma(folded, at: range.lowerBound) {
                search = range.upperBound
                continue
            }
            return range
        }
        return nil
    }

    private static func isDecimalComma(_ text: String, at index: String.Index) -> Bool {
        guard index > text.startIndex else { return false }
        let before = text.index(before: index)
        guard text[before].isNumber else { return false }
        let after = text.index(after: index)
        guard after < text.endIndex else { return false }
        return text[after].isNumber
    }

    private static func reconcile(name: String, grams: Double, item: SmartFoodItem) -> SmartFoodItem {
        let grams = gramsClamp(grams)
        var protein = max(finite(item.protein), 0)
        var carbs = max(finite(item.carbs), 0)
        var fat = max(finite(item.fat), 0)
        var fiber = max(finite(item.fiber), 0)
        let mass = protein + carbs + fat
        if mass > grams * 1.05, mass > 0 {
            let scale = grams / mass
            protein *= scale
            carbs *= scale
            fat *= scale
        }
        if fiber > carbs { fiber = carbs }
        let atwater = protein * 4 + carbs * 4 + fat * 9
        var calories = max(finite(item.calories), 0)
        if atwater > 0, calories == 0 || abs(calories - atwater) > max(25, atwater * 0.35) {
            calories = atwater
        }
        return SmartFoodItem(
            name: name,
            grams: grams,
            calories: min(calories, 4000),
            protein: min(protein, 300),
            carbs: min(carbs, 500),
            fat: min(fat, 300),
            fiber: min(fiber, 80),
            meal: item.meal
        )
    }

    private static func eaten(_ staple: FoodStaple, avoid: String) -> Bool {
        guard !avoid.isEmpty else { return false }
        let name = fold(staple.name)
        if name.count >= 3, avoid.contains(name) { return true }
        return staple.aliases.contains { alias in
            let key = fold(alias)
            return key.count >= 5 && avoid.contains(key)
        }
    }

    private static func isCombined(_ key: String) -> Bool {
        key.contains(" and ") || key.contains(" with ") || key.contains(" a ") || key.contains(" s ") || key.contains(" & ") || key.contains(" + ")
    }

    private static func containsPhrase(_ haystack: String, _ needle: String) -> Bool {
        if haystack == needle { return true }
        return " \(haystack) ".contains(" \(needle) ")
    }

    private static func loose(_ text: String) -> String {
        text.split { !$0.isLetter && !$0.isNumber }.map { token in
            var word = String(token)
            if word.hasSuffix("oes"), word.count > 4 {
                word.removeLast(2)
            } else if word.hasSuffix("ies"), word.count > 4 {
                word.removeLast(3)
                word.append("y")
            } else if word.hasSuffix("s"), !word.hasSuffix("ss"), word.count > 3 {
                word.removeLast()
            }
            return word
        }.joined(separator: " ")
    }
}
