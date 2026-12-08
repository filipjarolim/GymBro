import Foundation
import Observation

@MainActor
@Observable
final class FoodDiaryStore {
    private(set) var entries: [FoodLogEntry] = []
    var calorieGoal: Double? {
        didSet { FoodPersistence.saveCalorieGoal(calorieGoal) }
    }

    private var logStamp: FoodPersistence.LogStamp?

    init() {
        calorieGoal = FoodPersistence.loadCalorieGoal()
        reload()
    }

    func reload() {
        let stamp = FoodPersistence.logStamp()
        guard stamp != logStamp else { return }
        logStamp = stamp
        entries = FoodPersistence.loadLog().sorted { $0.loggedAt > $1.loggedAt }
    }

    func log(_ entry: FoodLogEntry) {
        entries.insert(entry, at: 0)
        FoodPersistence.saveLog(entries)
        logStamp = FoodPersistence.logStamp()
        GymBroHaptics.success()
    }

    func remove(id: UUID) {
        entries.removeAll { $0.id == id }
        FoodPersistence.saveLog(entries)
        logStamp = FoodPersistence.logStamp()
        GymBroHaptics.lightImpact()
    }

    func repeatEntry(_ entry: FoodLogEntry) {
        var copy = entry
        copy.id = UUID()
        copy.loggedAt = .now
        log(copy)
    }

    func move(_ id: UUID, to meal: MealSlot) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].meal = meal
        FoodPersistence.saveLog(entries)
        logStamp = FoodPersistence.logStamp()
        GymBroHaptics.selection()
    }

    func entries(on day: Date) -> [FoodLogEntry] {
        let calendar = Calendar.current
        return entries.filter { calendar.isDate($0.loggedAt, inSameDayAs: day) }
    }

    var todayEntries: [FoodLogEntry] {
        entries(on: .now)
    }

    var todayTotals: FoodDayTotals {
        FoodDayTotals.summing(todayEntries)
    }
}
