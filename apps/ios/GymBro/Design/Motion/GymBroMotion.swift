import SwiftUI

/// Shared animation presets — use instead of ad-hoc spring/snappy values.
enum GymBroMotion {
    static let press = Animation.spring(response: 0.22, dampingFraction: 0.78)
    /// Two-phase forest home: ground with the tiger, then up into the canopy.
    static let phase = Animation.snappy(duration: 0.32, extraBounce: 0)
    /// Tab bar chrome (e.g. accent) — keep snappy.
    static let tab = Animation.snappy
    /// Main tab content switch — soft spring, no snap.
    static let tabSwitch = Animation.spring(response: 0.52, dampingFraction: 0.92)
    /// Chat scroll / chrome — see `GymBroChatMotion` for the full math set.
    static let chat = GymBroChatMotion.chrome
    /// New bubble insert — critically damped (no overshoot).
    static let chatInsert = GymBroChatMotion.insert
    /// Chip / jump-button press feedback.
    static let chatPress = GymBroChatMotion.pressDown
    /// Typing dots / title pulse.
    static let chatPulse = GymBroChatMotion.pulse
    static let sheet = Animation.spring(response: 0.35, dampingFraction: 0.86)
    static let restTimer = Animation.linear(duration: 1)
    static let logPop = Animation.spring(response: 0.38, dampingFraction: 0.62)
    static let celebrate = Animation.spring(response: 0.48, dampingFraction: 0.58)
    static let cardSwap = Animation.spring(response: 0.42, dampingFraction: 0.84)
    static let bodyFlip = Animation.spring(response: 0.62, dampingFraction: 0.92)
    static let musclePulse = Animation.spring(response: 0.52, dampingFraction: 0.9)
    static let muscleHeat = Animation.spring(response: 0.68, dampingFraction: 0.94)
    static let muscleFade = Animation.easeInOut(duration: 0.45)
    /// App tour card / dim enter + leave.
    static let tour = Animation.spring(response: 0.48, dampingFraction: 0.86)
    /// App tour step content swap (title, caption, progress).
    static let tourStep = Animation.spring(response: 0.4, dampingFraction: 0.9)

    static func stagger(index: Int, base: Double = 0.04) -> Animation {
        .spring(response: 0.4, dampingFraction: 0.82).delay(Double(index) * base)
    }
}

extension View {
    func gymBroAppearAnimation(index: Int = 0) -> some View {
        modifier(GymBroAppearModifier(index: index))
    }

    func gymBroLogPop(trigger: Int) -> some View {
        modifier(GymBroLogPopModifier(trigger: trigger))
    }

    func gymBroMusclePulse(trigger: Int, active: Bool) -> some View {
        modifier(GymBroMusclePulseModifier(trigger: trigger, active: active))
    }

    /// Animate stat labels when underlying values change.
    func gymBroAnimatingValue<V: Equatable>(_ value: V) -> some View {
        contentTransition(.numericText())
            .animation(GymBroMotion.muscleHeat, value: value)
    }

    func gymBroSegmentTransition() -> some View {
        transition(
            .asymmetric(
                insertion: .opacity.combined(with: .offset(y: 10)).combined(with: .scale(scale: 0.98)),
                removal: .opacity
            )
        )
    }

    /// Fade/slide when this tab becomes selected in `TabView`.
    func gymBroTabEnter<T: Hashable>(tab: T, selection: T) -> some View {
        modifier(GymBroTabEnterModifier(tab: tab, selection: selection))
    }
}

private struct GymBroAppearModifier: ViewModifier {
    let index: Int
    @State private var visible = false

    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 8)
            .animation(GymBroMotion.stagger(index: index), value: visible)
            .onAppear { visible = true }
    }
}

private struct GymBroMusclePulseModifier: ViewModifier {
    let trigger: Int
    let active: Bool
    @State private var scale: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .onChange(of: trigger) { _, _ in
                guard active else { return }
                scale = 1.015
                withAnimation(GymBroMotion.muscleHeat) {
                    scale = 1
                }
            }
    }
}

private struct GymBroTabEnterModifier<T: Hashable>: ViewModifier {
    let tab: T
    let selection: T

    func body(content: Content) -> some View {
        // Identity only — any offset/opacity on tab enter fought safe-area chrome
        // and made content slide under the Dynamic Island for the first frame.
        content
    }
}

private struct GymBroLogPopModifier: ViewModifier {
    let trigger: Int
    @State private var scale: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .onChange(of: trigger) { _, _ in
                scale = 1.04
                withAnimation(GymBroMotion.logPop) {
                    scale = 1
                }
            }
    }
}
