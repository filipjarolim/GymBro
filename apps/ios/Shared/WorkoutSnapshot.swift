import Foundation
import WidgetKit

struct WorkoutSnapshot: Codable, Sendable, Equatable {
    var lastWorkoutTitle: String
    var streakDays: Int

    static var placeholder: WorkoutSnapshot {
        WorkoutSnapshot(lastWorkoutTitle: L10n.text("No workout yet"), streakDays: 0)
    }

    static func load() -> WorkoutSnapshot {
        if let group = UserDefaults(suiteName: GymBroSharedConstants.appGroupID),
           group.object(forKey: GymBroSharedConstants.lastWorkoutTitleKey) != nil
        {
            return load(from: group)
        }
        return load(from: .standard)
    }

    static func load(from defaults: UserDefaults) -> WorkoutSnapshot {
        WorkoutSnapshot(
            lastWorkoutTitle: defaults.string(forKey: GymBroSharedConstants.lastWorkoutTitleKey) ?? placeholder.lastWorkoutTitle,
            streakDays: defaults.integer(forKey: GymBroSharedConstants.streakDaysKey)
        )
    }

    mutating func commit() {
        save()
        WidgetCenter.shared.reloadAllTimelines()
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: GymBroNotifications.workoutDidChange, object: nil)
        }
    }

    func save() {
        for defaults in UserDefaults.gymBroStores {
            defaults.set(lastWorkoutTitle, forKey: GymBroSharedConstants.lastWorkoutTitleKey)
            defaults.set(streakDays, forKey: GymBroSharedConstants.streakDaysKey)
        }
    }
}

extension UserDefaults {
    /// App Group when available; always includes `.standard` so dev builds without entitlements still persist.
    static var gymBroStores: [UserDefaults] {
        var stores: [UserDefaults] = [.standard]
        if let group = UserDefaults(suiteName: GymBroSharedConstants.appGroupID) {
            stores.insert(group, at: 0)
        }
        return stores
    }

    static var gymBro: UserDefaults {
        UserDefaults(suiteName: GymBroSharedConstants.appGroupID) ?? .standard
    }
}
