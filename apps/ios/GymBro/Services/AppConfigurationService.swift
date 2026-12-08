import Foundation
import Observation

@MainActor
@Observable
final class AppConfigurationService {
    static let shared = AppConfigurationService()

    private(set) var remoteConfig: RemoteAppConfig?
    private(set) var compatibility: CompatibilityResponse?
    private(set) var lastSync: Date?
    private(set) var lastError: String?
    private(set) var requiresUpgrade = false

    private let cacheKey = "gymbro.remoteConfig.cache"
    private let cacheDateKey = "gymbro.remoteConfig.cacheDate"
    private let minimumRefreshInterval: TimeInterval = 6 * 60 * 60

    private init() {
        loadCache()
    }

    func refreshIfNeeded(force: Bool = false) async {
        if !force, let lastSync, Date().timeIntervalSince(lastSync) < minimumRefreshInterval {
            return
        }
        await refresh(force: force)
    }

    func refresh(force: Bool = false) async {
        if !force, ProcessInfo.processInfo.isLowPowerModeEnabled {
            return
        }

        do {
            async let configTask = GymBroAPIClient.shared.fetchConfig()
            async let compatibilityTask = GymBroAPIClient.shared.fetchCompatibility()
            let (config, compat) = try await (configTask, compatibilityTask)
            remoteConfig = config
            compatibility = compat
            requiresUpgrade = compat.forceUpgrade
            lastSync = Date()
            lastError = nil
            persistCache(config)
        } catch {
            lastError = String(describing: error)
        }
    }

    /// True only when remote config reports Google auth as live (not `not_configured` / planned).
    var isGoogleSignInAvailable: Bool {
        remoteConfig?.features.auth.status == "available"
    }

    var syncStatusLabel: String {
        if let lastError { return L10n.text("Offline · \(lastError)") }
        if let lastSync {
            let formatter = RelativeDateTimeFormatter()
            formatter.locale = AppLanguageController.resolvedLocale
            return L10n.text("Synced \(formatter.localizedString(for: lastSync, relativeTo: .now))")
        }
        return L10n.text("Not synced yet")
    }

    private func loadCache() {
        guard let data = UserDefaults.standard.data(forKey: cacheKey) else { return }
        let decoder = JSONDecoder()
        remoteConfig = try? decoder.decode(RemoteAppConfig.self, from: data)
        lastSync = UserDefaults.standard.object(forKey: cacheDateKey) as? Date
    }

    private func persistCache(_ config: RemoteAppConfig) {
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(config) else { return }
        UserDefaults.standard.set(data, forKey: cacheKey)
        UserDefaults.standard.set(lastSync, forKey: cacheDateKey)
    }
}
