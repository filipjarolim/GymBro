import Charts
import SwiftUI

enum DashboardChartMetric: String, CaseIterable, Identifiable, Hashable {
    case sets
    case volume
    case time

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .sets: "Sets"
        case .volume: "Volume"
        case .time: "Time"
        }
    }
}

enum DashboardFormat {
    static func volume(_ kg: Double) -> String {
        let locale = AppLanguageController.resolvedLocale
        let number = kg.formatted(
            .number
                .precision(.fractionLength(0))
                .locale(locale)
        )
        return "\(number) kg"
    }

    /// Abbreviated chart label (e.g. "45 min"), not the stopwatch clock.
    static func chartDuration(_ interval: TimeInterval) -> String {
        if interval < 30 {
            return L10n.text("\(0) min")
        }
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        formatter.zeroFormattingBehavior = .dropAll
        var calendar = Calendar.current
        calendar.locale = AppLanguageController.resolvedLocale
        formatter.calendar = calendar
        return formatter.string(from: interval) ?? L10n.text("\(0) min")
    }

    static func compact(_ value: Double, metric: DashboardChartMetric) -> String {
        switch metric {
        case .sets:
            Int(value.rounded()).formatted(.number.locale(AppLanguageController.resolvedLocale))
        case .volume:
            volume(value)
        case .time:
            chartDuration(value)
        }
    }
}

extension WorkoutAnalytics.DayActivity {
    func amount(_ metric: DashboardChartMetric) -> Double {
        switch metric {
        case .sets: Double(setCount)
        case .volume: volumeKg
        case .time: duration
        }
    }
}
