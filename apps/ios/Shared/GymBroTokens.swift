import SwiftUI

/// GENERATED from packages/contracts/design-tokens.json — run `./scripts/sync-contracts.sh`.
/// Do not hand-edit. Prefer these tokens over magic numbers; platform chrome stays native.
enum GymBroTokens {
    enum ColorToken {
        static let forest = Color(red: 0.105882, green: 0.262745, blue: 0.196078) // #1B4332
        static let forestSoft = Color(red: 0.176471, green: 0.415686, blue: 0.309804) // #2D6A4F
        static let mist = Color(red: 0.968627, green: 0.976471, blue: 0.968627) // #F7F9F7
        static let manAccent = Color(red: 0.254902, green: 0.447059, blue: 0.984314) // #4172FB
        static let womanAccent = Color(red: 0.890196, green: 0.200000, blue: 0.419608) // #E3336B
        static let surfaceLight = Color(red: 1.000000, green: 1.000000, blue: 1.000000) // #FFFFFF
        static let backgroundDark = Color(red: 0.058824, green: 0.082353, blue: 0.070588) // #0F1512
        static let surfaceDark = Color(red: 0.086275, green: 0.125490, blue: 0.098039) // #162019
        static let forestWashTop = Color(red: 0.721569, green: 0.819608, blue: 0.698039) // #B8D1B2
        static let forestWashMid = Color(red: 0.850980, green: 0.878431, blue: 0.819608) // #D9E0D1
    }

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 6
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let xxxl: CGFloat = 32
    }

    enum Radius {
        static let chip: CGFloat = 10
        static let control: CGFloat = 12
        static let card: CGFloat = 16
        static let panel: CGFloat = 20
        static let sheet: CGFloat = 28
        static let homeCard: CGFloat = 24
    }

    enum Screen {
        static let horizontal: CGFloat = 20
        static let section: CGFloat = 16
        static let bottomScrollClearance: CGFloat = 120
        static let cardPadding: CGFloat = 16
        static let homeCardPadding: CGFloat = 18
        static let tapTarget: CGFloat = 44
    }
}
