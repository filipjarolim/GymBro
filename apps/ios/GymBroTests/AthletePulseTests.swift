import Foundation
import Testing
@testable import GymBro

struct AthletePulseTests {
    @Test func proteinPerKgScalesWithWeeklySets() {
        let low = AthletePulseMath.proteinGramsPerKilogram(weeklySets: 10, sex: .man)
        let high = AthletePulseMath.proteinGramsPerKilogram(weeklySets: 100, sex: .man)
        #expect(low < high)
        #expect(high <= 2.2)
    }

    @Test func overrideBeatsSuggestion() {
        let target = AthletePulseMath.suggestedProteinTargetGrams(
            bodyMassKg: 80,
            weeklySets: 40,
            sex: .man,
            override: 200
        )
        #expect(target == 200)
    }

    @Test func suggestionUsesBodyMass() {
        let target = AthletePulseMath.suggestedProteinTargetGrams(
            bodyMassKg: 80,
            weeklySets: 10,
            sex: .man,
            override: nil
        )
        #expect(target == (80 * 1.7).rounded())
    }

    @Test func proteinEatenPrefersHigherOfLocalAndHealth() {
        let value = AthletePulseMath.proteinEatenGrams(
            foodProtein: 40,
            supplementProtein: 24,
            healthDietaryProtein: 90
        )
        #expect(value == 90)

        let local = AthletePulseMath.proteinEatenGrams(
            foodProtein: 100,
            supplementProtein: 24,
            healthDietaryProtein: 90
        )
        #expect(local == 124)
    }

    @Test func supplementProteinSumsTodaysPowderLogs() {
        let id = UUID()
        let supplement = Supplement(
            id: id,
            name: "Whey",
            kind: .protein,
            doseValue: 1,
            doseUnit: .servings,
            reminderTimes: [],
            remindersEnabled: false,
            isActive: true,
            proteinGramsPerDose: 24,
            createdAt: .now
        )
        let logs = [
            SupplementLog(id: UUID(), supplementID: id, takenAt: .now, doseValue: 1, proteinGrams: 24),
            SupplementLog(id: UUID(), supplementID: id, takenAt: .now.addingTimeInterval(-86_400), doseValue: 1, proteinGrams: 24),
        ]
        let grams = AthletePulseMath.proteinFromSupplements(logs: logs, supplements: [supplement])
        #expect(grams == 24)
    }

    @Test func adherenceCountsScheduledVersusTaken() {
        let id = UUID()
        let item = Supplement(
            id: id,
            name: "Creatine",
            kind: .creatine,
            doseValue: 5,
            doseUnit: .grams,
            reminderTimes: [
                SupplementReminderTime(hour: 9, minute: 0),
                SupplementReminderTime(hour: 20, minute: 0),
            ],
            remindersEnabled: true,
            isActive: true,
            proteinGramsPerDose: nil,
            createdAt: .now
        )
        #expect(SupplementAdherence.scheduledDoseCount(supplements: [item]) == 2)
        let logs = [
            SupplementLog(id: UUID(), supplementID: id, takenAt: .now, doseValue: 5, proteinGrams: nil)
        ]
        #expect(SupplementAdherence.dayRatio(supplements: [item], logs: logs) == 0.5)
    }

    @Test func reminderIdentifierIsStable() {
        let id = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!
        let time = SupplementReminderTime(hour: 9, minute: 30)
        #expect(
            SupplementAdherence.reminderIdentifier(supplementID: id, time: time)
                == "com.gymbro.supplement.AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE.9.30"
        )
    }
}
