import Foundation

struct WgerExerciseImage: Decodable, Sendable, Hashable {
    let image: String
    let isMain: Bool?
    let thumbnails: [String: String]?

    enum CodingKeys: String, CodingKey {
        case image
        case isMain = "is_main"
        case thumbnails
    }

    var mediumThumbnailURL: URL? {
        if let medium = thumbnails?["medium"], let url = URL(string: medium) { return url }
        return URL(string: image)
    }
}

struct WgerExerciseInfo: Decodable, Sendable, Identifiable, Hashable {
    struct Category: Decodable, Sendable, Hashable {
        let id: Int
        let name: String
    }

    struct Muscle: Decodable, Sendable, Hashable {
        let id: Int
        let nameEn: String?

        enum CodingKeys: String, CodingKey {
            case id
            case nameEn = "name_en"
        }
    }

    struct Equipment: Decodable, Sendable, Hashable {
        let id: Int
        let name: String
    }

    struct Translation: Decodable, Sendable, Hashable {
        let id: Int
        let language: Int?
        let name: String
        let description: String?
    }

    let id: Int
    let uuid: String
    let category: Category
    let muscles: [Muscle]
    let musclesSecondary: [Muscle]
    let equipment: [Equipment]
    let translations: [Translation]
    let images: [WgerExerciseImage]

    var displayName: String {
        ExerciseCatalogLogic.pickTranslation(
            from: translations,
            languageIDs: ExerciseCatalogLogic.preferredWgerLanguageIDs()
        )?.name ?? L10n.text("Exercise #\(id)")
    }

    var resolvedMuscleGroups: [MuscleGroup] {
        let primary = MuscleGroup.resolve(fromWgerMuscleIDs: muscles.map(\.id))
        if !primary.isEmpty { return primary }
        return MuscleGroup.resolve(fromWgerMuscleIDs: musclesSecondary.map(\.id))
    }

    var muscleSummary: String {
        let fromGroups = resolvedMuscleGroups.map(\.displayName)
        if !fromGroups.isEmpty {
            return fromGroups.prefix(4).joined(separator: " · ")
        }
        return muscles.compactMap(\.nameEn).filter { !$0.isEmpty }.prefix(3).joined(separator: " · ")
    }

    var thumbnailURL: URL? {
        images.first(where: { $0.isMain == true })?.mediumThumbnailURL
            ?? images.first?.mediumThumbnailURL
    }

    var plainDescription: String {
        let html = ExerciseCatalogLogic.pickTranslation(
            from: translations,
            languageIDs: ExerciseCatalogLogic.preferredWgerLanguageIDs()
        )?.description
        return ExerciseCatalogLogic.trimmedDescription(html)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        uuid = try container.decode(String.self, forKey: .uuid)
        category = try container.decode(Category.self, forKey: .category)
        muscles = try container.decodeIfPresent([Muscle].self, forKey: .muscles) ?? []
        musclesSecondary = try container.decodeIfPresent([Muscle].self, forKey: .musclesSecondary) ?? []
        equipment = try container.decodeIfPresent([Equipment].self, forKey: .equipment) ?? []
        translations = try container.decodeIfPresent([Translation].self, forKey: .translations) ?? []
        images = try container.decodeIfPresent([WgerExerciseImage].self, forKey: .images) ?? []
    }

    /// Local curated / custom entries (negative ids — never collide with wger).
    init(
        localID: Int,
        name: String,
        categoryName: String,
        primaryMuscles: [MuscleGroup],
        equipmentName: String? = nil
    ) {
        id = localID
        uuid = "local-\(localID)"
        category = Category(id: 0, name: categoryName)
        muscles = primaryMuscles.map { Muscle(id: $0.primaryWgerMuscleID, nameEn: $0.displayName) }
        musclesSecondary = []
        if let equipmentName, !equipmentName.isEmpty {
            equipment = [Equipment(id: 0, name: equipmentName)]
        } else {
            equipment = []
        }
        translations = [Translation(id: 0, language: 2, name: name, description: nil)]
        images = []
    }

    var isLocalCatalogEntry: Bool { id < 0 }

    private enum CodingKeys: String, CodingKey {
        case id, uuid, category, muscles, musclesSecondary = "muscles_secondary", equipment, translations, images
    }
}

struct WgerListResponse<T: Decodable & Sendable>: Decodable, Sendable {
    let count: Int
    let next: String?
    let results: [T]
}

