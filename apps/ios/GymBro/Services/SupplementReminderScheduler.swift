import Foundation
import UserNotifications

enum SupplementReminderScheduler {
    private static let prefix = "com.gymbro.supplement."

    static func reschedule(all supplements: [Supplement]) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let stale = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: stale)

            for item in supplements where item.isActive && item.remindersEnabled {
                for time in item.reminderTimes {
                    schedule(item: item, time: time)
                }
            }
        }
    }

    private static func schedule(item: Supplement, time: SupplementReminderTime) {
        let content = UNMutableNotificationContent()
        content.title = "GymBro"
        content.body = L10n.text("Time for \(item.name) · \(item.doseLabel)")
        content.sound = .default
        content.userInfo = [
            GymBroNotifications.UserInfoKey.foodSection: "supplements",
            GymBroNotifications.UserInfoKey.supplementID: item.id.uuidString,
        ]

        let trigger = UNCalendarNotificationTrigger(dateMatching: time.dateComponents, repeats: true)
        let id = SupplementAdherence.reminderIdentifier(supplementID: item.id, time: time)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        )
    }

    static func cancelAll() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
