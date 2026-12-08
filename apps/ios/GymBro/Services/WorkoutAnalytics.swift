import Foundation

enum WorkoutAnalytics {
    struct SetRecord: Identifiable, Sendable {
        let id: UUID
        let date: Date
        let reps: Int
        let weightKg: Double?
        let limb: LimbLoad
        let workoutName: String
    }

    struct WeekVolume: Identifiable, Sendable {
        let id: Date
        let weekStart: Date
        let setCount: Int
        let volumeKg: Double
    }

    static func setRecords(
        wgerExerciseID: Int?,
        name: String,
        in sessions: [WorkoutSession]
    ) -> [SetRecord] {
        sessions.flatMap { session in
            session.exercises
                .filter { exercise in
                    if let wgerExerciseID {
                        return exercise.wgerExerciseID == wgerExerciseID
                    }
                    return exercise.name.caseInsensitiveCompare(name) == .orderedSame
                }
                .flatMap { exercise in
                    exercise.sets.map { set in
                        SetRecord(
                            id: set.id,
                            date: set.completedAt,
                            reps: set.reps,
                            weightKg: set.weightKg,
                            limb: set.limbLoad,
                            workoutName: session.name
                        )
                    }
                }
        }
        .sorted { $0.date > $1.date }
    }

    static func weeklyVolume(
        from sessions: [WorkoutSession],
        weeks: Int = 8,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [WeekVolume] {
        let today = calendar.startOfDay(for: now)
        guard let anchor = calendar.date(byAdding: .weekOfYear, value: -(weeks - 1), to: today) else {
            return []
        }
        let windowStart = calendar.dateInterval(of: .weekOfYear, for: anchor)?.start ?? anchor

        struct Bucket {
            var sets = 0
            var volume = 0.0
        }

        var buckets: [Date: Bucket] = [:]
        for offset in 0 ..< weeks {
            if let week = calendar.date(byAdding: .weekOfYear, value: offset, to: windowStart) {
                let weekStart = calendar.dateInterval(of: .weekOfYear, for: week)?.start ?? week
                buckets[weekStart] = Bucket()
            }
        }

        for session in sessions where session.isStrengthWorkout {
            let ended = session.endedAt ?? session.startedAt
            guard ended >= windowStart else { continue }
            let weekStart = calendar.dateInterval(of: .weekOfYear, for: ended)?.start ?? ended
            guard var bucket = buckets[weekStart] else { continue }
            for exercise in session.exercises {
                for set in exercise.sets {
                    bucket.sets += 1
                    if let weight = set.weightKg, weight > 0, set.reps > 0 {
                        bucket.volume += weight * Double(set.reps)
                    }
                }
            }
            buckets[weekStart] = bucket
        }

        return buckets.keys.sorted().map { week in
            let value = buckets[week] ?? Bucket()
            return WeekVolume(
                id: week,
                weekStart: week,
                setCount: value.sets,
                volumeKg: value.volume
            )
        }
    }

    static func totalSets(in sessions: [WorkoutSession]) -> Int {
        sessions.reduce(0) { $0 + $1.totalSets }
    }

    static func bestWeight(on records: [SetRecord]) -> Double? {
        records.compactMap(\.weightKg).max()
    }

    struct MuscleSetLevel: Identifiable, Sendable {
        let group: MuscleGroup
        let totalSets: Int
        let averageWeeklySets: Double
        let intensity: Double

        var id: String { group.id }
    }

    /// Set counts per muscle over `periodDays`, with average weekly sets (reference: “Set Levels”).
    static func muscleSetLevels(
        from sessions: [WorkoutSession],
        periodDays: Int = 28
    ) -> [MuscleSetLevel] {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: .now)
        guard let start = calendar.date(byAdding: .day, value: -periodDays, to: end) else {
            return []
        }

        var counts: [MuscleGroup: Int] = [:]
        for session in sessions where session.isStrengthWorkout {
            let ended = session.endedAt ?? session.startedAt
            guard ended >= start else { continue }
            for exercise in session.exercises {
                let groups = WorkoutMuscleIntel.groups(for: exercise)
                guard !groups.isEmpty else { continue }
                let setCount = exercise.sets.count
                guard setCount > 0 else { continue }
                for group in groups {
                    counts[group, default: 0] += setCount
                }
            }
        }

        let weeks = max(1.0, Double(periodDays) / 7.0)
        let maxAverage = counts.values.map { Double($0) / weeks }.max() ?? 0

        return MuscleGroup.allCases.compactMap { group in
            let total = counts[group] ?? 0
            guard total > 0 else { return nil }
            let average = Double(total) / weeks
            let intensity = maxAverage > 0 ? average / maxAverage : 0
            return MuscleSetLevel(
                group: group,
                totalSets: total,
                averageWeeklySets: average,
                intensity: intensity
            )
        }
        .sorted { $0.averageWeeklySets > $1.averageWeeklySets }
    }

    struct DayActivity: Identifiable, Sendable, Equatable {
        let day: Date
        let workoutCount: Int
        let setCount: Int
        let volumeKg: Double
        let duration: TimeInterval

        var id: Date { day }
    }

    /// Y range that keeps a strength trend readable. A 60 kg to 70 kg bench stays a climb instead of a flat line on a zero baseline.
    static func chartDomain(for values: [Double]) -> ClosedRange<Double> {
        let finite = values.filter { $0.isFinite && $0 > 0 }
        guard let lo = finite.min(), let hi = finite.max() else { return 0...1 }
        let span = max(hi - lo, hi * 0.12, 2.5)
        let pad = span * 0.55
        return (lo - pad)...(hi + pad)
    }

    static func volumeKg(of session: WorkoutSession) -> Double {
        session.exercises.reduce(0) { total, exercise in
            total + exercise.sets.reduce(0) { partial, set in
                guard let weight = set.weightKg, weight > 0, set.reps > 0 else { return partial }
                return partial + weight * Double(set.reps)
            }
        }
    }

    /// One bucket per day, oldest first, ending on `now`. Zeros stay so the week chart can draw real empty days.
    static func dailyActivity(
        from sessions: [WorkoutSession],
        dayCount: Int = 7,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [DayActivity] {
        let today = calendar.startOfDay(for: now)
        let strength = sessions.filter(\.isStrengthWorkout)
        return (0 ..< dayCount).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset - (dayCount - 1), to: today) else {
                return nil
            }
            let matching = strength.filter { session in
                calendar.isDate(session.endedAt ?? session.startedAt, inSameDayAs: day)
            }
            return DayActivity(
                day: day,
                workoutCount: matching.count,
                setCount: matching.reduce(0) { $0 + $1.totalSets },
                volumeKg: matching.reduce(0) { $0 + volumeKg(of: $1) },
                duration: matching.reduce(0) { $0 + $1.duration }
            )
        }
    }

    static func trainedToday(
        in sessions: [WorkoutSession],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Bool {
        sessions.contains { session in
            guard session.isStrengthWorkout else { return false }
            // Active sessions count too — otherwise Bro/Home show “rest” mid-workout.
            let dayAnchor = session.endedAt ?? session.startedAt
            return calendar.isDate(dayAnchor, inSameDayAs: now)
        }
    }
}
