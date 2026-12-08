import Foundation
import UserNotifications

enum WorkoutNotificationBridge {
    private static let restIdentifier = "com.gymbro.rest.complete"
    static let restCategory = "GYMBRO_REST_COMPLETE"

    enum Action {
        static let openWorkout = "OPEN_WORKOUT"
        static let skipRest = "SKIP_REST"
        static let logSet = "LOG_SET"
    }

    static func scheduleRestCompletion(
        at date: Date,
        exerciseName: String,
        nextReps: Int? = nil,
        nextWeightKg: Double? = nil
    ) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [restIdentifier])
        registerCategoriesIfNeeded()

        let content = UNMutableNotificationContent()
        content.title = L10n.text("Rest complete")
        content.subtitle = exerciseName
        content.body = restBody(exerciseName: exerciseName, nextReps: nextReps, nextWeightKg: nextWeightKg)
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.threadIdentifier = "gymbro.workout"
        content.categoryIdentifier = restCategory
        content.userInfo = [
            "url": LiveActivityUpdater.workoutDeepLink.absoluteString,
            "exerciseName": exerciseName,
        ]

        let interval = max(1, date.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        center.add(UNNotificationRequest(identifier: restIdentifier, content: content, trigger: trigger))
    }

    static func cancelRestNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [restIdentifier])
    }

    /// Handles Skip Rest / Log Set from the rest banner without opening the app.
    @discardableResult
    static func handleRestAction(_ actionIdentifier: String) -> Bool {
        switch actionIdentifier {
        case Action.skipRest:
            WorkoutSessionService.skipRest()
            return true
        case Action.logSet:
            _ = try? WorkoutSessionService.logCurrentSet(limb: .bilateral)
            return true
        default:
            return false
        }
    }

    private static func registerCategoriesIfNeeded() {
        let skip = UNNotificationAction(
            identifier: Action.skipRest,
            title: L10n.text("Skip rest"),
            options: [],
            icon: UNNotificationActionIcon(systemImageName: "forward.fill")
        )
        let log = UNNotificationAction(
            identifier: Action.logSet,
            title: L10n.text("Log set"),
            options: [],
            icon: UNNotificationActionIcon(systemImageName: "checkmark.circle.fill")
        )
        let open = UNNotificationAction(
            identifier: Action.openWorkout,
            title: L10n.text("Open workout"),
            options: [.foreground],
            icon: UNNotificationActionIcon(systemImageName: "figure.strengthtraining.traditional")
        )
        let category = UNNotificationCategory(
            identifier: restCategory,
            actions: [skip, log, open],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    private static func restBody(exerciseName: String, nextReps: Int?, nextWeightKg: Double?) -> String {
        guard let nextReps else {
            return L10n.text("Back to \(exerciseName)")
        }
        let load = WorkoutActivityAttributes.ContentState.formatLoad(weightKg: nextWeightKg, reps: nextReps)
        return L10n.text("Next \(load)")
    }
}
