import ActivityKit
import Foundation

struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var workoutName: String
        var startedAt: Date
        var currentExerciseName: String
        var currentExerciseSets: Int
        var exerciseIndex: Int
        var exerciseCount: Int
        var totalSets: Int
        var volumeKg: Double
        var restEndsAt: Date?
        var draftReps: Int
        var draftWeightKg: Double?
        var draftLimb: LimbLoad
        var lastSetLabel: String?
        /// Set when the session ends so Lock Screen can show a short summary.
        var isEnded: Bool?
        var durationSeconds: Int?

        /// Compact lock / island label for the next set draft.
        var draftLabel: String {
            Self.formatLoad(weightKg: draftWeightKg, reps: draftReps)
        }

        var progressLabel: String {
            guard exerciseCount > 0 else { return "\(totalSets) sets" }
            return "\(exerciseIndex)/\(exerciseCount) · \(totalSets) sets"
        }

        var volumeLabel: String {
            guard volumeKg > 0 else { return "" }
            if volumeKg >= 1000 {
                return String(format: "%.1fk kg", volumeKg / 1000)
            }
            return String(format: "%.0f kg", volumeKg)
        }

        var isResting: Bool {
            guard isEnded != true, let restEndsAt else { return false }
            return restEndsAt > .now
        }

        var showAsEnded: Bool { isEnded == true }

        var durationLabel: String {
            let seconds = durationSeconds ?? max(0, Int(Date().timeIntervalSince(startedAt)))
            let minutes = seconds / 60
            let rem = seconds % 60
            if minutes >= 60 {
                return String(format: "%dh %02dm", minutes / 60, minutes % 60)
            }
            return String(format: "%d:%02d", minutes, rem)
        }

        static func formatLoad(weightKg: Double?, reps: Int) -> String {
            if let weightKg {
                let weight = weightKg.truncatingRemainder(dividingBy: 1) == 0
                    ? String(format: "%.0f", weightKg)
                    : String(format: "%.1f", weightKg)
                return "\(weight) × \(reps)"
            }
            return "\(reps) reps"
        }
    }

    var sessionID: UUID
}

enum LiveActivityAlertKind: Sendable, Equatable {
    case none
    case restComplete(exerciseName: String, draftLabel: String)
    /// Kept for call-site compatibility; Live Activity no longer alerts on every set.
    case setLogged(summary: String)
}
