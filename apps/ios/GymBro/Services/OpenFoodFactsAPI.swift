import Foundation

/// Legacy name kept for call sites; prefer `FoodCatalogAPI` for new code.
typealias FoodCatalogAPI = OpenFoodFactsAPI

actor OpenFoodFactsAPI {
    static let shared = OpenFoodFactsAPI()

    private let session: URLSession
    private var cache: [String: (date: Date, page: FoodSearchPage)] = [:]
    private let cacheTTL: TimeInterval = 60 * 10
    private let userAgent = "GymBro/1.0 (com.filipjarolim.GymBro; +https://web-one-opal-24.vercel.app)"

    init(session: URLSession = OpenFoodFactsAPI.makeSession()) {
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
        guard trimmed.count >= 2 else { return FoodSearchPage(packaged: [], generic: []) }
        let key = trimmed.lowercased()

        if let cached = cache[key], Date().timeIntervalSince(cached.date) < cacheTTL {
            return cached.page
        }

        async let packagedTask = searchPackaged(key)
        async let genericTask = searchGeneric(key)
        let packagedRaw = try await packagedTask
        let genericRaw = await genericTask
        let packaged = FoodCatalogLogic.rankProducts(query: key, products: FoodCatalogLogic.deduplicated(packagedRaw), limit: 20)
        let generic = FoodCatalogLogic.rankProducts(
            query: key,
            products: FoodCatalogLogic.deduplicated(genericRaw),
            limit: 12
        )
        let page = FoodSearchPage(packaged: packaged, generic: generic)
        cache[key] = (Date(), page)
        return page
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
            URLQueryItem(
                name: "fields",
                value: "code,product_name,product_name_en,brands,image_front_small_url,nutriments,nutriscore_grade"
            ),
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        let data = try await load(url)
        let wrapper = try JSONDecoder().decode(OFFProductWrapper.self, from: data)
        return wrapper.product?.asProduct()
    }

    private func searchPackaged(_ query: String) async throws -> [FoodProduct] {
        do {
            return try await searchOpenFoodFacts(
                urlString: "https://search.openfoodfacts.org/search",
                items: [
                    URLQueryItem(name: "q", value: query),
                    URLQueryItem(name: "page_size", value: "24"),
                    URLQueryItem(
                        name: "fields",
                        value: "code,product_name,brands,image_front_small_url,nutriments,nutriscore_grade"
                    ),
                ]
            )
        } catch {
            return try await searchOpenFoodFacts(
                urlString: "https://world.openfoodfacts.org/cgi/search.pl",
                items: [
                    URLQueryItem(name: "search_terms", value: query),
                    URLQueryItem(name: "search_simple", value: "1"),
                    URLQueryItem(name: "action", value: "process"),
                    URLQueryItem(name: "json", value: "1"),
                    URLQueryItem(name: "page_size", value: "24"),
                    URLQueryItem(
                        name: "fields",
                        value: "code,product_name,brands,image_front_small_url,nutriments,nutriscore_grade"
                    ),
                ]
            )
        }
    }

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
