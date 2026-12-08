import Charts
import SwiftUI

struct WorkoutStatsView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(FoodDiaryStore.self) private var food
    @Environment(EntitlementStore.self) private var entitlements
    @State private var showPaywall = false
    @State private var selectedWeek: Date?
    @State private var liftName: String?

    private var gymHistory: [WorkoutSession] {
        let all = store.history.filter(\.isStrengthWorkout)
        guard let cutoff = entitlements.historyCutoffDate() else { return all }
        return all.filter { ($0.endedAt ?? $0.startedAt) >= cutoff }
    }

    private var showsAdvancedInsights: Bool {
        entitlements.allows(.advancedInsights)
    }

    private var weekly: [WorkoutAnalytics.WeekVolume] {
        WorkoutAnalytics.weeklyVolume(from: gymHistory, weeks: 8)
    }

    private var finishedSessions: [WorkoutSession] {
        gymHistory.filter { $0.endedAt != nil }
    }

    private var activityDays: [WorkoutAnalytics.DayActivity] {
        WorkoutAnalytics.dailyActivity(from: gymHistory, dayCount: 16 * 7)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ActivityHeatmapView(days: activityDays, weeks: 16)
                    .gymBroAppearAnimation(index: 0)

                summaryCards
                foodSummary
                if showsAdvancedInsights {
                    NavigationLink {
                        MuscleSetLevelsView()
                    } label: {
                        Label("Open Set Levels", systemImage: "figure.stand")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .glassEffect(.regular, in: .rect(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .gymBroAppearAnimation(index: 3)
                } else {
                    Button {
                        showPaywall = true
                    } label: {
                        HStack(spacing: GymBroSpacing.md) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.text("Set Levels"))
                                    .font(.subheadline.weight(.semibold))
                                Text(L10n.text("Heat maps on Pro — overview stays free"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(L10n.text("Plans"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(GymBroSpacing.md)
                        .glassEffect(.regular, in: .rect(cornerRadius: GymBroSpacing.Radius.card))
                    }
                    .buttonStyle(.plain)
                }
                if showsAdvancedInsights, let progress = selectedLiftSeries {
                    liftChart(progress)
                }
                if weekly.allSatisfy({ $0.setCount == 0 }) {
                    ContentUnavailableView(
                        "No stats yet",
                        systemImage: "chart.bar",
                        description: Text("Finish gym sessions to see weekly trends.")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                } else if showsAdvancedInsights {
                    weeklySetsChart
                    weeklyVolumeChart
                } else {
                    Button {
                        showPaywall = true
                    } label: {
                        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
                            Text(L10n.text("Weekly charts"))
                                .font(.headline)
                            Text(L10n.text("Sets and volume trends are on Pro. The cards above stay free."))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                            Text(L10n.text("See plans"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.gymBroAccent)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(GymBroSpacing.lg)
                        .glassEffect(.regular, in: .rect(cornerRadius: GymBroSpacing.Radius.card))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, GymBroSpacing.sm)
                }
            }
            .gymBroScreenPadding()
            .padding(.vertical, GymBroSpacing.lg)
        }
        .scrollContentBackground(.hidden)
        .background(Color.clear)
        .sensoryFeedback(.impact(weight: .light), trigger: store.actionTick)
        .animation(GymBroMotion.muscleHeat, value: weekly.map(\.setCount))
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }

    private var summaryCards: some View {
        HStack(spacing: 12) {
            statCard(
                title: "Workouts",
                value: "\(finishedSessions.count)",
                symbol: "dumbbell.fill",
                index: 0,
                animateTrigger: finishedSessions.count
            )
            statCard(
                title: "Total sets",
                value: "\(WorkoutAnalytics.totalSets(in: gymHistory))",
                symbol: "list.number",
                index: 1,
                animateTrigger: WorkoutAnalytics.totalSets(in: gymHistory)
            )
            statCard(
                title: "Streak",
                value: L10n.text("\(store.snapshot.streakDays)d"),
                symbol: "flame.fill",
                index: 2,
                animateTrigger: store.snapshot.streakDays
            )
        }
    }

    private var foodDayTotals: [(day: Date, totals: FoodDayTotals)] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: food.entries) { calendar.startOfDay(for: $0.loggedAt) }
        return grouped.map { day, entries in
            (day, FoodDayTotals.summing(entries))
        }
        .sorted { $0.day > $1.day }
    }

    private var foodSummary: some View {
        let days = foodDayTotals
        let average = days.isEmpty ? 0 : days.map(\.totals.calories).reduce(0, +) / Double(days.count)
        return VStack(alignment: .leading, spacing: 8) {
            Label("Food", systemImage: "fork.knife")
                .font(.headline)
            if days.isEmpty {
                Text("Meals you log appear on the same days as your workouts.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text("\(days.count) days · \(Int(average.rounded())) kcal average")
                    .font(.subheadline.monospacedDigit())
                if let latest = days.first {
                    Text("Last day \(Int(latest.totals.protein.rounded())) g protein · \(Int(latest.totals.carbs.rounded())) g carbs · \(Int(latest.totals.fat.rounded())) g fat")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
        .gymBroAppearAnimation(index: 3)
    }

    private func statCard<V: Equatable>(title: String, value: String, symbol: String, index: Int, animateTrigger: V) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
                .symbolEffect(.bounce, value: animateTrigger)
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .gymBroAnimatingValue(animateTrigger)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
        .gymBroAppearAnimation(index: index)
    }

    private var selectedBucket: WorkoutAnalytics.WeekVolume? {
        guard let selectedWeek else { return weekly.last { $0.setCount > 0 } }
        return weekly.min { abs($0.weekStart.timeIntervalSince(selectedWeek)) < abs($1.weekStart.timeIntervalSince(selectedWeek)) }
    }

    private var averageVolume: Double {
        let active = weekly.filter { $0.volumeKg > 0 }
        guard !active.isEmpty else { return 0 }
        return active.map(\.volumeKg).reduce(0, +) / Double(active.count)
    }

    private var liftSeries: [(name: String, points: [LiftPoint])] {
        var bestByName: [String: [LiftPoint]] = [:]
        for session in finishedSessions.sorted(by: { ($0.endedAt ?? $0.startedAt) < ($1.endedAt ?? $1.startedAt) }) {
            let when = session.endedAt ?? session.startedAt
            for exercise in session.exercises {
                guard let kg = exercise.sets.compactMap(\.weightKg).filter({ $0 > 0 }).max() else { continue }
                bestByName[exercise.name, default: []].append(LiftPoint(date: when, kg: kg))
            }
        }
        return bestByName
            .filter { $0.value.count >= 2 }
            .sorted { lhs, rhs in
                if lhs.value.count != rhs.value.count { return lhs.value.count > rhs.value.count }
                return lhs.key < rhs.key
            }
            .map { ($0.key, $0.value) }
    }

    private var selectedLiftSeries: (name: String, points: [LiftPoint])? {
        if let liftName, let match = liftSeries.first(where: { $0.name == liftName }) {
            return match
        }
        return liftSeries.first
    }

    private var weeklySetsChart: some View {
        chartCard(title: "Sets per week", detail: selectedBucket.map { "\($0.setCount) sets" }, index: 4) {
            Chart(weekly) { bucket in
                BarMark(
                    x: .value("Week", bucket.weekStart, unit: .weekOfYear),
                    y: .value("Sets", bucket.setCount)
                )
                .foregroundStyle(bucket.weekStart == selectedBucket?.weekStart ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.gymBroAccent(opacity: 0.45)))
                .cornerRadius(5)
            }
            .chartYAxis { AxisMarks(position: .leading) }
            .chartXAxis { weekAxis }
            .chartXSelection(value: $selectedWeek)
        }
    }

    private var weeklyVolumeChart: some View {
        chartCard(
            title: "Volume",
            detail: selectedBucket.map { DashboardFormat.volume($0.volumeKg) },
            index: 5
        ) {
            Chart {
                ForEach(weekly) { bucket in
                    AreaMark(
                        x: .value("Week", bucket.weekStart, unit: .weekOfYear),
                        y: .value("Volume", bucket.volumeKg)
                    )
                    .foregroundStyle(.gymBroAccent(opacity: 0.18))
                    .interpolationMethod(.catmullRom)
                    LineMark(
                        x: .value("Week", bucket.weekStart, unit: .weekOfYear),
                        y: .value("Volume", bucket.volumeKg)
                    )
                    .foregroundStyle(.gymBroAccent)
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
                    PointMark(
                        x: .value("Week", bucket.weekStart, unit: .weekOfYear),
                        y: .value("Volume", bucket.volumeKg)
                    )
                    .foregroundStyle(.gymBroAccent)
                    .symbolSize(bucket.weekStart == selectedBucket?.weekStart ? 80 : 28)
                }
                if averageVolume > 0 {
                    RuleMark(y: .value("Average", averageVolume))
                        .foregroundStyle(.secondary.opacity(0.7))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
            }
            .chartYAxis { AxisMarks(position: .leading) }
            .chartXAxis { weekAxis }
            .chartXSelection(value: $selectedWeek)
        }
    }

    private func liftChart(_ progress: (name: String, points: [LiftPoint])) -> some View {
        let delta = (progress.points.last?.kg ?? 0) - (progress.points.first?.kg ?? 0)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                liftMenu(progress.name)
                Spacer(minLength: 8)
                Text(signedKg(delta))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(delta >= 0 ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
            }
            Chart(progress.points) { point in
                AreaMark(
                    x: .value("Day", point.date),
                    y: .value("kg", point.kg)
                )
                .foregroundStyle(.gymBroAccent(opacity: 0.16))
                .interpolationMethod(.catmullRom)
                LineMark(
                    x: .value("Day", point.date),
                    y: .value("kg", point.kg)
                )
                .foregroundStyle(.gymBroAccent)
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.5))
                PointMark(
                    x: .value("Day", point.date),
                    y: .value("kg", point.kg)
                )
                .foregroundStyle(.gymBroAccent)
                .symbolSize(point.date == progress.points.last?.date ? 70 : 36)
                .annotation(position: .top, spacing: 2) {
                    if point.date == progress.points.last?.date {
                        Text(kgLabel(point.kg))
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .chartYScale(domain: WorkoutAnalytics.chartDomain(for: progress.points.map(\.kg)))
            .chartYAxis { AxisMarks(position: .leading) }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .frame(height: 200)
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
        .gymBroAppearAnimation(index: 6)
    }

    @ViewBuilder
    private func liftMenu(_ name: String) -> some View {
        if liftSeries.count > 1 {
            Menu {
                ForEach(liftSeries, id: \.name) { series in
                    Button(series.name) { liftName = series.name }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(name)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(L10n.text("Lift")))
            .accessibilityValue(Text(name))
        } else {
            Text(name)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private func signedKg(_ kg: Double) -> String {
        let number = kgLabel(abs(kg))
        if kg > 0.05 { return "+\(number)" }
        if kg < -0.05 { return "−\(number)" }
        return number
    }

    private func kgLabel(_ kg: Double) -> String {
        let fraction = kg.rounded() == kg ? 0 : 1
        let number = kg.formatted(.number.precision(.fractionLength(fraction)))
        return "\(number) kg"
    }

    private var weekAxis: some AxisContent {
        AxisMarks(values: .automatic(desiredCount: 4)) { _ in
            AxisGridLine()
            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
        }
    }

    private func chartCard<ChartBody: View>(
        title: String,
        detail: String?,
        index: Int,
        @ViewBuilder chart: () -> ChartBody
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 8)
                if let detail {
                    Text(detail)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            chart()
                .frame(height: 200)
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
        .gymBroAppearAnimation(index: index)
    }
}

private struct LiftPoint: Identifiable {
    var date: Date
    var kg: Double
    var id: Date { date }
}
