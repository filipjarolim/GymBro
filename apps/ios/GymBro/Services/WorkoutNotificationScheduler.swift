import Foundation
import UserNotifications

enum WorkoutNotificationScheduler {
    private static let restIdentifier = "com.gymbro.rest.complete"
    private static let workoutReminderIdentifier = "com.gymbro.workout.reminder"

    static func requestAuthorizationIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    static func scheduleRestCompletion(
        at date: Date,
        exerciseName: String,
        nextReps: Int? = nil,
        nextWeightKg: Double? = nil
    ) {
        WorkoutNotificationBridge.scheduleRestCompletion(
            at: date,
            exerciseName: exerciseName,
            nextReps: nextReps,
            nextWeightKg: nextWeightKg
        )
    }

    static func cancelRestNotification() {
        WorkoutNotificationBridge.cancelRestNotification()
    }

    static func cancelWorkoutReminders() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(workoutReminderIdentifier) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    static func scheduleWorkoutReminder(hour: Int, minute: Int, weekdays: [Int]) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [workoutReminderIdentifier])

        for weekday in weekdays {
            var date = DateComponents()
            date.hour = hour
            date.minute = minute
            date.weekday = weekday

            let content = UNMutableNotificationContent()
            content.title = "GymBro"
            content.body = L10n.text("Time to train.")
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
            let id = "\(workoutReminderIdentifier).\(weekday)"
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}
