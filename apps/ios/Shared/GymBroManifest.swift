import Foundation

/// GENERATED from packages/contracts/metadata.json — run `node packages/contracts/scripts/generate-manifests.mjs`.
enum GymBroManifest {
    static let schemaVersion = 1
    static let productName = "GymBro"
    static let bundleIdentifier = "com.filipjarolim.GymBro"
    static let applicationId = "com.filipjarolim.gymbro"
    static let appGroupIdentifier = "group.com.filipjarolim.gymbro"

    static let minIOS = "26.0"
    static let minAndroid = "26"
    static let minAPIVersion = "1.0.0"
    static let supportedAPIVersions = ["1.0.0"]

    /// Production web/API host (Vercel). DEBUG-only override: UserDefaults `gymbro.apiBaseURL`.
    static let defaultAPIBaseURL = URL(string: "https://web-one-opal-24.vercel.app")!

    enum APIRoute {
        static let health = "/api/health"
        static let config = "/api/v1/config"
        static let compatibility = "/api/v1/compatibility"
        static let authSession = "/api/v1/auth/session"
        static let googleStart = "/api/v1/auth/google/start"
        static let googleCallback = "/api/v1/auth/google/callback"
        static let googleFinish = "/api/v1/auth/google/finish"
        static let me = "/api/v1/me"
        static let entitlements = "/api/v1/entitlements"
        static let appleSubscriptionVerify = "/api/v1/subscriptions/apple/verify"
        static let socialOverview = "/api/v1/social/overview"
        static let socialInvites = "/api/v1/social/invites"
        static let socialInviteRedeem = "/api/v1/social/invites/redeem"
        static let socialActivities = "/api/v1/social/activities"
        static let socialConversations = "/api/v1/social/conversations"
        static let foodSearch = "/api/v1/food/search"

        static func socialLink(_ id: UUID) -> String {
            "/api/v1/social/links/\(id.uuidString.lowercased())"
        }

        static func socialMessages(_ id: UUID) -> String {
            "/api/v1/social/conversations/\(id.uuidString.lowercased())/messages"
        }
    }

    /// Placeholder StoreKit product IDs — not sold until monetization launches.
    enum Product {
        static let proMonthly = "com.filipjarolim.GymBro.pro.monthly"
        static let proYearly = "com.filipjarolim.GymBro.pro.yearly"
        static let all: [String] = [proMonthly, proYearly]
    }
}
