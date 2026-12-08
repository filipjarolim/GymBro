import Foundation

enum GymBroNotifications {
    static let workoutDidChange = Notification.Name("com.gymbro.workoutDidChange")
    static let openTrainerTab = Notification.Name("com.gymbro.openTrainerTab")
    /// Bro companion chat tab (same destination as `openTrainerTab`).
    static let openBroTab = openTrainerTab
    static let openFoodTab = Notification.Name("com.gymbro.openFoodTab")
    static let openJournalTab = Notification.Name("com.gymbro.openJournalTab")
    static let openSupplements = Notification.Name("com.gymbro.openSupplements")
    static let startAppTour = Notification.Name("com.gymbro.startAppTour")
    /// Legacy name — routes to the Bro tab.
    static let openSearchTab = openBroTab
    static let beginQuickWorkout = Notification.Name("com.gymbro.beginQuickWorkout")
    static let openActiveWorkout = Notification.Name("com.gymbro.openActiveWorkout")
    static let openLogSetShortcut = Notification.Name("com.gymbro.openLogSetShortcut")
    static let showLogSetMenu = Notification.Name("com.gymbro.showLogSetMenu")

    enum UserInfoKey {
        static let foodSection = "foodSection"
        static let supplementID = "supplementID"
    }
}
