import UIKit

enum BundledShortcutInstaller {
    /// Presents the signed **Log Menu Test** shortcut once so Shortcuts can install it.
    @MainActor
    static func offerLogMenuTestImportIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: GymBroSharedConstants.logMenuTestImportPromptedKey) else { return }
        guard let bundled = Bundle.main.url(
            forResource: GymBroBundledShortcut.logMenuTestResource,
            withExtension: GymBroBundledShortcut.logMenuTestExtension
        ) else {
            return
        }

        UserDefaults.standard.set(true, forKey: GymBroSharedConstants.logMenuTestImportPromptedKey)

        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("LogMenuTest.shortcut", isDirectory: false)

        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: bundled, to: destination)
            UIApplication.shared.open(destination)
        } catch {
            UserDefaults.standard.set(false, forKey: GymBroSharedConstants.logMenuTestImportPromptedKey)
        }
    }

    @MainActor
    static func importLogMenuTestAgain() {
        UserDefaults.standard.set(false, forKey: GymBroSharedConstants.logMenuTestImportPromptedKey)
        offerLogMenuTestImportIfNeeded()
    }
}
