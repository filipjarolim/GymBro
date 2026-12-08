import Foundation

struct RemoteAppConfig: Codable, Sendable {
    struct Features: Codable, Sendable {
        let auth: FeatureFlag
        let sync: FeatureFlag
        let monetization: MonetizationFlag
    }

    struct FeatureFlag: Codable, Sendable {
        let status: String
    }

    struct MonetizationFlag: Codable, Sendable {
        let status: String
        let enforcement: Bool?
        let models: [String]?
    }

    struct MonetizationCatalog: Codable, Sendable {
        struct Products: Codable, Sendable {
            let proMonthly: String
            let proYearly: String
        }

        struct Plan: Codable, Sendable {
            let entitlements: [String]
            let limits: [String: Int]
        }

        let products: Products
        let plans: [String: Plan]
    }

    let schemaVersion: Int
    let product: ProductInfo
    let compatibility: CompatibilityInfo
    let features: Features
    let monetization: MonetizationCatalog?

    struct ProductInfo: Codable, Sendable {
        let name: String
        let bundleIdentifier: String
        let slug: String?
        let tagline: String?
        let appGroupIdentifier: String?
    }

    struct CompatibilityInfo: Codable, Sendable {
        let minIOS: String
        let minAndroid: String?
        let minAPIVersion: String
        let supportedAPIVersions: [String]?
    }
}

struct CompatibilityResponse: Decodable, Sendable {
    let minIOS: String
    let minAndroid: String?
    let minAPIVersion: String
    let supportedAPIVersions: [String]
    let forceUpgrade: Bool
}

enum GymBroAPIError: Error {
    case invalidURL
    case httpStatus(Int)
    case decoding(Error)
}

/// Low-level HTTP client for GymBro backend (Vercel). Uses ephemeral session to reduce cache/battery impact for rare config fetches.
actor GymBroAPIClient {
    static let shared = GymBroAPIClient()

    private let session: URLSession
    private let decoder: JSONDecoder

    init(session: URLSession = GymBroAPIClient.makeSession()) {
        self.session = session
        self.decoder = JSONDecoder()
    }

    private static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }

    func baseURL() -> URL {
        #if DEBUG
        if let override = UserDefaults.standard.string(forKey: "gymbro.apiBaseURL"),
           let url = URL(string: override),
           let scheme = url.scheme?.lowercased(),
           scheme == "https" || scheme == "http" {
            return url
        }
        #endif
        return GymBroManifest.defaultAPIBaseURL
    }

    func fetchConfig() async throws -> RemoteAppConfig {
        try await get(GymBroManifest.APIRoute.config, as: RemoteAppConfig.self)
    }

    func fetchCompatibility() async throws -> CompatibilityResponse {
        try await get(GymBroManifest.APIRoute.compatibility, as: CompatibilityResponse.self)
    }

    func fetchEntitlements(token: String? = nil) async throws -> EntitlementsSnapshot {
        try await get(
            GymBroManifest.APIRoute.entitlements,
            as: EntitlementsSnapshot.self,
            token: token,
            dateDecoding: true
        )
    }

    func pingHealth() async throws -> Bool {
        struct Health: Decodable { let ok: Bool }
        let health = try await get(GymBroManifest.APIRoute.health, as: Health.self)
        return health.ok
    }

    private func get<T: Decodable>(
        _ path: String,
        as type: T.Type,
        token: String? = nil,
        dateDecoding: Bool = false
    ) async throws -> T {
        let base = baseURL()
        guard let url = URL(string: path, relativeTo: base) else { throw GymBroAPIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("\(GymBroManifest.productName)/1.0", forHTTPHeaderField: "User-Agent")
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw GymBroAPIError.httpStatus(-1) }
        guard (200 ... 299).contains(http.statusCode) else { throw GymBroAPIError.httpStatus(http.statusCode) }

        do {
            if dateDecoding {
                return try decodeWithISO8601(T.self, from: data)
            }
            return try decoder.decode(T.self, from: data)
        } catch {
            throw GymBroAPIError.decoding(error)
        }
    }

    private func decodeWithISO8601<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            if let date = fractional.date(from: value) ?? plain.date(from: value) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date")
        }
        return try decoder.decode(T.self, from: data)
    }
}
