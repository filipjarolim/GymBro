import SwiftUI

/// Product UX rules for GymBro UI — keep surfaces consistent.
enum GymBroUX {
    /// Primary scroll stacks use this spacing between cards/sections.
    static let sectionSpacing = GymBroSpacing.Stack.loose
    /// Rows inside a card.
    static let rowSpacing = GymBroSpacing.Stack.regular
    /// Compact metadata under titles.
    static let metaSpacing = GymBroSpacing.xxs

    /// One composition per viewport: hero/action first, secondary after scroll.
    static let preferSingleHero = true
    /// Prefer icon+label actions at 44pt; avoid oversized glass bars in toolbars.
    static let compactChrome = true
}

extension View {
    /// Standard vertical rhythm for a feature scroll stack.
    func gymBroSectionStack() -> some View {
        // Applied by callers via VStack spacing — this documents intent at call sites.
        self
    }

    func gymBroListBottomClearance() -> some View {
        padding(.bottom, GymBroSpacing.Screen.bottomScrollClearance)
    }
}
