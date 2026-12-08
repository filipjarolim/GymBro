import SwiftUI

/// Glass buttons use non-interactive glass so taps register immediately (interactive glass delays recognition).
struct GymBroGlassButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = GymBroSpacing.Radius.card
    var verticalPadding: CGFloat = GymBroSpacing.lg
    var minHeight: CGFloat = 48

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.vertical, verticalPadding)
            .padding(.horizontal, GymBroSpacing.sm)
            .frame(maxWidth: .infinity)
            .frame(minHeight: minHeight)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.94 : 1)
            .animation(GymBroMotion.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed {
                    GymBroHaptics.softImpact()
                }
            }
    }
}

struct GymBroGlassCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, GymBroSpacing.lg)
            .padding(.vertical, 10)
            .frame(minHeight: 40)
            .contentShape(Capsule())
            .glassEffect(.regular, in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(GymBroMotion.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { GymBroHaptics.selection() }
            }
    }
}

struct GymBroPressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.vertical, GymBroSpacing.sm)
            .padding(.horizontal, GymBroSpacing.xxs)
            .frame(minHeight: GymBroSpacing.Screen.tapTarget)
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(GymBroMotion.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { GymBroHaptics.lightImpact() }
            }
    }
}

extension ButtonStyle where Self == GymBroGlassButtonStyle {
    static var gymBroGlass: GymBroGlassButtonStyle { GymBroGlassButtonStyle() }

    /// Slim glass actions for dense toolbars (active workout bottom bar).
    static var gymBroGlassCompact: GymBroGlassButtonStyle {
        GymBroGlassButtonStyle(
            cornerRadius: GymBroSpacing.Radius.control,
            verticalPadding: 0,
            minHeight: 36
        )
    }
}

extension ButtonStyle where Self == GymBroPressableStyle {
    static var gymBro: GymBroPressableStyle { GymBroPressableStyle() }
}

extension ButtonStyle where Self == GymBroGlassCapsuleButtonStyle {
    static var gymBroCapsule: GymBroGlassCapsuleButtonStyle { GymBroGlassCapsuleButtonStyle() }
}

struct GymBroGlassChip: View {
    let title: String
    let systemImage: String
    var isSelected: Bool = false

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, GymBroSpacing.sm)
            .glassEffect(.regular, in: .capsule)
            .foregroundStyle(isSelected ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.primary))
    }
}

extension View {
    /// Ensures at least ~44pt tap area without changing visual layout much.
    func gymBroTapTarget(minHeight: CGFloat = GymBroSpacing.Screen.tapTarget) -> some View {
        frame(minHeight: minHeight)
            .contentShape(Rectangle())
    }
}
