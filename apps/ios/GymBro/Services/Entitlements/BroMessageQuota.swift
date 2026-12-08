import Foundation

/// Local weekly Bro message counter (real sends). Limits apply only when enforcement is on.
enum BroMessageQuota {
    private static let countKey = "gymbro.entitlements.broMessages.count"
    private static let weekKey = "gymbro.entitlements.broMessages.week"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: GymBroSharedConstants.appGroupID) ?? .standard
    }

    private static var weekStamp: String {
        let week = Calendar.current.component(.weekOfYear, from: .now)
        let year = Calendar.current.component(.yearForWeekOfYear, from: .now)
        return "\(year)-W\(week)"
    }

    static func messagesUsedThisWeek() -> Int {
        rotateIfNeeded()
        return defaults.integer(forKey: countKey)
    }

    static func recordSend() {
        rotateIfNeeded()
        defaults.set(messagesUsedThisWeek() + 1, forKey: countKey)
    }

    static func remaining(limit: Int?) -> Int? {
        guard let limit, limit != GymBroEntitlementLimit.unlimited else { return nil }
        return max(0, limit - messagesUsedThisWeek())
    }

    private static func rotateIfNeeded() {
        let stamp = weekStamp
        if defaults.string(forKey: weekKey) != stamp {
            defaults.set(stamp, forKey: weekKey)
            defaults.set(0, forKey: countKey)
        }
    }
}
