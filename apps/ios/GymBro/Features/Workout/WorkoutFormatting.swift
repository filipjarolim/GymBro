import Foundation

enum RestDeadline {
    /// How long to wait before rest is over. Nil when that moment has already passed.
    static func wait(until end: Date, now: Date) -> TimeInterval? {
        let delay = end.timeIntervalSince(now)
        guard delay > 0 else { return nil }
        return delay
    }
}

enum WorkoutFormatting {
    static func duration(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    static func shortDate(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(date: .abbreviated, time: .shortened)
                .locale(AppLanguageController.resolvedLocale)
        )
    }

    /// Gym glance: “Today”, “Yesterday”, or a short weekday date.
    static func relativeDay(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return L10n.text("Today") }
        if calendar.isDateInYesterday(date) { return L10n.text("Yesterday") }
        if let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day,
           days < 7, days > 0
        {
            return date.formatted(
                .dateTime.weekday(.wide)
                    .locale(AppLanguageController.resolvedLocale)
            )
        }
        return date.formatted(
            Date.FormatStyle(date: .abbreviated, time: .omitted)
                .locale(AppLanguageController.resolvedLocale)
        )
    }

    static func exercisePreview(of session: WorkoutSession, limit: Int = 3) -> String {
        let names = session.exercises.map(\.name)
        guard !names.isEmpty else { return L10n.text("No exercises") }
        if names.count <= limit {
            return names.joined(separator: " · ")
        }
        let head = names.prefix(limit).joined(separator: " · ")
        return "\(head) · +\(names.count - limit)"
    }

    static func dayHeader(_ date: Date) -> String {
        date.formatted(
            .dateTime.weekday(.wide).month(.wide).day()
                .locale(AppLanguageController.resolvedLocale)
        )
    }

    static func clock(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(date: .omitted, time: .shortened)
                .locale(AppLanguageController.resolvedLocale)
        )
    }

    static func shareSummary(for session: WorkoutSession) -> String {
        var lines = ["\(session.activityKind.displayName) · \(duration(session.duration)) · \(L10n.text("\(session.totalSets) sets"))"]
        if let meters = session.distanceMeters, meters > 0 {
            lines[0] += " · \(distance(meters))"
        }
        for exercise in session.exercises {
            let sets = exercise.sets.map { set in
                let load = weight(set.weightKg)
                let detail = load == "—" ? L10n.text("\(set.reps) reps") : "\(set.reps)×\(load)"
                if set.limbLoad == .bilateral {
                    return detail
                }
                return "\(set.limbLoad.shortSymbol) \(detail)"
            }.joined(separator: ", ")
            lines.append(sets.isEmpty ? exercise.name : "\(exercise.name) — \(sets)")
        }
        let text = lines.joined(separator: "\n")
        if text.count <= 2000 { return text }
        return String(text.prefix(2000))
    }

    static func weight(_ kg: Double?) -> String {
        guard let kg else { return "—" }
        if kg.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f kg", kg)
        }
        return String(format: "%.1f kg", kg)
    }

    static func distance(_ meters: Double?) -> String {
        guard let meters, meters > 0 else { return "—" }
        if meters >= 1000 {
            return String(format: "%.2f km", meters / 1000)
        }
        return String(format: "%.0f m", meters)
    }

    static func pace(session: WorkoutSession, liveSpeedMps: Double?) -> String {
        if let liveSpeedMps, liveSpeedMps > 0.5 {
            return paceFromSpeed(liveSpeedMps)
        }
        guard let meters = session.distanceMeters, meters >= 80 else { return "—" }
        let km = meters / 1000
        let secondsPerKm = session.duration / km
        return formatPace(secondsPerKm)
    }

    static func paceFromSpeed(_ metersPerSecond: Double) -> String {
        guard metersPerSecond > 0.2 else { return "—" }
        return formatPace(1000 / metersPerSecond)
    }

    private static func formatPace(_ secondsPerKm: TimeInterval) -> String {
        let total = min(5999, max(0, Int(secondsPerKm.rounded())))
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%d:%02d /km", minutes, seconds)
    }
}
