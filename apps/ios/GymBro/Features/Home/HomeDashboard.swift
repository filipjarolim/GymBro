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

    static func duration(_ interval: TimeInterval) -> String {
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
            duration(value)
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

// MARK: - Greeting

struct DashboardGreeting: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(greeting)
                .font(.title2.weight(.bold))
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.abbreviated))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .gymBroAppearAnimation(index: 0)
    }

    private var greeting: LocalizedStringKey {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5 ..< 12: return "Good morning"
        case 12 ..< 17: return "Good afternoon"
        case 17 ..< 22: return "Good evening"
        default: return "Good night"
        }
    }
}

// MARK: - Streak

struct DashboardStreakCard: View {
    let streakDays: Int
    let days: [WorkoutAnalytics.DayActivity]
    let trainedToday: Bool
    let hasActiveWorkout: Bool
    let selectedDay: Date?
    let onSelect: (Date) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.gymBroAccent) private var accent
    @State private var ring: CGFloat = 0
    @State private var celebrate = false

    private var trainedCount: Int {
        days.filter { $0.workoutCount > 0 }.count
    }

    private var progress: CGFloat {
        CGFloat(trainedCount) / 7
    }

    private var atRisk: Bool {
        streakDays > 0 && !trainedToday && !hasActiveWorkout
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 16) {
                Button {
                    celebrate.toggle()
                    GymBroHaptics.softImpact()
                } label: {
                    HStack(alignment: .center, spacing: 12) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(streakDays > 0 ? AnyShapeStyle(.gymBroAccentGradient) : AnyShapeStyle(.tertiary))
                            .symbolEffect(.bounce, value: streakDays)
                            .symbolEffect(.bounce, value: celebrate)
                            .symbolEffect(
                                .variableColor.iterative.reversing,
                                options: .repeating,
                                isActive: streakDays > 0 && trainedToday && !reduceMotion
                            )
                            .symbolEffect(
                                .pulse,
                                options: .repeating,
                                isActive: atRisk && !reduceMotion
                            )
                            .frame(width: 36, height: 36)

                        VStack(alignment: .leading, spacing: 0) {
                            Text(streakDays, format: .number)
                                .font(.system(size: 48, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText(value: Double(streakDays)))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Text("Day streak")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(DashboardPressStyle())
                .accessibilityLabel(Text("\(streakDays) day streak"))

                Spacer(minLength: 8)

                weekRing
            }

            statusLine

            weekOrbs
        }
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .gymBroAppearAnimation(index: 1)
        .onAppear { animateRing(to: progress, initial: true) }
        .onChange(of: progress) { _, new in
            animateRing(to: new, initial: false)
        }
        .onChange(of: streakDays) { previous, next in
            if next > previous {
                GymBroHaptics.success()
            }
        }
    }

    private var weekRing: some View {
        ZStack {
            Circle()
                .stroke(Color(.tertiarySystemFill), lineWidth: 7)
            Circle()
                .trim(from: 0, to: ring)
                .stroke(.gymBroAccentGradient, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(trainedCount)")
                    .font(.headline.monospacedDigit())
                    .contentTransition(.numericText())
                Text("of 7")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 72, height: 72)
        .accessibilityLabel(Text("\(trainedCount) of 7"))
    }

    @ViewBuilder
    private var statusLine: some View {
        if atRisk {
            if reduceMotion {
                atRiskLabel
            } else {
                atRiskLabel.modifier(DashboardBreathModifier())
            }
        } else if trainedToday {
            Label("Trained today", systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.gymBroAccent)
                .symbolEffect(.bounce, value: trainedToday)
        } else if streakDays == 0 {
            Text("Finish a workout to start a streak")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var atRiskLabel: some View {
        Label("Train today to keep it", systemImage: "exclamationmark.circle.fill")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.gymBroAccent)
            .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
    }

    private var weekOrbs: some View {
        ZStack {
            Capsule()
                .fill(Color(.tertiarySystemFill))
                .frame(height: 3)
                .padding(.horizontal, 18)
            HStack(spacing: 0) {
                ForEach(days) { day in
                    let isSelected = selectedDay.map { Calendar.current.isDate($0, inSameDayAs: day.day) } ?? false
                    let isToday = Calendar.current.isDateInToday(day.day)
                    Button {
                        onSelect(day.day)
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .fill(day.workoutCount > 0 ? AnyShapeStyle(.gymBroAccentGradient) : AnyShapeStyle(Color(.quaternarySystemFill)))
                                    .frame(width: isSelected ? 16 : 12, height: isSelected ? 16 : 12)
                                    .shadow(color: isSelected ? accent.opacity(0.45) : .clear, radius: 6, y: 2)
                                if isToday {
                                    Circle()
                                        .strokeBorder(.gymBroAccent, lineWidth: 1.5)
                                        .frame(width: 22, height: 22)
                                }
                            }
                            .frame(height: 24)
                            Text(day.day, format: .dateTime.weekday(.narrow))
                                .font(.caption2.weight(isToday || isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected || isToday ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.secondary))
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(day.day, format: .dateTime.weekday(.wide).month(.abbreviated).day()))
                    .accessibilityValue(Text("\(day.setCount) sets"))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .animation(GymBroMotion.muscleHeat, value: selectedDay)
        .animation(GymBroMotion.muscleHeat, value: days.map(\.workoutCount))
    }

    private func animateRing(to value: CGFloat, initial: Bool) {
        if reduceMotion {
            ring = value
            return
        }
        let animation: Animation = initial
            ? GymBroMotion.celebrate.delay(0.12)
            : GymBroMotion.muscleHeat
        withAnimation(animation) {
            ring = value
        }
    }
}

private struct DashboardBreathModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .phaseAnimator([0.55, 1]) { view, phase in
                view.opacity(phase)
            } animation: { _ in
                .easeInOut(duration: 1.35)
            }
    }
}

// MARK: - Week chart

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
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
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
                            .foregroundStyle(selected ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.secondary))
                        Text(DashboardFormat.compact(total(for: item), metric: item))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(selected ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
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
                                .fill(.gymBroAccent(opacity: 0.16))
                                .matchedGeometryEffect(id: "metric-pill", in: metricSpace)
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
                        .fill(Color(.tertiarySystemFill))
                    if amount > 0 || isSelected {
                        Capsule()
                            .fill(isSelected || selectedDay == nil ? AnyShapeStyle(.gymBroAccentGradient) : AnyShapeStyle(.gymBroAccent(opacity: 0.38)))
                            .frame(height: grown ? height : 4)
                            .shadow(color: isSelected ? accent.opacity(0.4) : .clear, radius: 8, y: 3)
                    }
                }
                .frame(height: plotHeight)
                .animation(reduceMotion ? .linear(duration: 0) : GymBroMotion.stagger(index: index, base: 0.04), value: grown)
                .animation(GymBroMotion.muscleHeat, value: height)

                Text(day.day, format: .dateTime.weekday(.narrow))
                    .font(.caption2.weight(isToday || isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected || isToday ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.secondary))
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

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trend")
                        .font(.headline)
                    Text("8 weeks")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let selected {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(selected.weekStart, format: .dateTime.month(.abbreviated).day())
                            .font(.caption.weight(.semibold))
                        Text(DashboardFormat.volume(selected.volumeKg))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }

            Chart(weeks) { bucket in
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

                if let selected, selected.weekStart == bucket.weekStart {
                    PointMark(
                        x: .value("Week", bucket.weekStart, unit: .weekOfYear),
                        y: .value("Volume", bucket.volumeKg)
                    )
                    .foregroundStyle(.gymBroAccent)
                    .symbolSize(80)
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
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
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

// MARK: - Quick actions

struct DashboardQuickActions: View {
    let active: WorkoutSession?
    let restEndsAt: Date?
    let lastSession: WorkoutSession?
    let streakDays: Int
    let trainedToday: Bool
    let todayCalories: Double
    let todayProtein: Double
    let hasHistory: Bool
    let onResume: () -> Void
    let onStart: () -> Void
    let onRepeat: (String) -> Void
    let onFood: () -> Void
    let onJournal: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let active, active.isStrengthWorkout {
                Button(action: onResume) {
                    HStack(spacing: 14) {
                        actionIcon("figure.strengthtraining.traditional", pulsing: !reduceMotion)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("In progress")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(active.name)
                                .font(.headline)
                                .lineLimit(1)
                            DashboardRestOrSets(endsAt: restEndsAt, setCount: active.totalSets)
                        }
                        Spacer(minLength: 8)
                        WorkoutElapsedTimerView(
                            startedAt: active.startedAt,
                            style: .system(.title3, design: .rounded, weight: .semibold)
                        )
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassEffect(.regular, in: .rect(cornerRadius: 22))
                }
                .buttonStyle(DashboardPressStyle())
            } else {
                Button(action: onStart) {
                    HStack(spacing: 14) {
                        actionIcon("play.fill", pulsing: false)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Start workout")
                                .font(.headline)
                            Text(startSubtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassEffect(.regular, in: .rect(cornerRadius: 22))
                }
                .buttonStyle(DashboardPressStyle())
            }

            let tiles = secondaryTiles
            if tiles.count == 1, let tile = tiles.first {
                tileButton(tile, fillsWidth: true)
            } else if !tiles.isEmpty {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(tiles) { tile in
                        tileButton(tile, fillsWidth: false)
                    }
                }
            }
        }
        .gymBroAppearAnimation(index: 3)
    }

    private var startSubtitle: String {
        if streakDays > 0, !trainedToday {
            return L10n.text("Train today to keep it")
        }
        if trainedToday {
            return L10n.text("Add another session")
        }
        if let lastSession {
            let relative = (lastSession.endedAt ?? lastSession.startedAt)
                .formatted(.relative(presentation: .named).locale(AppLanguageController.resolvedLocale))
            return L10n.text("Last was \(relative)")
        }
        return L10n.text("Log your first session")
    }

    private var secondaryTiles: [DashboardTile] {
        var tiles: [DashboardTile] = []
        if active == nil, let lastSession {
            let volume = WorkoutAnalytics.volumeKg(of: lastSession)
            let detail = volume > 0
                ? "\(L10n.text("\(lastSession.totalSets) sets")) · \(DashboardFormat.volume(volume))"
                : L10n.text("\(lastSession.totalSets) sets")
            tiles.append(
                DashboardTile(
                    id: "repeat",
                    title: L10n.text("Repeat"),
                    subtitle: "\(lastSession.name) · \(detail)",
                    systemImage: "arrow.counterclockwise",
                    action: { onRepeat(lastSession.name) }
                )
            )
        }
        if todayCalories > 0 {
            tiles.append(
                DashboardTile(
                    id: "food",
                    title: L10n.text("\(Int(todayCalories.rounded())) kcal"),
                    subtitle: L10n.text("\(Int(todayProtein.rounded())) g protein"),
                    systemImage: "fork.knife",
                    action: onFood
                )
            )
        } else {
            tiles.append(
                DashboardTile(
                    id: "food",
                    title: L10n.text("Log a meal"),
                    subtitle: L10n.text("Nothing logged today"),
                    systemImage: "fork.knife",
                    action: onFood
                )
            )
        }
        if hasHistory {
            tiles.append(
                DashboardTile(
                    id: "journal",
                    title: L10n.text("Journal"),
                    subtitle: L10n.text("History, levels, and stats"),
                    systemImage: "book.closed.fill",
                    action: onJournal
                )
            )
        }
        return tiles
    }

    @ViewBuilder
    private func tileButton(_ tile: DashboardTile, fillsWidth: Bool) -> some View {
        Button {
            tile.action?()
        } label: {
            tileLabel(tile)
                .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
        }
        .buttonStyle(DashboardPressStyle())
    }

    private func tileLabel(_ tile: DashboardTile) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            actionIcon(tile.systemImage, pulsing: false)
            VStack(alignment: .leading, spacing: 3) {
                Text(tile.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(tile.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }

    private func actionIcon(_ systemImage: String, pulsing: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .foregroundStyle(.gymBroAccent)
            .frame(width: 36, height: 36)
            .background(.gymBroAccent(opacity: 0.14), in: Circle())
            .symbolEffect(.bounce, value: systemImage)
            .symbolEffect(.pulse, options: .repeating, isActive: pulsing)
    }
}

private struct DashboardTile: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let action: (() -> Void)?
}

private struct DashboardRestOrSets: View {
    let endsAt: Date?
    let setCount: Int

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = endsAt?.timeIntervalSince(context.date) ?? 0
            if remaining > 0 {
                HStack(spacing: 6) {
                    Text("Rest")
                    Text(WorkoutFormatting.duration(remaining))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.gymBroAccent)
            } else {
                Text("\(setCount) sets")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Muscle + recent

struct DashboardMuscleCard: View {
    let intensities: [MuscleGroup: Double]
    let top: MuscleGroup?

    var body: some View {
        NavigationLink {
            MuscleSetLevelsView()
                .toolbar(.visible, for: .navigationBar)
                .navigationTitle("Set Levels")
                .navigationBarTitleDisplayMode(.inline)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Image(systemName: "figure.stand")
                        .font(.title2)
                        .foregroundStyle(.gymBroAccent)
                        .symbolEffect(.bounce, value: top?.id)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Set Levels")
                            .font(.headline)
                        if let top {
                            Text(L10n.text("\(top.displayName) leads the last 28 days"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Muscle heat map from your logged sets")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }

                HomeMusclePreview(intensities: intensities)
                    .equatable()
                    .frame(height: 152)
            }
            .padding(16)
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
        }
        .buttonStyle(DashboardPressStyle())
        .simultaneousGesture(TapGesture().onEnded { GymBroHaptics.selection() })
        .gymBroAppearAnimation(index: 4)
    }
}

struct DashboardRecentSessions: View {
    let sessions: [WorkoutSession]
    let onSeeAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent")
                    .font(.title3.bold())
                Spacer()
                Button(action: onSeeAll) {
                    Text("See all")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.gymBroAccent)
            }

            ForEach(Array(sessions.prefix(3).enumerated()), id: \.element.id) { index, session in
                NavigationLink {
                    WorkoutHistoryDetailView(session: session)
                        .toolbar(.visible, for: .navigationBar)
                } label: {
                    recentRow(session)
                }
                .buttonStyle(DashboardPressStyle())
                .simultaneousGesture(TapGesture().onEnded { GymBroHaptics.selection() })
                .gymBroAppearAnimation(index: index + 5)
            }
        }
    }

    private func recentRow(_ session: WorkoutSession) -> some View {
        let volume = WorkoutAnalytics.volumeKg(of: session)
        return HStack(spacing: 12) {
            Image(systemName: "figure.strengthtraining.traditional")
                .foregroundStyle(.gymBroAccent)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text(session.name)
                    .font(.headline)
                Text(WorkoutFormatting.shortDate(session.endedAt ?? session.startedAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(WorkoutFormatting.duration(session.duration))
                    .font(.subheadline.monospacedDigit())
                Text(volume > 0 ? DashboardFormat.volume(volume) : L10n.text("\(session.totalSets) sets"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}

struct DashboardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(GymBroMotion.press, value: configuration.isPressed)
    }
}
