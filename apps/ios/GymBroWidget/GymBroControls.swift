import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Control Center & Home Screen (same controls, iOS 18+)

struct StartWorkoutControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.filipjarolim.GymBro.control.startWorkout") {
            ControlWidgetButton(action: StartWorkoutIntent()) {
                Label("Start", systemImage: "play.fill")
            }
        }
        .displayName("Start Workout")
        .description("Begin a GymBro session.")
    }
}

struct LogSetMenuControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.filipjarolim.GymBro.control.logSetMenu") {
            ControlWidgetButton(action: LogSetMenuIntent()) {
                Label("Log Set", systemImage: "list.bullet")
            }
        }
        .displayName("Log Set Menu")
        .description("System menu: Bilateral, Left, or Right.")
    }
}

struct LogBilateralSetControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.filipjarolim.GymBro.control.bilateral") {
            ControlWidgetButton(action: LogBilateralSetIntent()) {
                Label("Bilateral", systemImage: "circle.fill")
            }
        }
        .displayName("Log Bilateral Set")
        .description("Log a bilateral set on the current exercise.")
    }
}

struct LogLeftSetControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.filipjarolim.GymBro.control.left") {
            ControlWidgetButton(action: LogLeftSetIntent()) {
                Label("Left", systemImage: "l.circle.fill")
            }
        }
        .displayName("Log Left Set")
        .description("Log a left-side set on the current exercise.")
    }
}

struct LogRightSetControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.filipjarolim.GymBro.control.right") {
            ControlWidgetButton(action: LogRightSetIntent()) {
                Label("Right", systemImage: "r.circle.fill")
            }
        }
        .displayName("Log Right Set")
        .description("Log a right-side set on the current exercise.")
    }
}
