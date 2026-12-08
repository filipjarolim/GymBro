import Foundation

/// A few finished sessions so journal charts have a real trend to draw.
/// Inserted once, by stable id, and only in Debug builds.
enum WorkoutSampleSessions {
    private static let ids: [UUID] = [
        UUID(uuidString: "5B1A0001-0000-4000-8000-000000000001")!,
        UUID(uuidString: "5B1A0001-0000-4000-8000-000000000002")!,
        UUID(uuidString: "5B1A0001-0000-4000-8000-000000000003")!,
        UUID(uuidString: "5B1A0001-0000-4000-8000-000000000004")!,
        UUID(uuidString: "5B1A0001-0000-4000-8000-000000000005")!,
        UUID(uuidString: "5B1A0001-0000-4000-8000-000000000006")!,
        UUID(uuidString: "5B1A0001-0000-4000-8000-000000000007")!,
        UUID(uuidString: "5B1A0001-0000-4000-8000-000000000008")!,
    ]

    static func merging(into history: [WorkoutSession], now: Date = .now, calendar: Calendar = .current) -> [WorkoutSession] {
        let present = Set(history.map(\.id))
        let missing = sessions(now: now, calendar: calendar).filter { !present.contains($0.id) }
        guard !missing.isEmpty else { return history }
        return (history + missing).sorted { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }
    }

    static func sessions(now: Date = .now, calendar: Calendar = .current) -> [WorkoutSession] {
        [
            make(
                id: ids[5],
                name: "Push",
                daysAgo: 34,
                minutes: 48,
                now: now,
                calendar: calendar,
                lifts: [
                    lift("Bench Press", [.chest, .triceps], [(55, 5), (55, 5), (55, 5), (55, 4)]),
                    lift("Overhead Press", [.shoulders, .triceps], [(27.5, 8), (27.5, 8), (27.5, 6)]),
                ]
            ),
            make(
                id: ids[6],
                name: "Pull",
                daysAgo: 27,
                minutes: 46,
                now: now,
                calendar: calendar,
                lifts: [
                    lift("Barbell Row", [.lats, .biceps], [(45, 8), (45, 8), (45, 8), (45, 6)]),
                    lift("Pull-Up", [.lats, .biceps], [(0, 5), (0, 5), (0, 4)]),
                    lift("Biceps Curl", [.biceps], [(10, 10), (10, 10), (10, 8)]),
                ]
            ),
            make(
                id: ids[0],
                name: "Push",
                daysAgo: 20,
                minutes: 52,
                now: now,
                calendar: calendar,
                lifts: [
                    lift("Bench Press", [.chest, .triceps], [(60, 5), (60, 5), (60, 5), (60, 5), (60, 4)]),
                    lift("Overhead Press", [.shoulders, .triceps], [(30, 8), (30, 8), (30, 6)]),
                ]
            ),
            make(
                id: ids[1],
                name: "Pull",
                daysAgo: 16,
                minutes: 48,
                now: now,
                calendar: calendar,
                lifts: [
                    lift("Barbell Row", [.lats, .biceps], [(50, 8), (50, 8), (50, 8), (50, 7)]),
                    lift("Pull-Up", [.lats, .biceps], [(0, 6), (0, 6), (0, 5)]),
                    lift("Biceps Curl", [.biceps], [(12, 10), (12, 10), (12, 8)]),
                ]
            ),
            make(
                id: ids[2],
                name: "Legs",
                daysAgo: 12,
                minutes: 58,
                now: now,
                calendar: calendar,
                lifts: [
                    lift("Squat", [.quads, .glutes], [(80, 5), (80, 5), (80, 5), (80, 5), (80, 5)]),
                    lift("Romanian Deadlift", [.hamstrings, .glutes], [(70, 8), (70, 8), (70, 8)]),
                ]
            ),
            make(
                id: ids[7],
                name: "Legs",
                daysAgo: 9,
                minutes: 55,
                now: now,
                calendar: calendar,
                lifts: [
                    lift("Squat", [.quads, .glutes], [(85, 5), (85, 5), (85, 5), (85, 4)]),
                    lift("Romanian Deadlift", [.hamstrings, .glutes], [(75, 8), (75, 8), (75, 6)]),
                ]
            ),
            make(
                id: ids[3],
                name: "Push",
                daysAgo: 6,
                minutes: 50,
                now: now,
                calendar: calendar,
                lifts: [
                    lift("Bench Press", [.chest, .triceps], [(65, 5), (65, 5), (65, 5), (65, 4)]),
                    lift("Incline Dumbbell Press", [.chest, .shoulders], [(22, 10), (22, 9), (22, 8)]),
                ]
            ),
            make(
                id: ids[4],
                name: "Push",
                daysAgo: 0,
                minutes: 46,
                now: now,
                calendar: calendar,
                lifts: [
                    lift("Bench Press", [.chest, .triceps], [(70, 5), (70, 5), (70, 5), (70, 3)]),
                    lift("Overhead Press", [.shoulders, .triceps], [(32.5, 8), (32.5, 7), (32.5, 6)]),
                ]
            ),
        ]
    }

    private static func make(
        id: UUID,
        name: String,
        daysAgo: Int,
        minutes: Int,
        now: Date,
        calendar: Calendar,
        lifts: [(String, [MuscleGroup], [(Double, Int)])]
    ) -> WorkoutSession {
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: now)) ?? now
        let start = calendar.date(bySettingHour: 18, minute: 5, second: 0, of: day) ?? day
        let end = start.addingTimeInterval(TimeInterval(minutes * 60))
        let exercises = lifts.enumerated().map { index, lift in
            exercise(lift.0, muscles: lift.1, sets: lift.2, at: start.addingTimeInterval(Double(index) * 900))
        }
        return WorkoutSession(id: id, name: name, startedAt: start, endedAt: end, exercises: exercises)
    }

    private static func lift(
        _ name: String,
        _ muscles: [MuscleGroup],
        _ sets: [(Double, Int)]
    ) -> (String, [MuscleGroup], [(Double, Int)]) {
        (name, muscles, sets)
    }

    private static func exercise(
        _ name: String,
        muscles: [MuscleGroup],
        sets: [(Double, Int)],
        at start: Date
    ) -> WorkoutExerciseEntry {
        WorkoutExerciseEntry(
            name: name,
            muscleGroupRawValues: muscles.map(\.rawValue),
            sets: sets.enumerated().map { index, pair in
                WorkoutSet(
                    weightKg: pair.0,
                    reps: pair.1,
                    effort: index == sets.count - 1 ? .failure : .mid,
                    completedAt: start.addingTimeInterval(Double(index) * 150)
                )
            }
        )
    }
}
