import Foundation

struct EntitlementsSnapshot: Codable, Sendable, Equatable {
    struct Products: Codable, Sendable, Equatable {
        var proMonthly: String
        var proYearly: String
    }

    var tier: GymBroSubscriptionTier
    var enforcement: Bool
    var entitlements: [String]
    var limits: [String: Int]
    var source: String
    var expiresAt: Date?
    var refreshedAt: Date
    var products: Products

    static let offlineFree = EntitlementsSnapshot(
        tier: .free,
        enforcement: false,
        entitlements: GymBroEntitlement.allCases.filter(\.isCoreFree).map(\.rawValue),
        limits: [
            GymBroEntitlementLimit.broMessagesPerWeek.rawValue: 25,
            GymBroEntitlementLimit.historyDays.rawValue: 180,
        ],
        source: "offline",
        expiresAt: nil,
        refreshedAt: .distantPast,
        products: Products(
            proMonthly: GymBroManifest.Product.proMonthly,
            proYearly: GymBroManifest.Product.proYearly
        )
    )

    var entitlementSet: Set<String> {
        Set(entitlements)
    }
}
