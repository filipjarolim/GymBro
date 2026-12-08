import SwiftUI
import UIKit

/// Measured home chrome: forbidden system bands vs full-bleed hero under a floating header.
struct HomeViewport: Equatable {
    /// Full home canvas (typically the tab content area).
    var canvas: CGSize = .zero
    /// Dynamic Island / status bar — wordmark sits below this, forest still shows through.
    var forbiddenTop: CGFloat = 59
    /// Home indicator + tab bar — keep CTA / swipe hint above this.
    var forbiddenBottom: CGFloat = 34
    /// Measured floating header (title row only — not a solid content slab).
    var headerHeight: CGFloat = 56

    /// Extra air under the island before the wordmark.
    var headerBreathing: CGFloat { GymBroSpacing.lg }

    /// Top inset for hero content so controls clear the floating title.
    var headerOverlayInset: CGFloat {
        forbiddenTop + headerBreathing + headerHeight
    }

    /// Hero stage fills the canvas above the tab bar; header floats over it.
    var stageHeight: CGFloat {
        max(220, canvas.height - forbiddenBottom)
    }

    var isReady: Bool {
        canvas.height > 1 && headerHeight > 1
    }

    @MainActor
    static func resolve(
        canvas: CGSize,
        geometryInsets: EdgeInsets,
        headerHeight: CGFloat,
        hasActiveWorkout: Bool
    ) -> HomeViewport {
        let window = keyWindowInsets
        let top = max(geometryInsets.top, window.top, 59)
        let homeIndicator = max(geometryInsets.bottom, window.bottom)
        let tabBar = geometryInsets.bottom > 0.5 ? 0 : (49 + window.bottom)
        let bottom = max(homeIndicator, tabBar)
        let headerFloor: CGFloat = hasActiveWorkout ? 72 : 52
        return HomeViewport(
            canvas: canvas,
            forbiddenTop: top,
            forbiddenBottom: bottom,
            headerHeight: max(headerHeight, headerFloor)
        )
    }

    @MainActor
    private static var keyWindowInsets: (top: CGFloat, bottom: CGFloat) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })
            ?? scenes.first?.windows.first
        let insets = window?.safeAreaInsets
        return (insets?.top ?? 0, insets?.bottom ?? 0)
    }
}

/// Preference for the measured header height.
struct HomeHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    func homeHeaderHeightReader() -> some View {
        background {
            GeometryReader { geo in
                Color.clear.preference(key: HomeHeaderHeightKey.self, value: geo.size.height)
            }
        }
    }
}
