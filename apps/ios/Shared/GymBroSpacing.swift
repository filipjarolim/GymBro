import SwiftUI

/// Layout spacing, radii, and screen insets — values come from `GymBroTokens`
/// (`packages/contracts/design-tokens.json`). Prefer these over magic numbers.
enum GymBroSpacing {
    /// 4 — hairline gaps inside dense controls
    static let xxs: CGFloat = GymBroTokens.Spacing.xxs
    /// 6 — compact chip / pill gaps
    static let xs: CGFloat = GymBroTokens.Spacing.xs
    /// 8 — tight stack spacing
    static let sm: CGFloat = GymBroTokens.Spacing.sm
    /// 12 — default inter-control spacing
    static let md: CGFloat = GymBroTokens.Spacing.md
    /// 16 — card padding + section gaps
    static let lg: CGFloat = GymBroTokens.Spacing.lg
    /// 20 — screen horizontal inset (standard)
    static let xl: CGFloat = GymBroTokens.Spacing.xl
    /// 24 — large section / home card radius companion
    static let xxl: CGFloat = GymBroTokens.Spacing.xxl
    /// 32 — hero / empty-state breathing room
    static let xxxl: CGFloat = GymBroTokens.Spacing.xxxl

    enum Radius {
        static let chip: CGFloat = GymBroTokens.Radius.chip
        static let control: CGFloat = GymBroTokens.Radius.control
        static let card: CGFloat = GymBroTokens.Radius.card
        static let panel: CGFloat = GymBroTokens.Radius.panel
        static let sheet: CGFloat = GymBroTokens.Radius.sheet
        static let homeCard: CGFloat = GymBroTokens.Radius.homeCard
    }

    enum Screen {
        static let horizontal: CGFloat = GymBroTokens.Screen.horizontal
        static let section: CGFloat = GymBroTokens.Screen.section
        static let bottomScrollClearance: CGFloat = GymBroTokens.Screen.bottomScrollClearance
        static let cardPadding: CGFloat = GymBroTokens.Screen.cardPadding
        static let homeCardPadding: CGFloat = GymBroTokens.Screen.homeCardPadding
        static let tapTarget: CGFloat = GymBroTokens.Screen.tapTarget
    }

    enum Stack {
        static let tight: CGFloat = GymBroSpacing.xs
        static let regular: CGFloat = GymBroSpacing.md
        static let loose: CGFloat = GymBroSpacing.lg
    }
}

extension View {
    /// Standard screen horizontal padding (20).
    func gymBroScreenPadding() -> some View {
        padding(.horizontal, GymBroSpacing.Screen.horizontal)
    }

    /// Card content padding using the design token.
    func gymBroCardPadding() -> some View {
        padding(GymBroSpacing.Screen.cardPadding)
    }
}
