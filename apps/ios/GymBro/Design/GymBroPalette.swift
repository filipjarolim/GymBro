import Observation
import SwiftUI
import UIKit
import WidgetKit

/// App-target theme helpers. Accent hex values live in the adaptive `GymBroColor` layer.
enum GymBroDesignPalette {
    static let manSecondary = GymBroColor.manAccent
    static let womanSecondary = GymBroColor.womanAccent

    static func secondary(for sex: AthleteSex) -> Color {
        GymBroPalette.accent(for: sex)
    }
}

@MainActor
@Observable
final class GymBroTheme {
    var sex: AthleteSex?

    var blobTint: BroTint = BroTint(rawValue: GymBroUserPreferences.blobTintRaw) ?? .accent {
        didSet {
            GymBroUserPreferences.blobTintRaw = blobTint.rawValue
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    var blobHat: BroHat = BroHat(rawValue: GymBroUserPreferences.blobHatRaw) ?? .none {
        didSet {
            GymBroUserPreferences.blobHatRaw = blobHat.rawValue
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    var blobPeekStretch: Double = GymBroUserPreferences.blobPeekStretch {
        didSet {
            GymBroUserPreferences.blobPeekStretch = blobPeekStretch
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    var blobFace: CubeFace {
        switch blobTint {
        case .accent: .accent
        case .cream: .cream
        case .gray: .gray
        }
    }

    var appearance: GymBroAppearance = GymBroUserPreferences.appearance {
        didSet {
            GymBroUserPreferences.appearance = appearance
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    var secondary: Color {
        guard let sex else { return GymBroDesignPalette.manSecondary }
        return GymBroDesignPalette.secondary(for: sex)
    }

    init() {
        sex = GymBroUserPreferences.athleteSex
        appearance = GymBroUserPreferences.appearance
    }

    func select(_ sex: AthleteSex) {
        guard self.sex != sex else { return }
        self.sex = sex
        GymBroUserPreferences.athleteSex = sex
        WidgetCenter.shared.reloadAllTimelines()
        BroAppIcon.apply(sex: sex)
        GymBroHaptics.selection()
    }
}

enum BroAppIcon {
    /// Primary icon is the man marshmallow. Woman is the alternate.
    static func apply(sex: AthleteSex?) {
        let name: String? = sex == .woman ? "Woman" : nil
        guard UIApplication.shared.supportsAlternateIcons else { return }
        guard UIApplication.shared.alternateIconName != name else { return }
        UIApplication.shared.setAlternateIconName(name) { _ in }
    }
}