actor WgerAPI {
    static let shared = WgerAPI()

    private static let decoder = JSONDecoder()

    private let session: URLSession
    private var searchCache: [String: (date: Date, results: [WgerExerciseInfo])] = [:]
    private var catalogCache: (date: Date, exercises: [WgerExerciseInfo])?
    private let searchCacheTTL: TimeInterval = 180
    private let catalogTTL: TimeInterval = 60 * 60 * 12

    init(session: URLSession = WgerAPI.makeSession()) {
        self.session = session
    }

    private static func makeSession() -> URLSession {
        let memory = 8 * 1024 * 1024
        let disk = 32 * 1024 * 1024
        let cache = URLCache(memoryCapacity: memory, diskCapacity: disk)
        let config = URLSessionConfiguration.default
        config.urlCache = cache
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.waitsForConnectivity = true
        config.timeoutIntervalForRequest = 20
        return URLSession(configuration: config)
    }

    func fetchExercisePage(limit: Int = 40, offset: Int = 0, language: Int? = nil) async throws -> WgerListResponse<WgerExerciseInfo> {
        let languageID = language ?? ExerciseCatalogLogic.preferredWgerLanguageIDs().first ?? 2
        let url = try exerciseInfoURL(
            query: [
                URLQueryItem(name: "language", value: String(languageID)),
                URLQueryItem(name: "limit", value: String(limit)),
                URLQueryItem(name: "offset", value: String(offset)),
            ]
        )
        let data = try await cachedData(for: url)
        let page = try Self.decoder.decode(WgerListResponse<WgerExerciseInfo>.self, from: data)
        return WgerListResponse(
            count: page.count,
            next: page.next,
            results: ExerciseCatalogLogic.deduplicated(page.results)
        )
    }

    func searchExercises(matching query: String, limit: Int = 25) async throws -> [WgerExerciseInfo] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard needle.count >= 2 else { return [] }

        if let cached = searchCache[needle], Date().timeIntervalSince(cached.date) < searchCacheTTL {
            return Array(cached.results.prefix(limit))
        }

        let catalog = try await exerciseCatalog()
        let ranked = ExerciseCatalogLogic.rankSearchResults(query: needle, exercises: catalog, limit: limit)
        searchCache[needle] = (Date(), ranked)
        return ranked
    }

    /// Full cached catalog for browse / hierarchical pickers.
    func loadExerciseCatalog() async throws -> [WgerExerciseInfo] {
        try await exerciseCatalog()
    }

    /// wger ignores `name__icontains`, so search runs over the full exercise catalog.
    private func exerciseCatalog() async throws -> [WgerExerciseInfo] {
        if let catalogCache, Date().timeIntervalSince(catalogCache.date) < catalogTTL {
            return catalogCache.exercises
        }
        let pageSize = 100
        let first = try await fetchExercisePage(limit: pageSize, offset: 0, language: 2)
        var collected = first.results
        let offsets = Array(stride(from: pageSize, to: max(first.count, pageSize), by: pageSize).prefix(15))
        if !offsets.isEmpty {
            let rest = await withTaskGroup(of: [WgerExerciseInfo].self) { group in
                for offset in offsets {
                    group.addTask {
                        (try? await self.fetchExercisePage(limit: pageSize, offset: offset, language: 2).results) ?? []
                    }
                }
                var pages: [[WgerExerciseInfo]] = []
                for await page in group {
                    pages.append(page)
                }
                return pages.flatMap { $0 }
            }
            collected.append(contentsOf: rest)
        }
        let catalog = ExerciseCatalogLogic.deduplicated(collected)
        catalogCache = (Date(), catalog)
        return catalog
    }

    func fetchExercise(id: Int, language: Int = 2) async throws -> WgerExerciseInfo {
        var components = URLComponents(
            url: GymBroSharedConstants.wgerBaseURL.appending(path: "/api/v2/exerciseinfo/\(id)/"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [URLQueryItem(name: "language", value: String(language))]
        guard let url = components?.url else { throw URLError(.badURL) }
        let data = try await cachedData(for: url)
        return try Self.decoder.decode(WgerExerciseInfo.self, from: data)
    }

    private func exerciseInfoURL(query: [URLQueryItem]) throws -> URL {
        var components = URLComponents(
            url: GymBroSharedConstants.wgerBaseURL.appending(path: "/api/v2/exerciseinfo/"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = query
        guard let url = components?.url else { throw URLError(.badURL) }
        return url
    }

    private func cachedData(for url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.cachePolicy = .returnCacheDataElseLoad
        if let cached = session.configuration.urlCache?.cachedResponse(for: request) {
            return cached.data
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let stored = CachedURLResponse(response: http, data: data, storagePolicy: .allowed)
        session.configuration.urlCache?.storeCachedResponse(stored, for: request)
        return data
    }
}
