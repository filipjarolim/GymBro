import AppIntents

struct GymBroShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogSetMenuIntent(),
            phrases: [
                "Log set menu in \(.applicationName)",
                "Choose set in \(.applicationName)",
                "Log set in \(.applicationName)",
            ],
            shortTitle: "Log Set Menu",
            systemImageName: "list.bullet"
        )
        AppShortcut(
            intent: LogBilateralSetIntent(),
            phrases: ["Log bilateral set in \(.applicationName)"],
            shortTitle: "Log Bilateral Set",
            systemImageName: "circle.fill"
        )
        AppShortcut(
            intent: LogLeftSetIntent(),
            phrases: ["Log left set in \(.applicationName)"],
            shortTitle: "Log Left Set",
            systemImageName: "l.circle.fill"
        )
        AppShortcut(
            intent: LogRightSetIntent(),
            phrases: ["Log right set in \(.applicationName)"],
            shortTitle: "Log Right Set",
            systemImageName: "r.circle.fill"
        )
        AppShortcut(
            intent: StartWorkoutIntent(),
            phrases: ["Start workout in \(.applicationName)"],
            shortTitle: "Start Workout",
            systemImageName: "play.fill"
        )
    }
}
