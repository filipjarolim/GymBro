import Foundation
import ObjectiveC
import Observation
import SwiftUI

/// Languages GymBro ships. Add a case, its `nativeName`, and translations in
/// `Localizable.xcstrings` (same locale code). `.system` follows the iPhone
/// and falls back to English when that language is not shipped yet.
enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case en
    case cs

    var id: String { rawValue }

    /// Endonym shown in the picker. Not translated, so the language is recognizable.
    var nativeName: String {
        switch self {
        case .system: "System"
        case .en: "English"
        case .cs: "Čeština"
        }
    }

    static var shipped: [AppLanguage] {
        allCases.filter { $0 != .system }
    }

    var catalogCode: String? {
        switch self {
        case .system: nil
        case .en, .cs: rawValue
        }
    }
}

enum AppLanguageController {
    private static let storageKey = "gymbro.language"

    static var preference: AppLanguage {
        let raw = UserDefaults.gymBro.string(forKey: storageKey) ?? ""
        return AppLanguage(rawValue: raw) ?? .system
    }

    /// Locale used for strings, dates, and numbers.
    static var resolvedLocale: Locale {
        Locale(identifier: resolvedCode)
    }

    static var resolvedCode: String {
        switch preference {
        case .system:
            deviceCode ?? "en"
        case .en, .cs:
            preference.catalogCode ?? "en"
        }
    }

    static func bootstrap() {
        BundleLocalization.install()
        apply(preference)
    }

    static func update(_ preference: AppLanguage) {
        for defaults in UserDefaults.gymBroStores {
            defaults.set(preference.rawValue, forKey: storageKey)
        }
        apply(preference)
    }

    private static var deviceCode: String? {
        let supported = Set(AppLanguage.shipped.compactMap(\.catalogCode))
        for identifier in Locale.preferredLanguages {
            let locale = Locale(identifier: identifier)
            if let code = locale.language.languageCode?.identifier, supported.contains(code) {
                return code
            }
        }
        return nil
    }

    private static func apply(_ preference: AppLanguage) {
        let code: String? = switch preference {
        case .system: nil
        default: preference.catalogCode
        }
        BundleLocalization.languageCode = code
        if let code {
            UserDefaults.standard.set([code], forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        }
    }
}

enum L10n {
    static func text(_ value: String.LocalizationValue) -> String {
        String(localized: value, locale: AppLanguageController.resolvedLocale)
    }

    /// Runtime English key, for values that are not string literals (template names).
    static func text(key: String) -> String {
        var resource = LocalizedStringResource(stringLiteral: key)
        resource.locale = AppLanguageController.resolvedLocale
        return String(localized: resource)
    }
}

@MainActor
@Observable
final class LanguageStore {
    static let shared = LanguageStore()

    var preference: AppLanguage {
        didSet {
            guard preference != oldValue else { return }
            AppLanguageController.update(preference)
            layoutID = UUID()
        }
    }

    private(set) var layoutID = UUID()

    var locale: Locale { AppLanguageController.resolvedLocale }

    private init() {
        AppLanguageController.bootstrap()
        preference = AppLanguageController.preference
    }
}

struct LanguageMenu: View {
    @Environment(LanguageStore.self) private var language

    var body: some View {
        Menu {
            Picker("Language", selection: Bindable(language).preference) {
                Text("System").tag(AppLanguage.system)
                ForEach(AppLanguage.shipped) { item in
                    Text(verbatim: item.nativeName).tag(item)
                }
            }
        } label: {
            Image(systemName: "globe")
                .font(.body.weight(.semibold))
                .padding(10)
                .glassEffect(.regular, in: .circle)
        }
        .accessibilityLabel("Language")
    }
}

/// Redirects `Bundle.main` lookups to the selected String Catalog locale so
/// SwiftUI literals (`Text("Home")`) follow the in-app language.
extension View {
    func gymBroLocale() -> some View {
        environment(\.locale, AppLanguageController.resolvedLocale)
    }
}

/// Redirects `Bundle.main` lookups to the selected String Catalog locale so
/// SwiftUI literals (`Text("Home")`) follow the in-app language.
private enum BundleLocalization {
    nonisolated(unsafe) static var languageCode: String?
    private nonisolated(unsafe) static var installed = false
    private nonisolated(unsafe) static var lprojCache: [String: Bundle] = [:]
    private static let lock = NSLock()
    private typealias LocalizeIMP = @convention(c) (AnyObject, Selector, NSString, NSString?, NSString?) -> NSString
    private typealias ModernIMP = @convention(c) (AnyObject, Selector, NSString, NSString?, NSString?, NSArray) -> NSString
    private nonisolated(unsafe) static var originalLocalize: LocalizeIMP?
    private nonisolated(unsafe) static var originalModern: ModernIMP?

    static func install() {
        guard !installed else { return }
        installed = true
        swizzleLegacy()
        swizzleModern()
    }

    private static func lproj(for code: String) -> Bundle? {
        if let cached = lprojCache[code] { return cached }
        guard let path = Bundle.main.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else { return nil }
        lprojCache[code] = bundle
        return bundle
    }

    /// Caller holds `lock`.
    private static func bundleForMainLookup(of object: AnyObject) -> Bundle? {
        guard let code = languageCode, (object as? Bundle) === Bundle.main else { return nil }
        return lproj(for: code)
    }

    private static func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    private static func swizzleLegacy() {
        let selector = #selector(Bundle.localizedString(forKey:value:table:))
        guard let method = class_getInstanceMethod(Bundle.self, selector) else { return }
        originalLocalize = unsafeBitCast(method_getImplementation(method), to: LocalizeIMP.self)
        let block: @convention(block) (AnyObject, NSString, NSString?, NSString?) -> NSString = { object, key, value, table in
            guard let original = originalLocalize else { return key }
            let target = withLock { bundleForMainLookup(of: object) } ?? object
            return original(target, selector, key, value, table)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
    }

    private static func swizzleModern() {
        let selector = NSSelectorFromString("localizedStringForKey:value:table:localizations:")
        guard let method = class_getInstanceMethod(Bundle.self, selector) else { return }
        originalModern = unsafeBitCast(method_getImplementation(method), to: ModernIMP.self)
        let block: @convention(block) (AnyObject, NSString, NSString?, NSString?, NSArray) -> NSString = { object, key, value, table, localizations in
            guard let original = originalModern else { return key }
            let forced = withLock { languageCode }
            if let forced, (object as? Bundle) === Bundle.main {
                return original(object, selector, key, value, table, [forced] as NSArray)
            }
            return original(object, selector, key, value, table, localizations)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
    }
}
