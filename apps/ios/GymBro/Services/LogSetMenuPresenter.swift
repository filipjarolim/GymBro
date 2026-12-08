import AppIntents
import UIKit

enum LogSetMenuPresenter {
    /// Opens `shortcuts://run-shortcut` for the GymBro Log Set shortcut (Choose from Menu).
    @MainActor
    @discardableResult
    static func openShortcutsMenu() -> Bool {
        let name = GymBroSharedConstants.logSetShortcutName
        guard let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "shortcuts://run-shortcut?name=\(encoded)")
        else {
            return false
        }
        guard UIApplication.shared.canOpenURL(url) else { return false }
        UIApplication.shared.open(url)
        return true
    }

    /// Control Center / quick action: run the Shortcuts menu (handled in `GymBroRootView`).
    @MainActor
    static func presentShortcutsMenuOnly() {
        NotificationCenter.default.post(name: GymBroNotifications.openLogSetShortcut, object: nil)
    }

    @MainActor
    static func consumePendingOpenIfNeeded() {
        guard UserDefaults.gymBro.bool(forKey: GymBroSharedConstants.pendingOpenLogSetShortcutKey) else { return }
        clearPendingOpenFlag()
        presentShortcutsMenuOnly()
    }

    @MainActor
    static func clearPendingOpenFlag() {
        UserDefaults.gymBro.set(false, forKey: GymBroSharedConstants.pendingOpenLogSetShortcutKey)
    }

    /// When the shortcut is not installed (e.g. manual Shortcuts action).
    @MainActor
    static func presentWithFallback() {
        if openShortcutsMenu() { return }
        runAppIntentMenu()
    }

    @MainActor
    private static func runAppIntentMenu() {
        Task {
            do {
                _ = try await LogSetMenuIntent().perform()
            } catch {
                NotificationCenter.default.post(name: GymBroNotifications.showLogSetMenu, object: nil)
            }
        }
    }
}
