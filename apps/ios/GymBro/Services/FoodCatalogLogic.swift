import Foundation

struct FoodFlavorOption: Identifiable, Hashable {
    var name: String
    var product: FoodProduct
    var id: String { product.id }
}

struct FoodSearchRow: Identifiable, Hashable {
    var id: String
    var title: String
    var product: FoodProduct
    var flavors: [FoodFlavorOption]
}

enum FoodCatalogLogic {
    /// Queries for the catalogs. English is always included. The active language is added when it is not English.
    static func searchPhrases(for query: String, languageCode: String = AppLanguageController.resolvedCode) -> [String] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        let catalog = catalogPhrase(for: trimmed)
        var phrases: [String] = []
        func add(_ phrase: String) {
            let cleaned = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
            guard cleaned.count >= 2, phrases.count < 4 else { return }
            guard !phrases.contains(where: { fold($0) == fold(cleaned) }) else { return }
            phrases.append(cleaned)
        }
        add(catalog)
        add(trimmed)
        add(translatedPhrase(catalog, languageCode: "en"))
        if languageCode != "en" {
            add(translatedPhrase(catalog, languageCode: languageCode))
        }
        return phrases
    }

    /// Rewrites known food words into `languageCode`, leaving brand and unknown words as typed.
    static func translatedPhrase(_ query: String, languageCode: String) -> String {
        let words = joinedQueryTokens(query).map(completedToken)
        guard !words.isEmpty else { return query.trimmingCharacters(in: .whitespacesAndNewlines) }
        var index = 0
        var output: [String] = []
        while index < words.count {
            if let match = aliasMatch(words, from: index, languageCode: languageCode) {
                output.append(match.phrase)
                index += match.length
            } else {
                output.append(words[index])
                index += 1
            }
        }
        return output.joined(separator: " ")
    }

    /// Active-language name when we have one, otherwise English, with the other names kept for search.
    static func preferredName(
        localized: String?,
        english: String?,
        generic: String?,
        languageCode: String
    ) -> (name: String, searchNames: String) {
        func clean(_ value: String?) -> String? {
            let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? nil : trimmed
        }
        let local = clean(localized)
        let en = clean(english)
        let base = clean(generic)
        let display = languageCode == "en" ? (en ?? base ?? local) : (local ?? base ?? en)
        guard let display else { return ("", "") }
        var extras: [String] = []
        for candidate in [en, base, local] {
            guard let candidate, fold(candidate) != fold(display) else { continue }
            guard !extras.contains(where: { fold($0) == fold(candidate) }) else { continue }
            extras.append(candidate)
        }
        return (display, extras.joined(separator: " "))
    }

    static func localizedFlavor(_ name: String) -> String {
        L10n.text(key: name)
    }

    /// Words in any order, with hyphens joined and a unique incomplete word completed for the remote catalog.
    static func catalogPhrase(for query: String) -> String {
        let words = joinedQueryTokens(query).map(completedToken)
        let phrase = words.joined(separator: " ")
        return phrase.count >= 2 ? phrase : query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// True when every query word appears, in any order, as a whole word or the start of one.
    static func matches(_ query: String, name: String, brand: String? = nil, extra: String? = nil) -> Bool {
        let forms = matchForms(for: query)
        guard !forms.isEmpty else { return false }
        let nameTokens = tokens(fold([name, extra].compactMap { $0 }.joined(separator: " ")))
        let brandTokens = tokens(fold(brand ?? ""))
        return forms.contains { closeness(form: $0, nameTokens: nameTokens, brandTokens: brandTokens) != nil }
    }

    static func fold(_ raw: String) -> String {
        raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
    }

    static func rankProducts(query: String, products: [FoodProduct], limit: Int = 24) -> [FoodProduct] {
        let forms = matchForms(for: query)
        guard !forms.isEmpty else { return [] }

        var ranked: [(score: Int, product: FoodProduct)] = []
        for product in products {
            let nameTokens = tokens(fold("\(product.name) \(product.searchNames)"))
            let brandTokens = tokens(fold(product.brand ?? ""))
            guard let matched = bestForm(forms, nameTokens: nameTokens, brandTokens: brandTokens) else { continue }
            var score = matched.score
            let noise = nameTokens.filter { distractors.contains($0) && !matched.form.contains($0) }.count
            score += noise * 12
            if product.per100g.calories != nil || product.per100g.resolvedCaloriesPer100g != nil { score -= 4 }
            else { score += 40 }
            if product.per100g.protein != nil { score -= 1 }
            if product.imageURL != nil { score -= 1 }
            if product.dataType == "Foundation" { score -= 2 }
            ranked.append((score, product))
        }

        var seen = Set<String>()
        return ranked
            .sorted {
                if $0.score != $1.score { return $0.score < $1.score }
                return $0.product.name.localizedCaseInsensitiveCompare($1.product.name) == .orderedAscending
            }
            .compactMap { item -> FoodProduct? in
                guard seen.insert(item.product.id).inserted else { return nil }
                return item.product
            }
            .prefix(limit)
            .map(\.self)
    }

    /// Hides foods that still have no calories once the search has enough complete matches.
    static func preferComplete(_ products: [FoodProduct], minimum: Int = 8) -> [FoodProduct] {
        let complete = products.filter { $0.per100g.calories != nil || $0.per100g.resolvedCaloriesPer100g != nil }
        guard complete.count >= minimum else { return products }
        return products.filter { item in
            item.per100g.calories != nil || item.per100g.resolvedCaloriesPer100g != nil || item.lineID != nil
        }
    }

    /// Drops repeated barcodes and collapses the same food spelled with a pack size.
    /// The kept row borrows a photo or missing nutrients from the row it replaces.
    static func deduplicated(_ products: [FoodProduct]) -> [FoodProduct] {
        var seenCodes = Set<String>()
        var bestIndex: [String: Int] = [:]
        var output: [FoodProduct] = []
        for product in products {
            let codeKey = "\(product.source.rawValue):\(product.code)"
            if !seenCodes.insert(codeKey).inserted { continue }
            let key = identityKey(name: product.name, brand: product.brand) + "\n" + fold(product.flavorName ?? "")
            if let index = bestIndex[key] {
                let current = output[index]
                if quality(product) > quality(current) {
                    output[index] = product.borrowingDetails(from: current)
                } else {
                    output[index] = current.borrowingDetails(from: product)
                }
            } else {
                bestIndex[key] = output.count
                output.append(product)
            }
        }
        return output
    }

    /// Keeps branded packages, and folds an unbranded packaged row into the matching generic food.
    static func merged(packaged: [FoodProduct], generic: [FoodProduct]) -> [FoodProduct] {
        let packaged = deduplicated(packaged)
        let generic = deduplicated(generic)
        var packagedByKey: [String: FoodProduct] = [:]
        for item in packaged {
            packagedByKey[identityKey(name: item.name, brand: item.brand)] = item
        }

        var consumed = Set<String>()
        var combined: [FoodProduct] = []
        combined.reserveCapacity(packaged.count + generic.count)
        for item in generic {
            let key = identityKey(name: item.name, brand: item.brand)
            if let match = packagedByKey[key], macrosCompatible(item, match) {
                combined.append(item.borrowingDetails(from: match))
                consumed.insert(key)
            } else {
                combined.append(item)
            }
        }
        for item in packaged {
            let key = identityKey(name: item.name, brand: item.brand)
            if !consumed.contains(key) {
                combined.append(item)
            }
        }
        return combined
    }

    private static func matchForms(for query: String) -> [[String]] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let foldedQuery = fold(trimmed)
        guard foldedQuery.count >= 2 else { return [] }
        let own = tokens(foldedQuery)
        guard !own.isEmpty else { return [] }
        var forms = [own]
        let joined = joinedQueryTokens(trimmed)
        if joined != own { forms.append(joined) }
        for group in foodAliasGroups {
            let foldedGroup = group.map { tokens(fold($0)) }
            guard foldedGroup.contains(own) else { continue }
            for form in foldedGroup where form != own && !forms.contains(form) {
                forms.append(form)
            }
        }
        let seeds = forms
        for form in seeds where form.count > 1 && form.count <= 5 {
            for index in form.indices {
                for replacement in aliasForms(of: form[index]) {
                    var copy = form
                    copy.replaceSubrange(index ... index, with: replacement)
                    if !forms.contains(copy) { forms.append(copy) }
                    if forms.count >= 12 { return forms }
                }
            }
        }
        return forms
    }

    private static func coverage(
        form: [String],
        nameTokens: [String],
        brandTokens: [String]
    ) -> (inName: Bool, prefixes: Int)? {
        let haystack = nameTokens + brandTokens
        let blobs = [nameTokens.joined(), brandTokens.joined(), haystack.joined()]
        var prefixes = 0
        var inName = true
        for token in form {
            if nameTokens.contains(token) { continue }
            inName = false
            if haystack.contains(token) || blobs.contains(token) { continue }
            guard token.count >= 3 else { return nil }
            let prefixHit = haystack.contains { $0.hasPrefix(token) } || blobs.contains { $0.hasPrefix(token) }
            guard prefixHit else { return nil }
            prefixes += 1
        }
        return (inName, prefixes)
    }

    /// Completes `ric` to `rice` when only one known food word starts that way.
    private static func completedToken(_ token: String) -> String {
        guard token.count >= 3 else { return token }
        var hits: [String] = []
        for group in foodAliasGroups {
            let words = group.flatMap { tokens(fold($0)) }
            if words.contains(token) { return token }
            let matched = words.filter { $0.hasPrefix(token) }
            if let shortest = matched.min(by: { $0.count < $1.count }) {
                hits.append(shortest)
            }
        }
        for word in completionWords {
            if word == token { return token }
            if word.hasPrefix(token) { hits.append(word) }
        }
        let unique = Array(Set(hits))
        return unique.count == 1 ? unique[0] : token
    }

    private static let completionWords: [String] = [
        "protein", "whey", "casein", "isolate", "powder", "gymbeam", "skyr", "yogurt",
    ]

    /// Other spellings of one query word, such as creatine and kreatin.
    private static func aliasForms(of token: String) -> [[String]] {
        var forms: [[String]] = []
        for group in foodAliasGroups {
            let foldedGroup = group.map { tokens(fold($0)) }
            guard foldedGroup.contains([token]) else { continue }
            for form in foldedGroup where form != [token] && !forms.contains(form) {
                forms.append(form)
            }
        }
        return forms
    }

    private static func bestForm(_ forms: [[String]], nameTokens: [String], brandTokens: [String]) -> (score: Int, form: [String])? {
        var best: (score: Int, form: [String])?
        for form in forms {
            guard let score = closeness(form: form, nameTokens: nameTokens, brandTokens: brandTokens) else { continue }
            if best == nil || score < best!.score {
                best = (score, form)
            }
        }
        return best
    }

    /// Lower is a closer name. Plain foods beat a brand that merely starts with the same word.
    private static func closeness(form: [String], nameTokens: [String], brandTokens: [String]) -> Int? {
        guard !form.isEmpty, !nameTokens.isEmpty else { return nil }
        if nameTokens == form { return 0 }
        if nameTokens.starts(with: form) {
            return 4 + (nameTokens.count - form.count) * 3
        }
        if let matched = coverage(form: form, nameTokens: nameTokens, brandTokens: brandTokens) {
            let extra = nameTokens.filter { token in
                !form.contains { candidate in token == candidate || (candidate.count >= 3 && token.hasPrefix(candidate)) }
            }.count
            let base = matched.inName && matched.prefixes == 0 ? 10 : 16
            return base + extra * 3 + matched.prefixes * 5
        }
        return nil
    }

    static func queryTokens(_ query: String) -> [String] {
        tokens(fold(query))
    }

    /// `gym-beam` becomes `gymbeam` so a hyphenated brand matches the catalog spelling.
    static func joinedQueryTokens(_ query: String) -> [String] {
        let folded = fold(query)
        let joined = folded.replacingOccurrences(
            of: #"(?<=[a-z0-9])-(?=[a-z0-9])"#,
            with: "",
            options: .regularExpression
        )
        return tokens(joined)
    }

    /// Collapses the same product sold in several flavours into one row.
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

    private static func flavorGroupKey(_ product: FoodProduct) -> String {
        if let lineID = product.lineID, !lineID.isEmpty { return lineID }
        let brand = fold(product.brand ?? "")
        let base = baseTokens(product)
        guard !brand.isEmpty, !base.isEmpty else { return product.id }
        return "\(brand)|\(base.joined(separator: " "))"
    }

    private static func flavorOptions(_ products: [FoodProduct]) -> [FoodFlavorOption] {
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

    private static func flavorOrder(_ name: String) -> Int {
        if name == "Original" { return 0 }
        if name == "Unflavored" { return 1 }
        return 2
    }

    private static func flavorLabel(_ product: FoodProduct) -> String? {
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

    private static func baseTokens(_ product: FoodProduct) -> [String] {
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

    private static func strippedName(_ product: FoodProduct) -> String {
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

    private static let flavorWords: [String: [String]] = [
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

    private static func tokens(_ folded: String) -> [String] {
        folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 2 }
    }

    private static let distractors: Set<String> = [
        "coffee", "creamer", "cocoa", "chocolate", "cokolada", "cake", "cookie", "biscuit",
        "chips", "candy", "sauce", "nugget", "nuggets", "pizza", "muffin", "smoothie",
        "tikka", "curry", "vanilka", "vanilla", "protein", "bar", "drink", "dessert", "dezert",
    ]

    /// Same food in English and in each shipped language. Used to search and to rank, not as nutrition data.
    private struct FoodAlias {
        var phrases: [String: [String]]

        func canonical(languageCode: String) -> String? {
            phrases[languageCode]?.first ?? phrases["en"]?.first
        }

        var allPhrases: [String] {
            phrases.values.flatMap { $0 }
        }
    }

    private static let foodAliases: [FoodAlias] = [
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

    private static var foodAliasGroups: [[String]] {
        foodAliases.map(\.allPhrases)
    }

    private static func aliasMatch(_ words: [String], from index: Int, languageCode: String) -> (length: Int, phrase: String)? {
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
