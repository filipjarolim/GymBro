import Foundation

typealias OpenFoodFactsAPI = FoodCatalogAPI

private enum OFFFields {
    static let products = "code,product_name,product_name_en,product_name_cs,brands,image_front_small_url,image_front_url,image_url,nutriments,nutrition_data_per,nutriscore_grade,serving_size,serving_quantity"
}

actor FoodCatalogAPI {
    static let shared = FoodCatalogAPI()

    private let session: URLSession
    private var cache: [String: (date: Date, page: FoodSearchPage)] = [:]
    private var productCache: [String: FoodProduct] = [:]
    private let cacheTTL: TimeInterval = 60 * 10
    private let userAgent = "GymBro/1.0 (com.filipjarolim.GymBro; +https://web-one-opal-24.vercel.app)"

    init(session: URLSession = FoodCatalogAPI.makeSession()) {
        self.session = session
    }

    private static func makeSession() -> URLSession {
        let cache = URLCache(memoryCapacity: 6 * 1024 * 1024, diskCapacity: 24 * 1024 * 1024)
        let config = URLSessionConfiguration.default
        config.urlCache = cache
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 18
        return URLSession(configuration: config)
    }

    func search(matching query: String) async throws -> FoodSearchPage {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return FoodSearchPage(foods: []) }
        let phrases = FoodCatalogLogic.searchPhrases(for: trimmed)
        let key = FoodCatalogLogic.fold(phrases.first ?? trimmed) + "|" + AppLanguageController.resolvedCode

        if let cached = cache[key], Date().timeIntervalSince(cached.date) < cacheTTL {
            return cached.page
        }

        async let packagedTask = searchPackaged(phrases[0])
        async let genericTask = searchGeneric(phrases[0])
        async let extraTask = searchAliases(Array(phrases.dropFirst()))
        async let brandTask = GymBeamCatalog.shared.products(matching: trimmed)
        let packagedRaw = try await packagedTask
        let genericRaw = await genericTask
        let extra = await extraTask
        let branded = await filledFromBarcode(await brandTask)
        let brandCodes = Set(branded.map(\.code))
        let packagedAll = (packagedRaw + extra.packaged).filter { !brandCodes.contains($0.code) }
        let genericAll = genericRaw + extra.generic
        let merged = FoodCatalogLogic.merged(packaged: packagedAll + branded, generic: genericAll)
        let filled = await hydrated(merged)
        let page = FoodSearchPage(foods: FoodCatalogLogic.preferComplete(
            FoodCatalogLogic.rankProducts(query: trimmed, products: filled, limit: 24)
        ))
        cache[key] = (Date(), page)
        return page
    }

    /// Uses a barcode record when the manufacturer table has no nutrients.
    private func filledFromBarcode(_ products: [FoodProduct]) async -> [FoodProduct] {
        var filled: [FoodProduct] = []
        for item in products {
            let needsNutrients = item.per100g.calories == nil && item.per100g.protein == nil
            let barcode = item.code.filter(\.isNumber)
            guard needsNutrients, barcode.count >= 8, barcode == item.code,
                  let record = try? await product(barcode: barcode)
            else {
                filled.append(item)
                continue
            }
            filled.append(item.borrowingDetails(from: record))
        }
        return filled
    }

    /// Fills a thin search hit from the full product record when calories or a sharp photo are missing.
    func enriched(_ product: FoodProduct) async -> FoodProduct {
        let upgraded = product.withPreferredImage(FoodImageURL.preferLargest(product.imageURL))
        guard upgraded.source == .openFoodFacts else { return upgraded }
        guard upgraded.per100g.resolvedCaloriesPer100g == nil || FoodImageURL.needsUpgrade(upgraded.imageURL) else {
            return upgraded
        }
        return await enrich(upgraded)
    }

    func product(barcode: String) async throws -> FoodProduct {
        let digits = barcode.filter(\.isNumber)
        var candidates = [digits]
        if digits.count == 12 { candidates.append("0" + digits) }
        if digits.count == 13, digits.hasPrefix("0") { candidates.append(String(digits.dropFirst())) }
        let unique = candidates.filter { $0.count >= 8 }
        guard !unique.isEmpty else { throw URLError(.badURL) }

        var lastError: Error = URLError(.fileDoesNotExist)
        for code in unique {
            do {
                if let product = try await fetchBarcode(code) { return product }
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private func fetchBarcode(_ code: String) async throws -> FoodProduct? {
        var components = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(code).json")!
        components.queryItems = [
            URLQueryItem(name: "fields", value: OFFFields.products),
            URLQueryItem(name: "lc", value: AppLanguageController.resolvedCode),
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        let data = try await load(url)
        let wrapper = try JSONDecoder().decode(OFFProductWrapper.self, from: data)
        return wrapper.product?.asProduct()
    }

    private func searchAliases(_ phrases: [String]) async -> (packaged: [FoodProduct], generic: [FoodProduct]) {
        guard !phrases.isEmpty else { return ([], []) }
        return await withTaskGroup(of: (packaged: [FoodProduct], generic: [FoodProduct]).self) { group in
            for phrase in phrases {
                group.addTask {
                    async let packaged = self.searchPackagedOrEmpty(phrase, thorough: false)
                    async let generic = self.searchGeneric(phrase)
                    return (await packaged, await generic)
                }
            }
            var packaged: [FoodProduct] = []
            var generic: [FoodProduct] = []
            for await part in group {
                packaged.append(contentsOf: part.packaged)
                generic.append(contentsOf: part.generic)
            }
            return (packaged, generic)
        }
    }

    private func searchPackagedOrEmpty(_ query: String, thorough: Bool) async -> [FoodProduct] {
        (try? await searchPackaged(query, thorough: thorough)) ?? []
    }

    private func searchPackaged(_ query: String, thorough: Bool = true) async throws -> [FoodProduct] {
        async let index = searchIndex(query)
        async let catalog = searchCatalog(query, thorough: thorough)
        async let branded = thorough ? searchBrandedCatalog(query) : emptySource()
        let parts = await [index, catalog, branded]
        let foods = parts.flatMap(\.foods)
        if foods.isEmpty, parts.allSatisfy({ !$0.ok }) {
            throw URLError(.badServerResponse)
        }
        return foods
    }

    private func emptySource() async -> (foods: [FoodProduct], ok: Bool) {
        ([], true)
    }

    /// Fast index. It misses some real products, so it is only one of the sources.
    private func searchIndex(_ query: String) async -> (foods: [FoodProduct], ok: Bool) {
        do {
            let foods = try await searchOpenFoodFacts(
                urlString: "https://search.openfoodfacts.org/search",
                items: [
                    URLQueryItem(name: "q", value: query),
                    URLQueryItem(name: "page_size", value: "24"),
                    URLQueryItem(name: "fields", value: OFFFields.products),
                    URLQueryItem(name: "lc", value: AppLanguageController.resolvedCode),
                ]
            )
            return (foods, true)
        } catch {
            return ([], false)
        }
    }

    /// Full Open Food Facts catalog. This is what finds products the fast index skips.
    private func searchCatalog(_ query: String, thorough: Bool) async -> (foods: [FoodProduct], ok: Bool) {
        let hosts = thorough
            ? [
                "https://world.openfoodfacts.org/cgi/search.pl",
                "https://us.openfoodfacts.org/cgi/search.pl",
                "https://uk.openfoodfacts.org/cgi/search.pl",
            ]
            : ["https://world.openfoodfacts.org/cgi/search.pl"]
        return await withTaskGroup(of: (foods: [FoodProduct], ok: Bool).self) { group in
            for host in hosts {
                group.addTask { await self.catalogPage(host: host, query: query) }
            }
            var foods: [FoodProduct] = []
            var reached = false
            for await part in group {
                foods.append(contentsOf: part.foods)
                reached = reached || part.ok
            }
            return (foods, reached)
        }
    }

    private func catalogPage(host: String, query: String) async -> (foods: [FoodProduct], ok: Bool) {
        do {
            let foods = try await searchOpenFoodFacts(
                urlString: host,
                items: [
                    URLQueryItem(name: "search_terms", value: query),
                    URLQueryItem(name: "search_simple", value: "1"),
                    URLQueryItem(name: "action", value: "process"),
                    URLQueryItem(name: "json", value: "1"),
                    URLQueryItem(name: "page_size", value: "24"),
                    URLQueryItem(name: "fields", value: OFFFields.products),
                    URLQueryItem(name: "lc", value: AppLanguageController.resolvedCode),
                ]
            )
            return (foods, true)
        } catch {
            return ([], false)
        }
    }

    /// Brand listing for the non-food word in the query, then keep products that match the rest.
    private func searchBrandedCatalog(_ query: String) async -> (foods: [FoodProduct], ok: Bool) {
        let words = FoodCatalogLogic.queryTokens(query)
        guard words.count >= 2 else { return ([], true) }
        let brands = words
            .filter { $0.count >= 4 && !Self.foodWords.contains($0) }
            .sorted { $0.count > $1.count }
            .prefix(1)
        guard let brand = brands.first else { return ([], true) }
        var collected: [FoodProduct] = []
        var reached = false
        for page in 1 ... 2 {
            guard let foods = try? await searchOpenFoodFacts(
                urlString: "https://world.openfoodfacts.org/api/v2/search",
                items: [
                    URLQueryItem(name: "brands_tags", value: brand),
                    URLQueryItem(name: "page_size", value: "100"),
                    URLQueryItem(name: "page", value: String(page)),
                    URLQueryItem(name: "fields", value: OFFFields.products),
                    URLQueryItem(name: "lc", value: AppLanguageController.resolvedCode),
                ]
            ) else { continue }
            reached = true
            collected.append(contentsOf: foods)
            if foods.count < 100 { break }
        }
        let matched = collected.filter { product in
            let haystack = FoodCatalogLogic.fold("\(product.name) \(product.brand ?? "")")
            return words.allSatisfy { haystack.contains($0) }
        }
        return (matched, reached)
    }

    private static let foodWords: Set<String> = [
        "protein", "rice", "whey", "chicken", "breast", "milk", "yogurt", "yoghurt", "jogurt",
        "chocolate", "vanilla", "banana", "powder", "cream", "butter", "cheese", "water",
        "original", "natural", "bar", "drink", "sauce", "oil", "sugar", "flour", "oats", "ryze",
        "mleko", "jogurt", "tvaroh", "prsa", "kureci", "kuraci", "vlocky", "ovesne", "vejce",
        "skorice", "voda", "kase", "ryzovy", "ryzova", "syrovatka", "srvatkovy",
        "sunka", "sunek", "syr", "chleb", "maslo", "losos", "tunak", "brambory", "testoviny",
        "hovezi", "veprove", "jablko", "med", "cukr", "mouka", "skyr", "eidam", "hermelin",
        "gouda", "cheddar", "creatine", "kreatin",
    ]

    private func searchOpenFoodFacts(urlString: String, items: [URLQueryItem]) async throws -> [FoodProduct] {
        var components = URLComponents(string: urlString)!
        components.queryItems = items
        guard let url = components.url else { throw URLError(.badURL) }
        let data = try await load(url)
        let decoded = try JSONDecoder().decode(OFFSearchResponse.self, from: data)
        return decoded.items.compactMap { $0.asProduct() }
    }

    private func searchGeneric(_ query: String) async -> [FoodProduct] {
        let base = await GymBroAPIClient.shared.baseURL()
        guard let endpoint = URL(string: GymBroManifest.APIRoute.foodSearch, relativeTo: base)?.absoluteURL else {
            return []
        }
        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else { return [] }
        components.queryItems = [URLQueryItem(name: "q", value: query)]
        guard let url = components.url else { return [] }
        guard let data = try? await load(url),
              let decoded = try? JSONDecoder().decode(USDASearchResponse.self, from: data)
        else { return [] }
        return decoded.foods.compactMap { $0.asProduct() }
    }

    private func hydrated(_ products: [FoodProduct]) async -> [FoodProduct] {
        // Free string rewrite to `.400` — no network. Only hit the product API for missing calories
        // or a completely missing photo (not for “could be sharper”).
        var copy = products.map { $0.withPreferredImage(FoodImageURL.preferLargest($0.imageURL)) }
        let incomplete = copy.enumerated().compactMap { index, product -> (Int, Bool)? in
            guard product.source == .openFoodFacts else { return nil }
            let missingCalories = product.per100g.resolvedCaloriesPer100g == nil
            let missingImage = product.imageURL == nil
            guard missingCalories || missingImage else { return nil }
            return (index, missingCalories)
        }
        let indexes = incomplete
            .sorted { $0.1 && !$1.1 }
            .prefix(8)
            .map(\.0)
        guard !indexes.isEmpty else { return copy }
        await withTaskGroup(of: (Int, FoodProduct).self) { group in
            for index in indexes {
                let product = copy[index]
                group.addTask {
                    let filled = await self.enrich(product)
                    return (index, filled)
                }
            }
            for await (index, filled) in group {
                copy[index] = filled
            }
        }
        return copy
    }

    private func enrich(_ product: FoodProduct) async -> FoodProduct {
        if let cached = productCache[product.code] {
            return mergedFromRecord(product, record: cached)
        }
        guard let full = try? await fetchBarcode(product.code) else { return product }
        if productCache.count > 80 { productCache.removeAll() }
        productCache[product.code] = full
        return mergedFromRecord(product, record: full)
    }

    /// The product page wins when it has calories. Search-index numbers only fill gaps.
    private func mergedFromRecord(_ product: FoodProduct, record: FoodProduct) -> FoodProduct {
        let nutrients = record.per100g.resolvedCaloriesPer100g != nil
            ? record.per100g.fillingGaps(from: product.per100g)
            : product.per100g.fillingGaps(from: record.per100g)
        return FoodProduct(
            source: product.source,
            code: product.code,
            name: product.name,
            brand: product.brand ?? record.brand,
            imageURL: FoodImageURL.preferLargest(FoodImageURL.prefer(record.imageURL, over: product.imageURL)),
            nutriScore: record.nutriScore ?? product.nutriScore,
            per100g: nutrients,
            servingGrams: record.servingGrams ?? product.servingGrams,
            servingLabel: record.servingLabel ?? product.servingLabel,
            dataType: product.dataType ?? record.dataType,
            searchNames: product.searchNames.isEmpty ? record.searchNames : product.searchNames
        )
    }

    private func load(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

struct USDASearchResponse: Decodable {
    let foods: [USDAFoodDTO]
}

struct USDAFoodDTO: Decodable {
    let id: String
    let name: String
    let calories: Double?
    let protein: Double?
    let carbs: Double?
    let fat: Double?
    let saturatedFat: Double?
    let sugars: Double?
    let fiber: Double?
    let salt: Double?

    func asProduct() -> FoodProduct? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return FoodProduct(
            source: .usda,
            code: id,
            name: trimmed,
            brand: nil,
            imageURL: nil,
            nutriScore: nil,
            per100g: FoodNutrients(
                calories: calories,
                protein: protein,
                carbs: carbs,
                fat: fat,
                saturatedFat: saturatedFat,
                sugars: sugars,
                fiber: fiber,
                salt: salt
            )
        )
    }
}
