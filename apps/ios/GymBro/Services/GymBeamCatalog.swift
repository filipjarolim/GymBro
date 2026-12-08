import Foundation

/// Live GymBeam catalog. Flavour lines such as Rice Protein are sold as separate barcodes that Open Food Facts often names identically, or does not list at all.
actor GymBeamCatalog {
    static let shared = GymBeamCatalog()

    private let session: URLSession
    private let userAgent = "GymBro/1.0 (com.filipjarolim.GymBro; +https://web-one-opal-24.vercel.app)"
    private var pageCache: [String: String] = [:]

    init(session: URLSession = .shared) {
        self.session = session
    }

    func products(matching query: String) async -> [FoodProduct] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let phrase = FoodCatalogLogic.translatedPhrase(
            FoodCatalogLogic.catalogPhrase(for: trimmed),
            languageCode: "en"
        )
        let mentionsGymBeam = FoodCatalogLogic.fold(phrase).contains("gymbeam")
            || FoodCatalogLogic.joinedQueryTokens(trimmed).contains("gymbeam")
        guard mentionsGymBeam else { return [] }
        guard let parents = try? await searchParents(phrase) else { return [] }
        let chosen = rankedParents(query: trimmed, parents: parents).prefix(4)
        return await withTaskGroup(of: [FoodProduct].self) { group in
            for parent in chosen {
                group.addTask {
                    let tables = await self.nutritionTables(for: parent)
                    return parent.foods(tables: tables)
                }
            }
            var foods: [FoodProduct] = []
            for await part in group {
                foods.append(contentsOf: part)
            }
            return foods
        }
    }

    /// Reads the manufacturer nutrition table embedded in a product page. Returns an empty nutrient row when the table has no energy or macros.
    static func nutritionTables(in html: String) -> [String: GymBeamNutritionTable] {
        var tables: [String: GymBeamNutritionTable] = [:]
        let marker = "\"title\":[0,\"Nutriční hodnoty\"]"
        var searchStart = html.startIndex
        while let range = html.range(of: marker, range: searchStart ..< html.endIndex) {
            let lookback = html.index(range.lowerBound, offsetBy: -40, limitedBy: html.startIndex) ?? html.startIndex
            let prefix = html[lookback ..< range.lowerBound]
            let windowEnd = html.index(range.upperBound, offsetBy: 1800, limitedBy: html.endIndex) ?? html.endIndex
            var window = html[range.upperBound ..< windowEnd]
            if let next = window.range(of: "\"id\":[0,") {
                window = window[..<next.lowerBound]
            }
            if let id = id(in: String(prefix)), tables[id] == nil {
                tables[id] = table(in: String(window))
            }
            searchStart = range.upperBound
        }
        return tables
    }

    private func searchParents(_ query: String) async throws -> [GymBeamParent] {
        let queryText = """
        query($q: String!) {
          products(search: $q, pageSize: 8) {
            items {
              name
              name_en
              sku
              url_key
              __typename
              ... on ConfigurableProduct {
                configurable_variants {
                  attributes { code label }
                  product {
                    sku
                    uid
                    image { url { full } }
                    small_image { url { full } }
                    ... on SimpleProduct {
                      visible_attributes { code values { value } }
                    }
                  }
                }
              }
            }
          }
        }
        """
        let body = try JSONSerialization.data(withJSONObject: [
            "query": queryText,
            "variables": ["q": query],
        ])
        var request = URLRequest(url: URL(string: "https://gymbeam.cz/graphql")!)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("gymbeamcz", forHTTPHeaderField: "Store")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(GymBeamSearchResponse.self, from: data)
        return decoded.data?.products.items.compactMap(GymBeamParent.init) ?? []
    }

    private func rankedParents(query: String, parents: [GymBeamParent]) -> [GymBeamParent] {
        let probes = parents.map { parent in
            FoodProduct(
                source: .gymbeam,
                code: parent.sku,
                name: parent.rankName,
                brand: "GymBeam",
                imageURL: nil,
                nutriScore: nil,
                per100g: FoodNutrients()
            )
        }
        let ranked = FoodCatalogLogic.rankProducts(query: query, products: probes, limit: 4)
        let order = ranked.map(\.code)
        return parents
            .filter { order.contains($0.sku) }
            .sorted { lhs, rhs in
                (order.firstIndex(of: lhs.sku) ?? 0) < (order.firstIndex(of: rhs.sku) ?? 0)
            }
    }

    private func nutritionTables(for parent: GymBeamParent) async -> [String: GymBeamNutritionTable] {
        guard !parent.urlKey.isEmpty,
              let url = URL(string: "https://gymbeam.cz/\(parent.urlKey).html")
        else { return [:] }
        if let cached = pageCache[parent.urlKey] {
            return Self.nutritionTables(in: cached)
        }
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("cs", forHTTPHeaderField: "Accept-Language")
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode),
              let html = String(data: data, encoding: .utf8)
        else { return [:] }
        let decoded = html.replacingOccurrences(of: "&quot;", with: "\"")
        pageCache[parent.urlKey] = decoded
        return Self.nutritionTables(in: decoded)
    }

    private static func id(in prefix: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: #"id":\[0,(\d+)\]"#) else { return nil }
        let range = NSRange(prefix.startIndex..., in: prefix)
        guard let match = regex.matches(in: prefix, range: range).last,
              let slice = Range(match.range(at: 1), in: prefix)
        else { return nil }
        return String(prefix[slice])
    }

    private static func table(in window: String) -> GymBeamNutritionTable {
        let cells = cells(in: window)
        var nutrients = FoodNutrients()
        var index = 0
        while index < cells.count {
            let label = FoodCatalogLogic.fold(cells[index])
            let value = index + 1 < cells.count ? cells[index + 1] : ""
            if label.contains("energet") {
                nutrients.calories = kcal(in: value)
            } else if label.contains("nasycen") {
                nutrients.saturatedFat = grams(in: value)
            } else if label.contains("cukr") {
                nutrients.sugars = grams(in: value)
            } else if label.contains("vlaknin") {
                nutrients.fiber = grams(in: value)
            } else if label.contains("bilkovin") {
                nutrients.protein = grams(in: value)
            } else if label.contains("sacharid") {
                nutrients.carbs = grams(in: value)
            } else if label == "tuky" || label.hasSuffix(" tuky") {
                nutrients.fat = grams(in: value)
            } else if label == "sul" {
                nutrients.salt = grams(in: value)
            }
            index += 1
        }
        let serving = cells.lazy.compactMap { servingGrams(in: $0) }.first
        return GymBeamNutritionTable(nutrients: nutrients, servingGrams: serving)
    }

    private static func cells(in window: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: #"\[0,"([^"]*)"\]"#) else { return [] }
        let range = NSRange(window.startIndex..., in: window)
        return regex.matches(in: window, range: range).compactMap { match in
            guard let slice = Range(match.range(at: 1), in: window) else { return nil }
            return String(window[slice])
        }
    }

    private static func kcal(in text: String) -> Double? {
        guard let regex = try? NSRegularExpression(pattern: #"(\d+(?:[.,]\d+)?)\s*kcal"#, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let slice = Range(match.range(at: 1), in: text)
        else { return nil }
        return Double(text[slice].replacingOccurrences(of: ",", with: "."))
    }

    private static func grams(in text: String) -> Double? {
        guard let regex = try? NSRegularExpression(pattern: #"(\d+(?:[.,]\d+)?)\s*g\b"#, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let slice = Range(match.range(at: 1), in: text)
        else { return nil }
        return Double(text[slice].replacingOccurrences(of: ",", with: "."))
    }

    private static func servingGrams(in text: String) -> Double? {
        let folded = FoodCatalogLogic.fold(text)
        guard folded.contains("odmerka") || folded.contains("davka") else { return nil }
        return grams(in: text)
    }
}

struct GymBeamNutritionTable: Sendable {
    var nutrients: FoodNutrients
    var servingGrams: Double?
}

private struct GymBeamParent {
    var sku: String
    var name: String
    var nameEn: String
    var urlKey: String
    var variants: [GymBeamVariant]

    init?(_ item: GymBeamItem) {
        guard item.typename == "ConfigurableProduct",
              let variants = item.configurableVariants,
              !variants.isEmpty
        else { return nil }
        sku = item.sku
        name = item.name
        nameEn = item.nameEn ?? ""
        urlKey = item.urlKey ?? ""
        self.variants = variants
    }

    func foods(tables: [String: GymBeamNutritionTable]) -> [FoodProduct] {
        let title = displayName
        let choices = variants.compactMap { $0.choice }
        let flavors = Set(choices.map(\.flavor))
        guard flavors.count > 1 else {
            return choices.prefix(1).map { choice in
                choice.product(title: title, lineID: nil, tables: tables)
            }
        }
        let lineID = "gymbeam:\(sku)"
        return flavors.compactMap { flavor in
            let sized = choices.filter { $0.flavor == flavor }
            return sized.min { lhs, rhs in
                abs((lhs.grams ?? 9_999) - 1_000) < abs((rhs.grams ?? 9_999) - 1_000)
            }?.product(title: title, lineID: lineID, tables: tables)
        }
    }

    /// Drops the chemical form so “100% Creatine Monohydrate” ranks with “Creatine”, not behind a shorter flavoured line.
    var rankName: String {
        var text = nameEn.isEmpty ? name : nameEn
        for word in ["monohydrate", "monohydrát", "monohydrat"] {
            text = text.replacingOccurrences(of: word, with: " ", options: .caseInsensitive)
        }
        return text
    }

    private var displayName: String {
        var text = nameEn.isEmpty ? name : nameEn
        text = text.replacingOccurrences(of: " - GymBeam", with: "", options: .caseInsensitive)
        text = text.replacingOccurrences(of: "GymBeam", with: "", options: .caseInsensitive)
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.count >= 2 ? cleaned : name
    }
}

private struct GymBeamChoice {
    var flavor: String
    var grams: Double?
    var code: String
    var productID: String?
    var imageURL: URL?
    var servingGrams: Double?

    func product(title: String, lineID: String?, tables: [String: GymBeamNutritionTable]) -> FoodProduct {
        let table = productID.flatMap { tables[$0] }
        return FoodProduct(
            source: .gymbeam,
            code: code,
            name: title,
            brand: "GymBeam",
            imageURL: imageURL,
            nutriScore: nil,
            per100g: table?.nutrients ?? FoodNutrients(),
            servingGrams: servingGrams ?? table?.servingGrams,
            servingLabel: nil,
            lineID: lineID,
            flavorName: flavor
        )
    }
}

private struct GymBeamVariant: Decodable {
    var attributes: [GymBeamAttribute]
    var product: GymBeamSimple

    var choice: GymBeamChoice? {
        guard let flavorLabel = attributes.first(where: { $0.code == "flavor" })?.label else { return nil }
        let grams = attributes.compactMap { attribute in attribute.label.flatMap(Self.packGrams(in:)) }.first
        let ean = product.visibleAttributes?
            .first { $0.code == "ean" }?
            .values?
            .compactMap(\.value)
            .first?
            .filter(\.isNumber)
        let dose = product.visibleAttributes?
            .first { $0.code == "dose_size" }?
            .values?
            .compactMap(\.value)
            .first
        return GymBeamChoice(
            flavor: Self.flavorName(flavorLabel),
            grams: grams,
            code: (ean?.count ?? 0) >= 8 ? ean! : product.sku,
            productID: Self.productID(from: product.uid),
            imageURL: FoodImageURL.preferLargest(
                FoodImageURL.best(from: [
                    product.image?.url?.full.flatMap(URL.init(string:)),
                    product.smallImage?.url?.full.flatMap(URL.init(string:)),
                ])
            ),
            servingGrams: dose.flatMap(Self.packGrams(in:))
        )
    }

    private static func flavorName(_ label: String) -> String {
        let folded = FoodCatalogLogic.fold(label)
        let known: [String: String] = [
            "cokolada": "Chocolate",
            "vanilka": "Vanilla",
            "bez prichuti": "Unflavored",
            "unflavored": "Unflavored",
            "zelene jablko": "Green apple",
            "citron limetka": "Lemon lime",
            "mango marakuja": "Mango passion fruit",
            "vodni meloun": "Watermelon",
            "pomeranc": "Orange",
            "broskev": "Peach",
            "ananas": "Pineapple",
            "jahoda": "Strawberry",
            "lesni ovoce": "Forest fruit",
            "slany karamel": "Salted caramel",
            "prirodni": "Natural",
            "cokoladova susenka": "Chocolate cookie",
        ]
        return known[folded] ?? label
    }

    private static func packGrams(in label: String) -> Double? {
        guard let regex = try? NSRegularExpression(pattern: #"(\d+(?:[.,]\d+)?)\s*g\b"#, options: .caseInsensitive),
              let match = regex.firstMatch(in: label, range: NSRange(label.startIndex..., in: label)),
              let slice = Range(match.range(at: 1), in: label)
        else { return nil }
        return Double(label[slice].replacingOccurrences(of: ",", with: "."))
    }

    private static func productID(from uid: String) -> String? {
        var padded = uid
        let remainder = padded.count % 4
        if remainder != 0 { padded += String(repeating: "=", count: 4 - remainder) }
        guard let data = Data(base64Encoded: padded), let text = String(data: data, encoding: .utf8) else { return nil }
        return text
    }
}

private struct GymBeamSearchResponse: Decodable {
    var data: GymBeamData?
}

private struct GymBeamData: Decodable {
    var products: GymBeamProducts
}

private struct GymBeamProducts: Decodable {
    var items: [GymBeamItem]
}

private struct GymBeamItem: Decodable {
    var name: String
    var nameEn: String?
    var sku: String
    var urlKey: String?
    var typename: String?
    var configurableVariants: [GymBeamVariant]?

    enum CodingKeys: String, CodingKey {
        case name
        case nameEn = "name_en"
        case sku
        case urlKey = "url_key"
        case typename = "__typename"
        case configurableVariants = "configurable_variants"
    }
}

private struct GymBeamAttribute: Decodable {
    var code: String?
    var label: String?
}

private struct GymBeamSimple: Decodable {
    var sku: String
    var uid: String
    var image: GymBeamImage?
    var smallImage: GymBeamImage?
    var visibleAttributes: [GymBeamVisible]?

    enum CodingKeys: String, CodingKey {
        case sku
        case uid
        case image
        case smallImage = "small_image"
        case visibleAttributes = "visible_attributes"
    }
}

private struct GymBeamImage: Decodable {
    var url: GymBeamImageURL?
}

private struct GymBeamImageURL: Decodable {
    var full: String?
}

private struct GymBeamVisible: Decodable {
    var code: String?
    var values: [GymBeamValue]?
}

private struct GymBeamValue: Decodable {
    var value: String?
}
