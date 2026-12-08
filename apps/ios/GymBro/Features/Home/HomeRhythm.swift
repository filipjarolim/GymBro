import SwiftUI

/// Home spacing chosen from the height, width, and text size the screen offers.
enum HomeRhythm {
    struct Metrics: Equatable {
        var gap: CGFloat
        var cardPadding: CGFloat
        var tileMinHeight: CGFloat
        var horizontalInset: CGFloat
        var oneColumnActions: Bool
        var stacksStats: Bool
        var scrolls: Bool
    }

    /// Kept free under the last card so a slightly taller font does not clip it.
    static let fitSlack: CGFloat = 48

    /// `height` is the space left after the tab bar and home indicator.
    static func metrics(height: CGFloat, width: CGFloat, dynamicType: DynamicTypeSize) -> Metrics {
        let accessibility = dynamicType.isAccessibilitySize
        let stacksStats = accessibility || width < 340
        let inset = width < 360 ? GymBroSpacing.md : GymBroSpacing.Screen.horizontal
        let oneColumn = columnWidth(width: width, inset: inset, gap: GymBroSpacing.md) < 164
        let largeType = dynamicType >= .xxxLarge || accessibility
        let compact = height < 740 || oneColumn || width < 390 || largeType
        var draft = make(
            compact: compact,
            inset: inset,
            oneColumn: oneColumn,
            stacksStats: stacksStats,
            scrolls: false
        )
        let needed = contentHeight(draft, dynamicType: dynamicType)
        draft.scrolls = accessibility || needed + fitSlack > height
        return draft
    }

    /// Minimum height of the home column for these metrics, before the flexible gaps grow.
    static func contentHeight(_ metrics: Metrics, dynamicType: DynamicTypeSize) -> CGFloat {
        let scale = typeScale(dynamicType)
        let header = 60 * scale
        let tile = max(metrics.tileMinHeight, 118 * scale)
        let rows: CGFloat = metrics.oneColumnActions ? 4 : 2
        let actions = rows * tile + max(0, rows - 1) * metrics.gap
        let statRow = 92 * scale
        let statBlock = metrics.stacksStats ? statRow * 3 + metrics.gap * 2 : statRow
        let week = 42 * scale
        let statsCard = metrics.cardPadding * 2 + statBlock + metrics.gap + week
        let cta = 74 * scale
        return 8 * scale + header + metrics.gap * 3 + statsCard + actions + cta
    }

    static func typeScale(_ type: DynamicTypeSize) -> CGFloat {
        switch type {
        case .xSmall: 0.82
        case .small: 0.88
        case .medium: 0.94
        case .large: 1
        case .xLarge: 1.12
        case .xxLarge: 1.23
        case .xxxLarge: 1.35
        case .accessibility1: 1.64
        case .accessibility2: 1.9
        case .accessibility3: 2.2
        case .accessibility4: 2.5
        case .accessibility5: 2.8
        @unknown default: 1
        }
    }

    private static func columnWidth(width: CGFloat, inset: CGFloat, gap: CGFloat) -> CGFloat {
        max(0, (width - inset * 2 - gap) / 2)
    }

    private static func make(
        compact: Bool,
        inset: CGFloat,
        oneColumn: Bool,
        stacksStats: Bool,
        scrolls: Bool
    ) -> Metrics {
        Metrics(
            gap: compact ? GymBroSpacing.xs : GymBroSpacing.md,
            cardPadding: compact ? GymBroSpacing.md : GymBroSpacing.lg,
            tileMinHeight: compact ? 0 : 108,
            horizontalInset: inset,
            oneColumnActions: oneColumn,
            stacksStats: stacksStats,
            scrolls: scrolls
        )
    }
}
