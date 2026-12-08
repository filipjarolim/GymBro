import Foundation

/// Pure training / nutrition signals — no HealthKit, safe for unit tests.
enum AthletePulseMath {
    /// Grams of protein per kg body mass, scaled by weekly set volume and sex.
    static func proteinGramsPerKilogram(
        weeklySets: Int,
        sex: AthleteSex?
    ) -> Double {
        let volumeBoost: Double
        switch weeklySets {
        case ..<20: volumeBoost = 0
        case 20 ..< 50: volumeBoost = 0.2
        case 50 ..< 90: volumeBoost = 0.4
        default: volumeBoost = 0.6
        }
        let base: Double = sex == .woman ? 1.6 : 1.7
        return min(2.2, base + volumeBoost)
    }

    static func suggestedProteinTargetGrams(
        bodyMassKg: Double?,
        weeklySets: Int,
        sex: AthleteSex?,
        override: Double?
    ) -> Double? {
        if let override, override > 0 { return override }
        guard let bodyMassKg, bodyMassKg > 30, bodyMassKg < 250 else { return nil }
        let perKg = proteinGramsPerKilogram(weeklySets: weeklySets, sex: sex)
        return (bodyMassKg * perKg).rounded()
    }

    static func proteinFromFood(_ foodProtein: Double) -> Double {
        max(0, foodProtein)
    }

    static func proteinFromSupplements(
        logs: [SupplementLog],
        supplements: [Supplement],
        on day: Date = .now
    ) -> Double {
        let calendar = Calendar.current
        let byID = Dictionary(uniqueKeysWithValues: supplements.map { ($0.id, $0) })
        return logs.reduce(0) { total, log in
            guard calendar.isDate(log.takenAt, inSameDayAs: day) else { return total }
            if let grams = log.proteinGrams { return total + grams }
            if let product = byID[log.supplementID], let grams = product.proteinGramsPerDose {
                return total + grams
            }
            return total
        }
    }

    /// Food diary + powder logs. Health dietary protein is merged by the caller (avoid double-count when both exist).
    static func proteinEatenGrams(
        foodProtein: Double,
        supplementProtein: Double,
        healthDietaryProtein: Double?
    ) -> Double {
        let local = proteinFromFood(foodProtein) + max(0, supplementProtein)
        guard let health = healthDietaryProtein, health > 0 else { return local }
        // Prefer the higher of local vs Health so we do not double-count the same meals.
        return max(local, health)
    }

    static func weekSetCount(sessions: [WorkoutSession], now: Date = .now) -> Int {
        let days = WorkoutAnalytics.dailyActivity(from: sessions.filter(\.isStrengthWorkout), dayCount: 7)
        _ = now
        return days.reduce(0) { $0 + $1.setCount }
    }
}

struct AthletePulseSnapshot: Sendable, Equatable {
    var proteinEaten: Double
    var proteinTarget: Double?
    var supplementProtein: Double
    var foodProtein: Double
    var activeEnergyKcal: Double?
    var foodCalories: Double
    var bodyMassKg: Double?
    var stepsToday: Double?
    var weeklySets: Int
    var streakDays: Int
    var supplementAdherenceToday: Double
    var supplementAdherenceWeek: Double
    var nextSupplementName: String?
    var nextSupplementTime: String?
    var trainedToday: Bool

    var proteinProgress: Double? {
        guard let proteinTarget, proteinTarget > 0 else { return nil }
        return min(1.5, proteinEaten / proteinTarget)
    }
}
