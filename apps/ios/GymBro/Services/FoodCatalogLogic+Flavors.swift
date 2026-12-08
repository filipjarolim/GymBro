import Foundation

extension FoodCatalogLogic {
    static func rows(from products: [FoodProduct]) -> [FoodSearchRow] {
        var order: [String] = []
        var groups: [String: [FoodProduct]] = [:]
        for product in products {
            let key = flavorGroupKey(product)
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(product)
        }

        var rows: [FoodSearchRow] = []
        for key in order {
            let members = groups[key] ?? []
            let flavors = flavorOptions(members)
            if flavors.count > 1 {
                let representative = flavors.first { $0.name == "Original" || $0.name == "Unflavored" }?.product ?? flavors[0].product
                let title = representative.lineID == nil
                    ? (flavors.map(\.product).map(strippedName).max { $0.count < $1.count } ?? strippedName(representative))
                    : representative.name
                rows.append(FoodSearchRow(id: key, title: title, product: representative, flavors: flavors))
            } else {
                for product in members {
                    rows.append(FoodSearchRow(id: product.id, title: product.name, product: product, flavors: []))
                }
            }
        }
        return rows
    }

    static func flavorGroupKey(_ product: FoodProduct) -> String {
        if let lineID = product.lineID, !lineID.isEmpty { return lineID }
        let brand = fold(product.brand ?? "")
        let base = baseTokens(product)
        guard !brand.isEmpty, !base.isEmpty else { return product.id }
        return "\(brand)|\(base.joined(separator: " "))"
    }

    static func flavorOptions(_ products: [FoodProduct]) -> [FoodFlavorOption] {
        var best: [String: FoodProduct] = [:]
        for product in products {
            let label = flavorLabel(product) ?? "Original"
            if let current = best[label], quality(current) >= quality(product) { continue }
            best[label] = product
        }
        guard best.count > 1 else { return [] }
        return best.keys.sorted { lhs, rhs in
            let left = flavorOrder(lhs)
            let right = flavorOrder(rhs)
            if left != right { return left < right }
            return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
        }.compactMap { label in
            best[label].map { FoodFlavorOption(name: label, product: $0) }
        }
    }

    static func flavorOrder(_ name: String) -> Int {
        if name == "Original" { return 0 }
        if name == "Unflavored" { return 1 }
        return 2
    }

    static func flavorLabel(_ product: FoodProduct) -> String? {
        if let flavorName = product.flavorName, !flavorName.isEmpty { return flavorName }
        let name = fold(product.name)
        if name.contains("bez okusa") || name.contains("bez prichuti") || name.contains("unflavored") || name.contains("unflavoured") {
            return "Unflavored"
        }
        let words = tokens(name)
        for (label, aliases) in flavorWords {
            if aliases.contains(where: { words.contains($0) || name.contains($0) }) {
                return label
            }
        }
        return nil
    }

    static func baseTokens(_ product: FoodProduct) -> [String] {
        let nameWords = tokens(fold(product.name))
        let flavor = Set(flavorWords.values.flatMap { $0 } + ["okusa", "prichuti", "bez", "unflavored", "unflavoured"])
        let powder: Set<String> = ["powder", "flavour", "flavor", "flavored", "flavoured"]
        let withoutFlavor = nameWords.filter { !flavor.contains($0) && !powder.contains($0) }
        let withoutProtein = withoutFlavor.filter { $0 != "protein" }
        if withoutProtein.count >= 2 { return withoutProtein }
        if withoutFlavor.count >= 2 { return withoutFlavor }
        if withoutProtein.count == 1, fold(product.brand ?? "").contains(withoutProtein[0]) {
            return withoutProtein
        }
        if withoutProtein.count == 1, fold(product.brand ?? "").isEmpty {
            return withoutProtein
        }
        return []
    }

    static func strippedName(_ product: FoodProduct) -> String {
        var text = product.name
        if let brand = product.brand, !brand.isEmpty {
            text = text.replacingOccurrences(of: brand, with: " ", options: .caseInsensitive)
        }
        let folded = fold(text)
        let aliases = (flavorWords.values.flatMap { $0 } + ["bez okusa", "bez prichuti", "unflavored", "unflavoured"])
            .sorted { $0.count > $1.count }
        for alias in aliases where folded.contains(alias) {
            text = text.replacingOccurrences(of: alias, with: " ", options: [.caseInsensitive, .diacriticInsensitive])
        }
        let cleaned = text
            .replacingOccurrences(of: "[-–,|/]+", with: " ", options: .regularExpression)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.count >= 2 ? cleaned : product.name
    }

