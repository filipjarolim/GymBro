import Foundation

enum GymBroBundledShortcut {
    static let logMenuTestResource = "LogMenuTest"
    static let logMenuTestExtension = "shortcut"

    static var logMenuTestRunURL: URL? {
        let name = GymBroSharedConstants.logMenuTestShortcutName
        guard let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return nil
        }
        return URL(string: "shortcuts://run-shortcut?name=\(encoded)")
    }
}
