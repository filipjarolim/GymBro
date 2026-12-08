import SwiftUI

/// San Francisco, with a wide weight range: heavy titles, regular reading text, black numbers.
enum GymBroType {
    static var largeTitle: Font { styled(.largeTitle, .heavy) }
    static var title: Font { styled(.title, .bold) }
    static var title2: Font { styled(.title2, .bold) }
    static var title3: Font { styled(.title3, .semibold) }
    static var headline: Font { styled(.headline, .semibold) }
    static var body: Font { styled(.body, .regular) }
    static var callout: Font { styled(.callout, .regular) }
    static var subheadline: Font { styled(.subheadline, .medium) }
    static var footnote: Font { styled(.footnote, .regular) }
    static var caption: Font { styled(.caption, .semibold) }
    static var caption2: Font { styled(.caption2, .medium) }

    /// Big workout timer / streak numbers.
    static var timer: Font { rounded(.largeTitle, .black) }
    static var timerCompact: Font { rounded(.title, .bold) }
    static var dialValue: Font { rounded(.largeTitle, .bold) }
    static var dialNeighbor: Font { rounded(.callout, .medium) }

    /// Exercise name on the active card.
    static var exerciseTitle: Font { styled(.title2, .heavy) }

    /// Logged set “80 × 10”.
    static var setValue: Font { rounded(.headline, .bold) }

    static var statValue: Font { rounded(.title, .black) }

    private static func styled(_ style: Font.TextStyle, _ weight: Font.Weight) -> Font {
        .system(style, design: .default, weight: weight)
    }

    private static func rounded(_ style: Font.TextStyle, _ weight: Font.Weight) -> Font {
        .system(style, design: .rounded, weight: weight)
    }
}

extension View {
    /// Default body type for a screen hierarchy (children can still override).
    func gymBroTypography() -> some View {
        font(GymBroType.body)
    }
}
