import SwiftUI

/// Sex-based accent. Feature screens read this token; they do not branch on sex to paint.
/// Text accents adapt for dark mode; fills stay deep for white labels.
enum GymBroPalette {
    static let manAccent = GymBroColor.manAccent
    static let womanAccent = GymBroColor.womanAccent

    static func accent(for sex: AthleteSex) -> Color {
        GymBroColor.accent(for: sex)
    }

    static func accentFill(for sex: AthleteSex) -> Color {
        GymBroColor.accentFill(for: sex)
    }
}

extension EnvironmentValues {
    @Entry var gymBroAccent: Color = GymBroPalette.manAccent
    @Entry var gymBroAccentFill: Color = GymBroColor.manAccentFill
}

/// Resolves to the accent installed by `gymBroChrome(for:)`.
struct GymBroAccentStyle: ShapeStyle {
    enum Role {
        case text
        case fill
    }

    var opacity: Double = 1
    var gradient = false
    var role: Role = .text

    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        let base = role == .fill ? environment.gymBroAccentFill : environment.gymBroAccent
        let color = base.opacity(opacity)
        if gradient {
            return AnyShapeStyle(color.gradient)
        }
        return AnyShapeStyle(color)
    }
}

extension ShapeStyle where Self == GymBroAccentStyle {
    static var gymBroAccent: GymBroAccentStyle { GymBroAccentStyle() }
    static var gymBroAccentGradient: GymBroAccentStyle { GymBroAccentStyle(gradient: true) }
    static var gymBroAccentFill: GymBroAccentStyle { GymBroAccentStyle(role: .fill) }

    static func gymBroAccent(opacity: Double) -> GymBroAccentStyle {
        GymBroAccentStyle(opacity: opacity)
    }
}

extension View {
    /// Installs the accent for this tree and tints controls the same way.
    /// `nil` stays neutral so the sex chooser is not biased toward one palette.
    func gymBroChrome(for sex: AthleteSex?) -> some View {
        let text = sex.map(GymBroPalette.accent(for:)) ?? Color.primary
        let fill = sex.map(GymBroPalette.accentFill(for:)) ?? Color.accentColor
        return environment(\.gymBroAccent, text)
            .environment(\.gymBroAccentFill, fill)
            .tint(fill)
    }
}
