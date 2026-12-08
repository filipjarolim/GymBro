import SwiftUI

/// GitHub-style activity grid — one square per day, intensity from set count.
struct ActivityHeatmapView: View {
    let days: [WorkoutAnalytics.DayActivity]
    var weeks: Int = 16

    @Environment(\.gymBroAccent) private var accent

    private let gap: CGFloat = 3

    private var cells: [WorkoutAnalytics.DayActivity] {
        Array(days.suffix(weeks * 7))
    }

    private var maxSets: Int {
        max(cells.map(\.setCount).max() ?? 0, 1)
    }

    private var columns: [[WorkoutAnalytics.DayActivity]] {
        stride(from: 0, to: cells.count, by: 7).map { start in
            Array(cells[start ..< min(start + 7, cells.count)])
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L10n.text("Activity"))
                    .font(GymBroType.headline)
                Spacer(minLength: 0)
                Text(L10n.text("\(trainedDayCount) active days"))
                    .font(GymBroType.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            GeometryReader { geo in
                let labelWidth: CGFloat = 16
                let columnCount = CGFloat(max(columns.count, 1))
                let fitted = floor((geo.size.width - labelWidth - 6 - gap * (columnCount - 1)) / columnCount)
                let side = min(16, max(8, fitted))
                HStack(alignment: .top, spacing: 6) {
                    VStack(spacing: gap) {
                        Color.clear.frame(width: labelWidth, height: 14)
                        ForEach(Array(weekdayMarks.enumerated()), id: \.offset) { _, mark in
                            Text(mark)
                                .font(GymBroType.caption2)
                                .foregroundStyle(.tertiary)
                                .frame(width: labelWidth, height: side)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .bottom, spacing: gap) {
                            ForEach(Array(columns.enumerated()), id: \.offset) { index, week in
                                Text(monthLabel(index: index, week: week))
                                    .font(GymBroType.caption2)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                    .frame(width: side, height: 14, alignment: .leading)
                            }
                        }
                        HStack(alignment: .top, spacing: gap) {
                            ForEach(Array(columns.enumerated()), id: \.offset) { _, week in
                                VStack(spacing: gap) {
                                    ForEach(week) { day in
                                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                            .fill(fill(for: day.setCount))
                                            .frame(width: side, height: side)
                                            .overlay {
                                                if Calendar.current.isDateInToday(day.day) {
                                                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                                        .strokeBorder(accent, lineWidth: 1.5)
                                                }
                                            }
                                            .accessibilityLabel(Text(day.day, format: .dateTime.month().day()))
                                            .accessibilityValue(Text("\(day.setCount) sets"))
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .frame(height: 148)

            HStack(spacing: 5) {
                Text(L10n.text("Less"))
                    .font(GymBroType.caption2)
                    .foregroundStyle(.tertiary)
                ForEach(0 ..< 5, id: \.self) { level in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(fill(for: level == 0 ? 0 : level * max(maxSets / 4, 1)))
                        .frame(width: 10, height: 10)
                }
                Text(L10n.text("More"))
                    .font(GymBroType.caption2)
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 0)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground).opacity(0.65))
        )
    }

    private var weekdayMarks: [String] {
        guard let week = columns.first else { return [] }
        return week.map { $0.day.formatted(.dateTime.weekday(.narrow)) }
    }

    private func monthLabel(index: Int, week: [WorkoutAnalytics.DayActivity]) -> String {
        guard let day = week.first else { return "" }
        let month = Calendar.current.component(.month, from: day.day)
        if index > 0, let previous = columns[index - 1].first,
           Calendar.current.component(.month, from: previous.day) == month {
            return ""
        }
        return day.day.formatted(.dateTime.month(.narrow))
    }

    private var trainedDayCount: Int {
        cells.filter { $0.setCount > 0 }.count
    }

    private func fill(for sets: Int) -> Color {
        guard sets > 0 else {
            return Color.primary.opacity(0.055)
        }
        let t = min(1, Double(sets) / Double(maxSets))
        return accent.opacity(0.22 + t * 0.78)
    }
}
