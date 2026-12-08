import ActivityKit
import AppIntents
import Foundation

enum LimbLoadAppEnum: String, AppEnum {
    case bilateral
    case left
    case right

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Side"

    static let caseDisplayRepresentations: [LimbLoadAppEnum: DisplayRepresentation] = [
        .bilateral: "Bilateral",
        .left: "Left",
        .right: "Right",
    ]

    var limbLoad: LimbLoad {
        switch self {
        case .bilateral: .bilateral
        case .left: .left
        case .right: .right
        }
    }
}

// MARK: - Control Center / Lock Screen (uses draft reps/weight from the active workout)

struct LogBilateralSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log Bilateral Set"
    static let description = IntentDescription("Log the drafted set as bilateral on the current exercise.")
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        _ = try WorkoutSessionService.logCurrentSet(limb: .bilateral)
        return .result()
    }
}

struct LogLeftSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log Left Set"
    static let description = IntentDescription("Log the drafted set on the left side.")
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        _ = try WorkoutSessionService.logCurrentSet(limb: .left)
        return .result()
    }
}

struct LogRightSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log Right Set"
    static let description = IntentDescription("Log the drafted set on the right side.")
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        _ = try WorkoutSessionService.logCurrentSet(limb: .right)
        return .result()
    }
}

// MARK: - Shortcuts (dialogs & parameters)

struct LogCurrentSetIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Set on Current Exercise"
    static let description = IntentDescription("Log reps on the exercise you’re on now.")
    static let openAppWhenRun: Bool = false
    static let isDiscoverable: Bool = true

    @Parameter(title: "Reps", default: 10)
    var reps: Int

    @Parameter(title: "Weight (kg)")
    var weightKg: Double?

    @Parameter(title: "Side", default: .bilateral)
    var side: LimbLoadAppEnum

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$reps) reps \(\.$side)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let result = try WorkoutSessionService.logCurrentSet(
            reps: reps,
            weightKg: weightKg,
            limb: side.limbLoad
        )
        let weight = result.weightKg.map { String(format: "%.1f kg", $0) } ?? L10n.text("BW")
        let summary = L10n.text("Set \(result.setNumber): \(result.reps)× \(result.exerciseName) (\(result.limb.shortSymbol)) · \(weight)")
        return .result(dialog: IntentDialog(stringLiteral: summary))
    }
}

/// System side picker (Control Center, Shortcuts, Siri) — no Shortcuts install, not an in-app SwiftUI menu.
struct LogSetMenuIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Set Menu"
    static let description = IntentDescription("Choose bilateral, left, or right for the current exercise.")
    static let openAppWhenRun: Bool = false
    static let isDiscoverable: Bool = true

    /// iOS 26+: foreground only when the system must show the side picker (e.g. Control Center).
    static var supportedModes: IntentModes { .foreground(.dynamic) }

    @Parameter(title: "Side", requestValueDialog: IntentDialog("Log set"))
    var side: LimbLoadAppEnum?

    static var parameterSummary: some ParameterSummary {
        Summary("Log set \(\.$side)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        _ = WorkoutSessionService.ensureActiveWorkout()

        let chosen: LimbLoadAppEnum
        if let side {
            chosen = side
        } else {
            chosen = try await $side.requestDisambiguation(
                among: [.bilateral, .left, .right],
                dialog: IntentDialog("Log set")
            )
        }

        _ = try WorkoutSessionService.logCurrentSet(limb: chosen.limbLoad)
        return .result()
    }
}

struct SkipRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Skip Rest"
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        WorkoutSessionService.skipRest()
        return .result()
    }
}

struct AdjustRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Adjust Rest"
    static let description = IntentDescription("Add or remove rest time on the active workout.")
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Seconds")
    var seconds: Int

    init() {
        seconds = 15
    }

    init(seconds: Int) {
        self.seconds = seconds
    }

    func perform() async throws -> some IntentResult {
        WorkoutSessionService.adjustRest(bySeconds: seconds)
        return .result()
    }
}

struct StartWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Workout"
    static let description = IntentDescription("Begin a GymBro workout session.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Workout name")
    var workoutName: String?

    func perform() async throws -> some IntentResult {
        let resolvedName = workoutName ?? L10n.text("Workout")
        _ = WorkoutSessionService.ensureActiveWorkout(named: resolvedName)
        await MainActor.run {
            NotificationCenter.default.post(
                name: GymBroNotifications.beginQuickWorkout,
                object: nil,
                userInfo: ["name": resolvedName]
            )
        }
        return .result()
    }
}

struct OpenExerciseSearchIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask Trainer"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: GymBroNotifications.openTrainerTab, object: nil)
        return .result()
    }
}
