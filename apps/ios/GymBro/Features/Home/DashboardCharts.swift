import Charts
import SwiftUI

struct DashboardWeekChart: View {
    let days: [WorkoutAnalytics.DayActivity]
    @Binding var metric: DashboardChartMetric
    let selectedDay: Date?
    let onSelect: (Date) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.gymBroAccent) private var accent
    @Namespace private var metricSpace
    @State private var grown = false

    private let plotHeight: CGFloat = 120

    private var scope: [WorkoutAnalytics.DayActivity] {
        if let selectedDay, let match = days.first(where: { Calendar.current.isDate($0.day, inSameDayAs: selectedDay) }) {
            return [match]
        }
        return days
    }

    private var maxAmount: Double {
        days.map { $0.amount(metric) }.max() ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                scopeHeading
                    .font(.headline)
                    .foregroundStyle(.gymBroInk)
                Spacer()
                Text(DashboardFormat.compact(scopeTotal, metric: metric))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.gymBroAccent)
                    .contentTransition(.numericText())
            }

            metricSwitcher

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    bar(for: day, index: index)
                }
            }
            .frame(height: plotHeight + 36)
            .animation(GymBroMotion.muscleHeat, value: metric)
            .animation(GymBroMotion.muscleHeat, value: selectedDay)

            if maxAmount == 0 {
                Text("No sessions this week")
                    .font(.caption)
                    .foregroundStyle(.gymBroInkSecondary)
            }
        }
        .homeGlassCard(cornerRadius: 24, padding: 18)
        .gymBroAppearAnimation(index: 2)
        .onAppear {
            guard !grown else { return }
            grown = true
        }
    }

    @ViewBuilder
    private var scopeHeading: some View {
        if let selectedDay, let match = days.first(where: { Calendar.current.isDate($0.day, inSameDayAs: selectedDay) }) {
            Text(match.day, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
        } else {
            Text("This week")
        }
    }

    private var scopeTotal: Double {
        scope.reduce(0) { $0 + $1.amount(metric) }
    }

    private var metricSwitcher: some View {
        HStack(spacing: 6) {
            ForEach(DashboardChartMetric.allCases) { item in
                let selected = metric == item
                Button {
                    guard metric != item else { return }
                    withAnimation(GymBroMotion.cardSwap) {
                        metric = item
                    }
                    GymBroHaptics.selection()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(selected ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.gymBroInkSecondary))
                        Text(DashboardFormat.compact(total(for: item), metric: item))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(selected ? AnyShapeStyle(.gymBroInk) : AnyShapeStyle(.gymBroInkSecondary))
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(.gymBroAccent(opacity: 0.18))
                                .matchedGeometryEffect(id: "metric-pill", in: metricSpace)
                        } else {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.gymBroFill)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func total(for metric: DashboardChartMetric) -> Double {
        scope.reduce(0) { $0 + $1.amount(metric) }
    }

    private func bar(for day: WorkoutAnalytics.DayActivity, index: Int) -> some View {
        let amount = day.amount(metric)
        let isSelected = selectedDay.map { Calendar.current.isDate($0, inSameDayAs: day.day) } ?? false
        let isToday = Calendar.current.isDateInToday(day.day)
        let height = barHeight(amount)

        return Button {
            onSelect(day.day)
        } label: {
            VStack(spacing: 8) {
                Text(isSelected ? DashboardFormat.compact(amount, metric: metric) : " ")
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(.gymBroAccent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(height: 14)

                ZStack(alignment: .bottom) {
                    Capsule()
                        .fill(Color.gymBroTrack)
                    if amount > 0 || isSelected {
                        Capsule()
                            .fill(isSelected || selectedDay == nil ? AnyShapeStyle(.gymBroAccentGradient) : AnyShapeStyle(.gymBroAccent(opacity: 0.45)))
                            .frame(height: grown ? height : 4)
                            .shadow(color: isSelected ? accent.opacity(0.4) : .clear, radius: 8, y: 3)
                    }
                }
                .frame(height: plotHeight)
                .animation(reduceMotion ? .linear(duration: 0) : GymBroMotion.stagger(index: index, base: 0.04), value: grown)
                .animation(GymBroMotion.muscleHeat, value: height)

                Text(day.day, format: .dateTime.weekday(.narrow))
                    .font(.caption2.weight(isToday || isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected || isToday ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.gymBroInkSecondary))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(DashboardPressStyle())
        .accessibilityLabel(Text(day.day, format: .dateTime.weekday(.wide).month(.abbreviated).day()))
        .accessibilityValue(Text(DashboardFormat.compact(amount, metric: metric)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func barHeight(_ amount: Double) -> CGFloat {
        guard maxAmount > 0, amount > 0 else { return 4 }
        return max(10, plotHeight * amount / maxAmount)
    }
}

// MARK: - Trend

struct DashboardTrendChart: View {
    let weeks: [WorkoutAnalytics.WeekVolume]
    @State private var selectedWeek: Date?

    private var selected: WorkoutAnalytics.WeekVolume? {
        guard let selectedWeek else { return nil }
        return weeks.min {
            abs($0.weekStart.timeIntervalSince(selectedWeek)) < abs($1.weekStart.timeIntervalSince(selectedWeek))
        }
    }

    private var averageVolume: Double {
        let active = weeks.filter { $0.volumeKg > 0 }
        guard !active.isEmpty else { return 0 }
        return active.map(\.volumeKg).reduce(0, +) / Double(active.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trend")
                        .font(.headline)
                        .foregroundStyle(.gymBroInk)
                    Text("8 weeks")
                        .font(.caption)
                        .foregroundStyle(.gymBroInkSecondary)
                }
                Spacer()
                if let selected {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(selected.weekStart, format: .dateTime.month(.abbreviated).day())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.gymBroInk)
                        Text(DashboardFormat.volume(selected.volumeKg))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.gymBroInkSecondary)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }

            Chart {
                ForEach(weeks) { bucket in
                    AreaMark(
                        x: .value("Week", bucket.weekStart, unit: .weekOfYear),
                        y: .value("Volume", bucket.volumeKg)
                    )
                    .foregroundStyle(.gymBroAccent(opacity: 0.2))
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("Week", bucket.weekStart, unit: .weekOfYear),
                        y: .value("Volume", bucket.volumeKg)
                    )
                    .foregroundStyle(.gymBroAccent)
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                    PointMark(
                        x: .value("Week", bucket.weekStart, unit: .weekOfYear),
                        y: .value("Volume", bucket.volumeKg)
                    )
                    .foregroundStyle(.gymBroAccent)
                    .symbolSize(selected?.weekStart == bucket.weekStart ? 80 : 28)
                }
                if averageVolume > 0 {
                    RuleMark(y: .value("Average", averageVolume))
                        .foregroundStyle(.secondary.opacity(0.55))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .frame(height: 148)
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            SpatialTapGesture()
                                .onEnded { value in
                                    select(at: value.location, proxy: proxy, geometry: geometry)
                                }
                        )
                }
            }
        }
        .homeGlassCard(cornerRadius: 24, padding: 18)
        .gymBroAppearAnimation(index: 3)
        .animation(GymBroMotion.muscleHeat, value: selectedWeek)
        .animation(GymBroMotion.muscleHeat, value: weeks.map(\.volumeKg))
    }

    private func select(at location: CGPoint, proxy: ChartProxy, geometry: GeometryProxy) {
        guard let plotFrame = proxy.plotFrame else { return }
        let frame = geometry[plotFrame]
        let x = location.x - frame.origin.x
        guard x >= 0, x <= frame.width, let date: Date = proxy.value(atX: x) else { return }
        guard let nearest = weeks.min(by: {
            abs($0.weekStart.timeIntervalSince(date)) < abs($1.weekStart.timeIntervalSince(date))
        }) else { return }

        if selectedWeek == nearest.weekStart {
            selectedWeek = nil
            GymBroHaptics.softImpact()
        } else {
            selectedWeek = nearest.weekStart
            GymBroHaptics.selection()
        }
    }
}
