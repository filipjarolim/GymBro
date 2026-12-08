import Foundation
import Observation

/// App-wide Bro mood + short real-data line. No invented coach copy.
@MainActor
@Observable
final class BroPresenceStore {
    var mood: BroMood = .idle
    private(set) var line: String = L10n.text("Ready when you are")

    func refresh(
        workouts: WorkoutStore,
        food: FoodDiaryStore,
        supplements: SupplementStore,
        pulse: AthletePulse,
        sex: AthleteSex?,
        coachTyping: Bool = false
    ) {
        if coachTyping {
            mood = .coach
            line = L10n.text("Bro is thinking…")
            return
        }

        if workouts.isRestActive {
            mood = .resting
            let remaining = WorkoutFormatting.duration(workouts.restRemaining)
            line = L10n.text("Rest · \(remaining)")
            return
        }

        if let active = workouts.activeSession, active.isStrengthWorkout {
            mood = .training
            line = L10n.text("\(active.name) · \(active.totalSets) sets")
            return
        }

        let trainedToday = WorkoutAnalytics.trainedToday(in: workouts.history)
        let streak = workouts.snapshot.streakDays

        if trainedToday {
            mood = .celebrate
            if streak > 0 {
                line = L10n.text("\(streak)-day streak · nice work")
            } else {
                line = L10n.text("Session logged · recover well")
            }
            return
        }

        mood = .idle
        if streak > 0 {
            line = L10n.text("Train today to keep your \(streak)-day streak")
            return
        }

        let snap = pulse.snapshot(
            food: food,
            supplements: supplements,
            workouts: workouts,
            sex: sex
        )
        if snap.proteinEaten > 0 {
            line = L10n.text("\(Int(snap.proteinEaten.rounded())) g protein so far")
            return
        }

        if let last = workouts.history.first(where: { $0.isStrengthWorkout && $0.endedAt != nil }) {
            let relative = (last.endedAt ?? last.startedAt)
                .formatted(.relative(presentation: .named).locale(AppLanguageController.resolvedLocale))
            line = L10n.text("Last session \(relative)")
            return
        }

        line = L10n.text("Ready when you are")
    }

    func celebrateBriefly() {
        mood = .celebrate
        line = L10n.text("Let’s go")
    }
}
