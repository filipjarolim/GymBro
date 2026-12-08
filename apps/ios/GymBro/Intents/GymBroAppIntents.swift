import AppIntents

struct StartWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Workout"
    static let description = IntentDescription("Begin a GymBro workout session.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Workout name")
    var workoutName: String?

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NotificationCenter.default.post(
                name: GymBroNotifications.beginQuickWorkout,
                object: nil,
                userInfo: ["name": workoutName ?? "Active workout"]
            )
        }
        return .result()
    }
}

struct LogSetIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Set"
    static let description = IntentDescription("Log a completed set in GymBro.")
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Exercise", default: "Set")
    var exerciseName: String

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NotificationCenter.default.post(
                name: GymBroNotifications.beginQuickWorkout,
                object: nil,
                userInfo: ["name": "Quick session"]
            )
        }
        return .result()
    }
}

struct OpenExerciseSearchIntent: AppIntent {
    static let title: LocalizedStringResource = "Search Exercises"
    static let description = IntentDescription("Open GymBro exercise search.")
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: GymBroNotifications.openSearchTab, object: nil)
        return .result()
    }
}

struct GymBroShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartWorkoutIntent(),
            phrases: [
                "Start workout in \(.applicationName)",
                "Start \(.applicationName) workout",
            ],
            shortTitle: "Start Workout",
            systemImageName: "figure.strengthtraining.traditional"
        )
        AppShortcut(
            intent: LogSetIntent(),
            phrases: [
                "Log set in \(.applicationName)",
            ],
            shortTitle: "Log Set",
            systemImageName: "plus.circle.fill"
        )
    }
}
