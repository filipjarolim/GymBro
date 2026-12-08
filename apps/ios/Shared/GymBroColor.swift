import SwiftUI
import UIKit

/// System follows the iPhone. Light and Dark pin the app.
enum GymBroAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Adaptive colors. Each pair resolves from the trait collection so lists, glass,
/// and widgets pick light/dark without per-view branching.
///
/// Text pairs clear WCAG AA 4.5:1 on card. Accent splits into text (lightens in dark)
/// vs fill (stays deep so white button labels stay ≥ 4.5:1).
enum GymBroColor {
    static let ink = pair(light: (0.078, 0.078, 0.078), dark: (0.960, 0.960, 0.970))
    static let inkSecondary = pair(light: (0.349, 0.349, 0.349), dark: (0.800, 0.800, 0.820))
    static let inkTertiary = pair(light: (0.416, 0.416, 0.416), dark: (0.700, 0.700, 0.740))

    /// Opaque home/dashboard card.
    static let card = pair(light: (1, 1, 1, 0.78), dark: (0.110, 0.110, 0.122, 1))
    static let chip = pair(light: (1, 1, 1), dark: (0.160, 0.160, 0.180))
    static let fill = pair(light: (0, 0, 0, 0.05), dark: (1, 1, 1, 0.08))
    static let track = pair(light: (0, 0, 0, 0.10), dark: (1, 1, 1, 0.14))
    static let hairline = pair(light: (0, 0, 0, 0.08), dark: (1, 1, 1, 0.12))

    static let forestWashTop = pair(light: (0.722, 0.820, 0.698), dark: (0.243, 0.420, 0.337))
    static let forestWashMid = pair(light: (0.851, 0.878, 0.820), dark: (0.141, 0.220, 0.180))
    static let tigerPlate = pair(light: (0.93, 0.90, 0.84), dark: (0.22, 0.18, 0.14))

    /// Readable accent on surfaces (lightens in dark).
    static let manAccent = pair(light: (0.216, 0.392, 0.914), dark: (0.353, 0.522, 0.988))
    static let womanAccent = pair(light: (0.808, 0.173, 0.376), dark: (0.918, 0.345, 0.525))

    /// Solid control fill — stays deep so white labels clear AA.
    static let manAccentFill = Color(red: 0.216, green: 0.392, blue: 0.914)
    static let womanAccentFill = Color(red: 0.808, green: 0.173, blue: 0.376)

    static func accent(for sex: AthleteSex) -> Color {
        switch sex {
        case .man: manAccent
        case .woman: womanAccent
        }
    }

    static func accentFill(for sex: AthleteSex) -> Color {
        switch sex {
        case .man: manAccentFill
        case .woman: womanAccentFill
        }
    }

    private static func pair(
        light: (CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat)
    ) -> Color {
        pair(light: (light.0, light.1, light.2, 1), dark: (dark.0, dark.1, dark.2, 1))
    }

    private static func pair(
        light: (CGFloat, CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat, CGFloat)
    ) -> Color {
        Color(
            uiColor: UIColor { traits in
                let t = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(red: t.0, green: t.1, blue: t.2, alpha: t.3)
            }
        )
    }
}

extension ShapeStyle where Self == Color {
    static var gymBroInk: Color { GymBroColor.ink }
    static var gymBroInkSecondary: Color { GymBroColor.inkSecondary }
    static var gymBroInkTertiary: Color { GymBroColor.inkTertiary }
    static var gymBroCard: Color { GymBroColor.card }
    static var gymBroChip: Color { GymBroColor.chip }
    static var gymBroFill: Color { GymBroColor.fill }
    static var gymBroTrack: Color { GymBroColor.track }
    static var gymBroHairline: Color { GymBroColor.hairline }
    static var gymBroTigerPlate: Color { GymBroColor.tigerPlate }
}
