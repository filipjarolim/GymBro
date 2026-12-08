import Observation
import SwiftUI
import WidgetKit

@MainActor
@Observable
final class GymBroTheme {
    var sex: AthleteSex?

    var secondary: Color {
        guard let sex else { return GymBroDesignPalette.manSecondary }
        return GymBroDesignPalette.secondary(for: sex)
    }

    init() {
        sex = GymBroUserPreferences.athleteSex
    }

    func select(_ sex: AthleteSex) {
        guard self.sex != sex else { return }
        self.sex = sex
        GymBroUserPreferences.athleteSex = sex
        WidgetCenter.shared.reloadAllTimelines()
        GymBroHaptics.selection()
    }
}