    static let flavorWords: [String: [String]] = [
        "Chocolate": ["chocolate", "choco", "cioccolato", "cokolada", "cokolada"],
        "Vanilla": ["vanilla", "vanilka", "vanila"],
        "Strawberry": ["strawberry", "jahoda"],
        "Pistachio": ["pistachio", "pistacie"],
        "Banana": ["banana", "banan"],
        "Caramel": ["caramel", "karamel"],
        "Peanut butter": ["peanut"],
        "Cookies": ["cookies", "cookie"],
        "Coconut": ["coconut", "kokos"],
        "Blueberry": ["blueberry", "boruvka"],
        "Raspberry": ["raspberry", "malina"],
        "Hazelnut": ["hazelnut"],
        "Mango": ["mango"],
        "Cinnamon": ["cinnamon", "skorice"],
    ]

    static func tokens(_ folded: String) -> [String] {
        folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 2 }
    }

    static let distractors: Set<String> = [
        "coffee", "creamer", "cocoa", "chocolate", "cokolada", "cake", "cookie", "biscuit",
        "chips", "candy", "sauce", "nugget", "nuggets", "pizza", "muffin", "smoothie",
        "tikka", "curry", "vanilka", "vanilla", "protein", "bar", "drink", "dessert", "dezert",
    ]

    /// Same food in English and in each shipped language. Used to search and to rank, not as nutrition data.
    struct FoodAlias {
        var phrases: [String: [String]]

        func canonical(languageCode: String) -> String? {
            phrases[languageCode]?.first ?? phrases["en"]?.first
        }

        var allPhrases: [String] {
            phrases.values.flatMap { $0 }
        }
    }

    static let foodAliases: [FoodAlias] = [
        FoodAlias(phrases: ["en": ["chicken breast"], "cs": ["kuřecí prsa", "kuřecí prso"]]),
        FoodAlias(phrases: ["en": ["chicken"], "cs": ["kuřecí", "kuře"]]),
        FoodAlias(phrases: ["en": ["rice protein"], "cs": ["rýžový protein"]]),
        FoodAlias(phrases: ["en": ["rice porridge"], "cs": ["rýžová kaše"]]),
        FoodAlias(phrases: ["en": ["rice", "white rice"], "cs": ["rýže"]]),
        FoodAlias(phrases: ["en": ["whey protein", "whey"], "cs": ["syrovátkový protein", "syrovátka"]]),
        FoodAlias(phrases: ["en": ["banana"], "cs": ["banán", "banány"]]),
        FoodAlias(phrases: ["en": ["oats", "oatmeal"], "cs": ["ovesné vločky", "oves"]]),
        FoodAlias(phrases: ["en": ["porridge"], "cs": ["kaše"]]),
        FoodAlias(phrases: ["en": ["cinnamon"], "cs": ["skořice"]]),
        FoodAlias(phrases: ["en": ["water"], "cs": ["voda"]]),
        FoodAlias(phrases: ["en": ["milk"], "cs": ["mléko"]]),
        FoodAlias(phrases: ["en": ["greek yogurt"], "cs": ["řecký jogurt"]]),
        FoodAlias(phrases: ["en": ["yogurt"], "cs": ["jogurt"]]),
        FoodAlias(phrases: ["en": ["egg", "eggs"], "cs": ["vejce"]]),
        FoodAlias(phrases: ["en": ["cottage cheese"], "cs": ["tvaroh"]]),
        FoodAlias(phrases: ["en": ["salmon"], "cs": ["losos"]]),
        FoodAlias(phrases: ["en": ["tuna"], "cs": ["tuňák"]]),
        FoodAlias(phrases: ["en": ["potato"], "cs": ["brambory", "brambora"]]),
        FoodAlias(phrases: ["en": ["pasta"], "cs": ["těstoviny"]]),
        FoodAlias(phrases: ["en": ["bread"], "cs": ["chléb"]]),
        FoodAlias(phrases: ["en": ["beef"], "cs": ["hovězí"]]),
        FoodAlias(phrases: ["en": ["pork"], "cs": ["vepřové"]]),
        FoodAlias(phrases: ["en": ["apple"], "cs": ["jablko"]]),
        FoodAlias(phrases: ["en": ["broccoli"], "cs": ["brokolice"]]),
        FoodAlias(phrases: ["en": ["peanut butter"], "cs": ["arašídové máslo"]]),
        FoodAlias(phrases: ["en": ["olive oil"], "cs": ["olivový olej"]]),
        FoodAlias(phrases: ["en": ["butter"], "cs": ["máslo"]]),
        FoodAlias(phrases: ["en": ["cheese"], "cs": ["sýr"]]),
        FoodAlias(phrases: ["en": ["ham"], "cs": ["šunka"]]),
        FoodAlias(phrases: ["en": ["turkey"], "cs": ["krůtí"]]),
        FoodAlias(phrases: ["en": ["cucumber"], "cs": ["okurka"]]),
        FoodAlias(phrases: ["en": ["tomato"], "cs": ["rajče"]]),
        FoodAlias(phrases: ["en": ["strawberry"], "cs": ["jahoda"]]),
        FoodAlias(phrases: ["en": ["honey"], "cs": ["med"]]),
        FoodAlias(phrases: ["en": ["sugar"], "cs": ["cukr"]]),
        FoodAlias(phrases: ["en": ["flour"], "cs": ["mouka"]]),
        FoodAlias(phrases: ["en": ["skyr"], "cs": ["skyr"]]),
        FoodAlias(phrases: ["en": ["creatine"], "cs": ["kreatin", "creatin"]]),
    ]

    static var foodAliasGroups: [[String]] {
        foodAliases.map(\.allPhrases)
    }

    static func aliasMatch(_ words: [String], from index: Int, languageCode: String) -> (length: Int, phrase: String)? {
        let maxLength = min(3, words.count - index)
        guard maxLength >= 1 else { return nil }
        for length in stride(from: maxLength, through: 1, by: -1) {
            let slice = Array(words[index ..< (index + length)])
            for alias in foodAliases {
                let forms = alias.allPhrases.map { tokens(fold($0)) }
                guard forms.contains(slice), let phrase = alias.canonical(languageCode: languageCode) else { continue }
                return (length, phrase)
            }
        }
        return nil
    }

    static func normalizedText(_ raw: String) -> String {
        var text = raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        text = text.lowercased()
        if let regex = try? NSRegularExpression(
            pattern: #"\d+(?:[.,]\d+)?\s*(?:kg|mg|ml|cl|oz|lbs|lb|g|l)\b"#,
            options: [.caseInsensitive]
        ) {
            let range = NSRange(text.startIndex..., in: text)
            text = regex.stringByReplacingMatches(in: text, range: range, withTemplate: " ")
        }
        text = text.replacingOccurrences(of: #"[^a-z0-9]+"#, with: " ", options: .regularExpression)
        return text.split(separator: " ").joined(separator: " ")
    }

    static func identityKey(name: String, brand: String?) -> String {
        "\(normalizedText(name))|\(normalizedText(brand ?? ""))"
    }

    static func quality(_ product: FoodProduct) -> Int {
        var score = 0
        let nutrients = product.per100g
        if nutrients.calories != nil { score += 4 }
        if nutrients.protein != nil { score += 2 }
        if nutrients.carbs != nil { score += 2 }
        if nutrients.fat != nil { score += 2 }
        if nutrients.fiber != nil { score += 1 }
        if nutrients.sugars != nil { score += 1 }
        if nutrients.saturatedFat != nil { score += 1 }
        if nutrients.salt != nil { score += 1 }
        if product.imageURL != nil { score += 3 }
        if product.servingGrams != nil { score += 1 }
        if product.nutriScore != nil { score += 1 }
        if product.dataType == "Foundation" { score += 2 }
        return score
    }

    static func macrosCompatible(_ lhs: FoodProduct, _ rhs: FoodProduct) -> Bool {
        guard
            let left = lhs.per100g.resolvedCaloriesPer100g,
            let right = rhs.per100g.resolvedCaloriesPer100g
        else { return true }
        let delta = abs(left - right)
        let scale = max(left, right, 1)
        return delta / scale <= 0.3
    }
}
