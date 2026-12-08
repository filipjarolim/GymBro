import Foundation
import Testing
@testable import GymBro

struct DashboardAnalyticsTests {
    private let calendar = Calendar(identifier: .gregorian)

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
    }

    @Test func streakStaysOpenThroughToday() {
        let sessions = [session(daysAgo: 1), session(daysAgo: 2)]
        #expect(WorkoutStreakCalculator.streakDays(from: sessions, now: now, calendar: calendar) == 2)
    }

    @Test func streakIncludesToday() {
        let sessions = [session(daysAgo: 0), session(daysAgo: 1)]
        #expect(WorkoutStreakCalculator.streakDays(from: sessions, now: now, calendar: calendar) == 2)
    }

    @Test func streakBreaksAfterAMissedDay() {
        let sessions = [session(daysAgo: 2), session(daysAgo: 3)]
        #expect(WorkoutStreakCalculator.streakDays(from: sessions, now: now, calendar: calendar) == 0)
    }

    @Test func dailyActivitySumsSetsAndVolumeOnThatDay() {
        let day = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now))!
        let started = day.addingTimeInterval(8 * 3600)
        let workout = WorkoutSession(
            name: "Push",
            startedAt: started,
            endedAt: started.addingTimeInterval(3600),
            exercises: [
                WorkoutExerciseEntry(
                    name: "Bench",
                    sets: [
                        WorkoutSet(weightKg: 20, reps: 10, completedAt: started),
                        WorkoutSet(weightKg: 20, reps: 8, completedAt: started)
                    ]
                )
            ]
        )
        let days = WorkoutAnalytics.dailyActivity(from: [workout], dayCount: 7, now: now, calendar: calendar)
        #expect(days.count == 7)
        let match = days.first { calendar.isDate($0.day, inSameDayAs: day) }
        #expect(match?.setCount == 2)
        #expect(match?.volumeKg == 360)
        #expect(days.filter { $0.setCount == 0 }.count == 6)
    }

    private func session(daysAgo: Int) -> WorkoutSession {
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: now))!
        let started = day.addingTimeInterval(8 * 3600)
        return WorkoutSession(
            name: "Push",
            startedAt: started,
            endedAt: started.addingTimeInterval(3600)
        )
    }
}
