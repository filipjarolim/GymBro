import Foundation
import os

enum WorkoutPersistenceLog {
    private static let logger = Logger(subsystem: GymBroManifest.bundleIdentifier, category: "persistence")

    static func loadFailed(fileName: String, error: Error) {
        logger.error("Failed to decode \(fileName, privacy: .public): \(String(describing: error), privacy: .public)")
    }

    static func saveFailed(fileName: String) {
        logger.error("Failed to encode or write \(fileName, privacy: .public)")
    }

    static func appGroupUnavailable() {
        logger.warning("App Group container unavailable — using Documents fallback (widgets/intents may not sync).")
    }
}
