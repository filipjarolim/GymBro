import Foundation
import Observation

@MainActor
@Observable
final class EntitlementStore {
    private(set) var snapshot: EntitlementsSnapshot = .offlineFree
    private(set) var lastError: String?
    private(set) var isRefreshing = false

    private let cacheKey = "gymbro.entitlements.snapshot"
    private let debugTierKey = "gymbro.entitlements.debugTier"
    private let minimumRefreshInterval: TimeInterval = 15 * 60
    private var lastSync: Date?

    init() {
        loadCache()
    }

    var tier: GymBroSubscriptionTier { snapshot.tier }
    var enforcement: Bool { snapshot.enforcement }
    var isPro: Bool { snapshot.tier == .pro }

    func allows(_ entitlement: GymBroEntitlement) -> Bool {
        if !snapshot.enforcement { return true }
        #if DEBUG
        if let forced = debugForcedTierAllows(entitlement) { return forced }
        #endif
        return snapshot.entitlementSet.contains(entitlement.rawValue)
    }

    /// `nil` = unlimited (or enforcement off).
    func limit(_ key: GymBroEntitlementLimit) -> Int? {
        if !snapshot.enforcement { return nil }
        guard let value = snapshot.limits[key.rawValue] else { return nil }
        return value == GymBroEntitlementLimit.unlimited ? nil : value
    }

    func canSendBroMessage() -> Bool {
        guard allows(.broAIChat) else { return false }
        guard let cap = limit(.broMessagesPerWeek) else { return true }
        return BroMessageQuota.messagesUsedThisWeek() < cap
    }

    /// Count only while enforcement is live — don’t burn free quota during preview.
    func noteBroMessageSent() {
        guard snapshot.enforcement else { return }
        BroMessageQuota.recordSend()
    }

    func broMessagesRemaining() -> Int? {
        BroMessageQuota.remaining(limit: limit(.broMessagesPerWeek))
    }

    /// Profile label — celebrate Free; don’t brand soft launch as “Preview”.
    var tierLabel: String {
        if isPro, snapshot.enforcement { return L10n.text("Pro") }
        return L10n.text("Free")
    }

    /// One-line membership blurb under Profile.
    var membershipBlurb: String {
        if isPro, snapshot.enforcement {
            return L10n.text("Unlimited Bro chat & insights")
        }
        return L10n.text("Full logging · Bro on Home")
    }

    /// Catalog free limits for UI copy when enforcement is off (`limit` returns nil).
    var catalogFreeHistoryDays: Int {
        snapshot.limits[GymBroEntitlementLimit.historyDays.rawValue]
            ?? EntitlementsSnapshot.offlineFree.limits[GymBroEntitlementLimit.historyDays.rawValue]
            ?? 180
    }

    var catalogFreeBroMessages: Int {
        snapshot.limits[GymBroEntitlementLimit.broMessagesPerWeek.rawValue]
            ?? EntitlementsSnapshot.offlineFree.limits[GymBroEntitlementLimit.broMessagesPerWeek.rawValue]
            ?? 25
    }

    func historyCutoffDate() -> Date? {
        guard let days = limit(.historyDays) else { return nil }
        return Calendar.current.date(byAdding: .day, value: -days, to: .now)
    }

    func refreshIfNeeded(force: Bool = false, token: String? = nil) async {
        if !force, let lastSync, Date().timeIntervalSince(lastSync) < minimumRefreshInterval {
            return
        }
        await refresh(token: token)
    }

    func refresh(token: String? = nil) async {
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let remote = try await GymBroAPIClient.shared.fetchEntitlements(token: token)
            snapshot = remote
            lastSync = Date()
            lastError = nil
            persistCache(remote)
        } catch {
            lastError = String(describing: error)
        }
    }

    #if DEBUG
    func debugForceTier(_ tier: GymBroSubscriptionTier?) {
        if let tier {
            UserDefaults.standard.set(tier.rawValue, forKey: debugTierKey)
        } else {
            UserDefaults.standard.removeObject(forKey: debugTierKey)
        }
    }

    private func debugForcedTierAllows(_ entitlement: GymBroEntitlement) -> Bool? {
        guard let raw = UserDefaults.standard.string(forKey: debugTierKey),
              let tier = GymBroSubscriptionTier(rawValue: raw)
        else { return nil }
        switch tier {
        case .pro: return true
        case .free: return entitlement.isCoreFree
        }
    }
    #endif

    private func loadCache() {
        guard let data = UserDefaults.standard.data(forKey: cacheKey) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let cached = try? decoder.decode(EntitlementsSnapshot.self, from: data) {
            snapshot = cached
        }
    }

    private func persistCache(_ snapshot: EntitlementsSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        UserDefaults.standard.set(data, forKey: cacheKey)
    }
}
