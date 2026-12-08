import Foundation

/// Stable entitlement IDs — keep in sync with `packages/contracts/metadata.json`.
enum GymBroEntitlement: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case workoutTracking
    case foodDiary
    case supplements
    case basicJournal
    case broPresence
    case broAIChat
    case advancedInsights
    case unlimitedHistory
    case dataExport
    case cloudSync

    var id: String { rawValue }

    var isCoreFree: Bool {
        switch self {
        case .workoutTracking, .foodDiary, .supplements, .basicJournal, .broPresence:
            true
        default:
            false
        }
    }
}

enum GymBroEntitlementLimit: String, Codable, Sendable, Hashable {
    case broMessagesPerWeek
    case historyDays

    /// `-1` means unlimited in the catalog.
    static let unlimited = -1
}

enum GymBroSubscriptionTier: String, Codable, Sendable, Hashable {
    case free
    case pro
}
