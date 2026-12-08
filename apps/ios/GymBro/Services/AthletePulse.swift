import Foundation
import Observation

@MainActor
@Observable
final class AthletePulse {
    private(set) var health = HealthSnapshot.empty
    private(set) var lastRefresh: Date?

    func refreshHealth() async {
        health = await HealthKitService.shared.refreshSnapshot()
        lastRefresh = .now
    }

    func snapshot(
        food: FoodDiaryStore,
        supplements: SupplementStore,
        workouts: WorkoutStore,
        sex: AthleteSex?
    ) -> AthletePulseSnapshot {
        let sessions = workouts.history
        let weeklySets = AthletePulseMath.weekSetCount(sessions: sessions)
        let foodProtein = food.todayTotals.protein
        let supplementProtein = AthletePulseMath.proteinFromSupplements(
            logs: supplements.logs,
            supplements: supplements.supplements
        )
        let eaten = AthletePulseMath.proteinEatenGrams(
            foodProtein: foodProtein,
            supplementProtein: supplementProtein,
            healthDietaryProtein: health.dietaryProteinGrams
        )
        let target = AthletePulseMath.suggestedProteinTargetGrams(
            bodyMassKg: health.bodyMassKg,
            weeklySets: weeklySets,
            sex: sex,
            override: GymBroUserPreferences.proteinTargetOverrideGrams
        )
        let next = supplements.nextDue()
        return AthletePulseSnapshot(
            proteinEaten: eaten,
            proteinTarget: target,
            supplementProtein: supplementProtein,
            foodProtein: foodProtein,
            activeEnergyKcal: health.activeEnergyKcal,
            foodCalories: food.todayTotals.calories,
            bodyMassKg: health.bodyMassKg,
            stepsToday: health.steps,
            weeklySets: weeklySets,
            streakDays: workouts.snapshot.streakDays,
            supplementAdherenceToday: supplements.todayAdherence,
            supplementAdherenceWeek: supplements.weekAdherence,
            nextSupplementName: next?.supplement.name,
            nextSupplementTime: next?.time.display,
            trainedToday: WorkoutAnalytics.trainedToday(in: sessions)
        )
    }
}
