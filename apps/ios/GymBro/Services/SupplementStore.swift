import Foundation
import Observation

@MainActor
@Observable
final class SupplementStore {
    private(set) var supplements: [Supplement] = []
    private(set) var logs: [SupplementLog] = []

    init() {
        reload()
    }

    func reload() {
        let payload = SupplementPersistence.load()
        supplements = payload.supplements.sorted { $0.createdAt < $1.createdAt }
        logs = payload.logs.sorted { $0.takenAt > $1.takenAt }
    }

    private func persist() {
        SupplementPersistence.save(supplements: supplements, logs: logs)
        SupplementReminderScheduler.reschedule(all: supplements)
    }

    var active: [Supplement] {
        supplements.filter(\.isActive)
    }

    func save(_ item: Supplement) {
        var item = item
        item.name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if item.name.isEmpty {
            item.name = item.kind.title
        }
        if let index = supplements.firstIndex(where: { $0.id == item.id }) {
            supplements[index] = item
        } else {
            supplements.append(item)
        }
        persist()
        GymBroHaptics.success()
    }

    func delete(id: UUID) {
        supplements.removeAll { $0.id == id }
        logs.removeAll { $0.supplementID == id }
        persist()
        GymBroHaptics.lightImpact()
    }

    func addStarters(_ kinds: Set<SupplementKind>) {
        for template in SupplementCatalog.starters where kinds.contains(template.kind) {
            guard !supplements.contains(where: { $0.kind == template.kind && $0.kind != .custom }) else { continue }
            var copy = template
            copy.id = UUID()
            copy.createdAt = .now
            supplements.append(copy)
        }
        persist()
    }

    @discardableResult
    func logTaken(_ supplement: Supplement, at date: Date = .now) -> SupplementLog {
        let entry = SupplementLog(
            id: UUID(),
            supplementID: supplement.id,
            takenAt: date,
            doseValue: supplement.doseValue,
            proteinGrams: supplement.proteinGramsPerDose
        )
        logs.insert(entry, at: 0)
        persist()
        if let protein = supplement.proteinGramsPerDose, protein > 0 {
            Task { await HealthKitService.shared.writeDietaryProtein(grams: protein, at: date) }
        }
        GymBroHaptics.success()
        return entry
    }

    func undoLog(id: UUID) {
        logs.removeAll { $0.id == id }
        persist()
        GymBroHaptics.lightImpact()
    }

    func logs(on day: Date) -> [SupplementLog] {
        let calendar = Calendar.current
        return logs.filter { calendar.isDate($0.takenAt, inSameDayAs: day) }
    }

    func takenCount(for supplement: Supplement, on day: Date = .now) -> Int {
        let calendar = Calendar.current
        return logs.filter { $0.supplementID == supplement.id && calendar.isDate($0.takenAt, inSameDayAs: day) }.count
    }

    func isSatisfied(_ supplement: Supplement, on day: Date = .now) -> Bool {
        takenCount(for: supplement, on: day) >= supplement.dailyDoseCount
    }

    var todayAdherence: Double {
        SupplementAdherence.dayRatio(supplements: active, logs: logs)
    }

    var weekAdherence: Double {
        SupplementAdherence.averageRatio(supplements: active, logs: logs, days: 7)
    }

    /// Next reminder still due today that has not been fully taken.
    func nextDue(now: Date = .now) -> (supplement: Supplement, time: SupplementReminderTime)? {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)
        let minute = calendar.component(.minute, from: now)
        let nowMinutes = hour * 60 + minute

        var best: (Supplement, SupplementReminderTime, Int)?
        for item in active where item.remindersEnabled {
            guard !isSatisfied(item, on: now) else { continue }
            for time in item.reminderTimes {
                let stamp = time.hour * 60 + time.minute
                let candidate = best.map { $0.2 }
                if stamp >= nowMinutes {
                    if candidate == nil || stamp < candidate! {
                        best = (item, time, stamp)
                    }
                }
            }
        }
        if let best { return (best.0, best.1) }

        // All remaining times are earlier today — show earliest unfinished for tomorrow feel, still useful as “next”.
        for item in active where item.remindersEnabled {
            guard !isSatisfied(item, on: now) else { continue }
            if let time = item.reminderTimes.sorted(by: { $0.hour * 60 + $0.minute < $1.hour * 60 + $1.minute }).first {
                return (item, time)
            }
        }
        return nil
    }
}
