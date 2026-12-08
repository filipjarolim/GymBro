import SwiftUI
import WidgetKit

@main
struct GymBroWidgetBundle: WidgetBundle {
    init() {
        AppLanguageController.bootstrap()
    }

    var body: some Widget {
        GymBroStreakWidget()
        GymBroLockScreenWidget()
        WorkoutLiveActivityWidget()

        StartWorkoutControl()
        LogSetMenuControl()
        LogBilateralSetControl()
        LogLeftSetControl()
        LogRightSetControl()
    }
}
