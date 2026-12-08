import Foundation
import Testing
@testable import GymBro

struct WorkoutAnalyticsExtraTests {
    private let calendar = Calendar(identifier: .gregorian)

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 18))!
    }

    @Test func trainedTodayCountsFinishedStrength() {
        let started = calendar.startOfDay(for: now).addingTimeInterval(8 * 3600)
        let done = WorkoutSession(
            name: "Push",
            startedAt: started,
            endedAt: started.addingTimeInterval(3600),
            exercises: [WorkoutExerciseEntry(name: "Bench", sets: [WorkoutSet(reps: 5)])]
        )
        #expect(WorkoutAnalytics.trainedToday(in: [done], now: now, calendar: calendar))
    }

    @Test func trainedTodayCountsActiveStrengthSession() {
        let started = calendar.startOfDay(for: now).addingTimeInterval(10 * 3600)
        let active = WorkoutSession(
            name: "Live",
            startedAt: started,
            endedAt: nil,
            exercises: [WorkoutExerciseEntry(name: "Squat", sets: [WorkoutSet(reps: 5)])]
        )
        #expect(WorkoutAnalytics.trainedToday(in: [active], now: now, calendar: calendar))
    }

    @Test func trainedTodayIgnoresCardioAndOldSessions() {
        let started = calendar.startOfDay(for: now).addingTimeInterval(8 * 3600)
        var cardio = WorkoutSession(
            name: "Run",
            startedAt: started,
            endedAt: started.addingTimeInterval(1800)
        )
        cardio.activityKind = .running

        let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: started)!
        let old = WorkoutSession(
            name: "Old",
            startedAt: yesterdayStart,
            endedAt: yesterdayStart.addingTimeInterval(3600)
        )
        #expect(!WorkoutAnalytics.trainedToday(in: [cardio, old], now: now, calendar: calendar))
    }

    @Test func volumeKgMultipliesWeightByReps() {
        let session = WorkoutSession(
            name: "Push",
            exercises: [
                WorkoutExerciseEntry(
                    name: "Bench",
                    sets: [
                        WorkoutSet(weightKg: 100, reps: 5),
                        WorkoutSet(weightKg: nil, reps: 10),
                    ]
                )
            ]
        )
        #expect(WorkoutAnalytics.volumeKg(of: session) == 500)
    }

    @Test func weeklyVolumeIncludesOnlyStrengthInsideWindow() {
        let weekAgo = calendar.date(byAdding: .day, value: -3, to: now)!
        let strength = WorkoutSession(
            name: "Lift",
            startedAt: weekAgo,
            endedAt: weekAgo.addingTimeInterval(3600),
            exercises: [
                WorkoutExerciseEntry(name: "Row", sets: [WorkoutSet(weightKg: 50, reps: 10)])
            ]
        )
        var run = WorkoutSession(
            name: "Run",
            startedAt: weekAgo,
            endedAt: weekAgo.addingTimeInterval(1800)
        )
        run.activityKind = .running

        let weeks = WorkoutAnalytics.weeklyVolume(
            from: [strength, run],
            weeks: 4,
            now: now,
            calendar: calendar
        )
        #expect(weeks.count == 4)
        #expect(weeks.map(\.setCount).reduce(0, +) == 1)
        #expect(weeks.map(\.volumeKg).reduce(0, +) == 500)
    }

    @Test func bestWeightPicksMax() {
        let records = [
            WorkoutAnalytics.SetRecord(id: UUID(), date: now, reps: 5, weightKg: 80, limb: .bilateral, workoutName: "A"),
            WorkoutAnalytics.SetRecord(id: UUID(), date: now, reps: 3, weightKg: 100, limb: .bilateral, workoutName: "A"),
            WorkoutAnalytics.SetRecord(id: UUID(), date: now, reps: 8, weightKg: nil, limb: .bilateral, workoutName: "A"),
        ]
        #expect(WorkoutAnalytics.bestWeight(on: records) == 100)
        #expect(WorkoutAnalytics.bestWeight(on: []) == nil)
    }

    @Test func negativeWeightDoesNotSubtractVolume() {
        let session = WorkoutSession(
            name: "Push",
            exercises: [
                WorkoutExerciseEntry(
                    name: "Bench",
                    sets: [
                        WorkoutSet(weightKg: -40, reps: 5),
                        WorkoutSet(weightKg: 20, reps: 5),
                        WorkoutSet(weightKg: 20, reps: 0),
                    ]
                )
            ]
        )
        #expect(WorkoutAnalytics.volumeKg(of: session) == 100)
    }

    @Test func oldestWeekKeepsASessionOnTheFirstDayOfTheWindow() {
        var mondayCalendar = Calendar(identifier: .gregorian)
        mondayCalendar.firstWeekday = 2
        let wednesday = mondayCalendar.date(from: DateComponents(year: 2026, month: 6, day: 17, hour: 12))!
        let today = mondayCalendar.startOfDay(for: wednesday)
        let firstDay = mondayCalendar.date(byAdding: .weekOfYear, value: -3, to: today)!
        let session = WorkoutSession(
            name: "Lift",
            startedAt: firstDay,
            endedAt: firstDay.addingTimeInterval(3600),
            exercises: [
                WorkoutExerciseEntry(name: "Squat", sets: [WorkoutSet(weightKg: 100, reps: 5)])
            ]
        )
        let weeks = WorkoutAnalytics.weeklyVolume(from: [session], weeks: 4, now: wednesday, calendar: mondayCalendar)
        #expect(weeks.count == 4)
        #expect(weeks.map(\.volumeKg).reduce(0, +) == 500)
        #expect(weeks.map(\.setCount).reduce(0, +) == 1)
    }

    @Test func totalSetsSumsExercises() {
        let session = WorkoutSession(
            name: "X",
            exercises: [
                WorkoutExerciseEntry(name: "A", sets: [WorkoutSet(reps: 5), WorkoutSet(reps: 5)]),
                WorkoutExerciseEntry(name: "B", sets: [WorkoutSet(reps: 8)]),
            ]
        )
        #expect(WorkoutAnalytics.totalSets(in: [session]) == 3)
    }
}
