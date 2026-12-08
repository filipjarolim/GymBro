import Charts
import SwiftUI

struct FoodJournalDay: Hashable {
    let start: Date
}

struct ActivityJournalView: View {
    @Environment(WorkoutStore.self) private var store
    @State private var segment: JournalSegment = .history
    @State private var showReview = false

    enum JournalSegment: String, CaseIterable, Identifiable {
        case history = "History"
        case levels = "Levels"
        case stats = "Stats"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Section", selection: $segment) {
                ForEach(JournalSegment.allCases) { item in
                    Text(LocalizedStringKey(item.rawValue)).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .onChange(of: segment) { _, _ in
                GymBroHaptics.selection()
            }
            .sensoryFeedback(.selection, trigger: segment)

            Text("Swipe to switch sections")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.bottom, 4)

            TabView(selection: $segment) {
                WorkoutHistoryContent()
                    .tag(JournalSegment.history)
                MuscleSetLevelsView()
                    .tag(JournalSegment.levels)
                WorkoutStatsView()
                    .tag(JournalSegment.stats)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(GymBroMotion.cardSwap, value: segment)
        }
        .background(Color.clear)
        .toolbar(.hidden, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .safeAreaPadding(.top, 58)
        .overlay(alignment: .top) {
            GymBroRootTitleBar(title: "Journal") {
                Button {
                    showReview = true
                } label: {
                    Image(systemName: "sparkles")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel(L10n.text("Week review"))
            }
            .safeAreaPadding(.top)
            .padding(.top, -12)
        }
        .navigationDestination(for: UUID.self) { id in
            if let session = store.history.filter(\.isStrengthWorkout).first(where: { $0.id == id }) {
                WorkoutHistoryDetailView(session: session)
            }
        }
        .navigationDestination(for: FoodJournalDay.self) { day in
            FoodJournalDayView(day: day.start)
        }
        .sheet(isPresented: $showReview) {
            OnDeviceReviewSheet()
        }
    }
}

private struct JournalDay: Identifiable {
    var day: Date
    var sessions: [WorkoutSession]
    var foods: [FoodLogEntry]
    var id: Date { day }
}

private struct WorkoutHistoryContent: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(FoodDiaryStore.self) private var food
    @State private var selectedWeek: Date?

    private var gymHistory: [WorkoutSession] {
        store.history.filter(\.isStrengthWorkout)
    }

    var body: some View {
        Group {
            if days.isEmpty {
                ContentUnavailableView(
                    "Nothing logged yet",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Finish a gym session or log food to see the day here.")
                )
            } else {
                List {
                    if weekly.contains(where: { $0.setCount > 0 }) {
                        Section {
                            Chart(weekly) { bucket in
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
                                .symbolSize(bucket.weekStart == selectedJournalWeek?.weekStart ? 70 : 28)
                            }
                            .chartYAxis { AxisMarks(position: .leading) }
                            .chartXAxis {
                                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                                }
                            }
                            .chartXSelection(value: $selectedWeek)
                            .frame(height: 156)
                            .padding(.vertical, 6)
                            .accessibilityLabel(Text("Volume per week"))
                            if let bucket = selectedJournalWeek {
                                Text("\(bucket.setCount) sets · \(DashboardFormat.volume(bucket.volumeKg))")
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        } header: {
                            Text("Progress")
                        }
                    }
                    ForEach(days) { group in
                        Section(WorkoutFormatting.dayHeader(group.day)) {
                            ForEach(group.sessions, id: \.id) { session in
                                NavigationLink(value: session.id) {
                                    WorkoutHistoryRow(session: session)
                                }
                                .listRowBackground(Color.clear)
                            }
                            if !group.foods.isEmpty {
                                NavigationLink(value: FoodJournalDay(start: group.day)) {
                                    FoodJournalRow(entries: group.foods)
                                }
                                .listRowBackground(Color.clear)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private var days: [JournalDay] {
        let calendar = Calendar.current
        var grouped: [Date: JournalDay] = [:]

        for session in gymHistory {
            let day = calendar.startOfDay(for: session.endedAt ?? session.startedAt)
            var bucket = grouped[day] ?? JournalDay(day: day, sessions: [], foods: [])
            bucket.sessions.append(session)
            grouped[day] = bucket
        }
        for entry in food.entries {
            let day = calendar.startOfDay(for: entry.loggedAt)
            var bucket = grouped[day] ?? JournalDay(day: day, sessions: [], foods: [])
            bucket.foods.append(entry)
            grouped[day] = bucket
        }

        return grouped.values
            .map { day in
                var copy = day
                copy.sessions.sort { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }
                copy.foods.sort { $0.loggedAt > $1.loggedAt }
                return copy
            }
            .sorted { $0.day > $1.day }
    }

    private var weekly: [WorkoutAnalytics.WeekVolume] {
        WorkoutAnalytics.weeklyVolume(from: gymHistory, weeks: 8)
    }

    private var selectedJournalWeek: WorkoutAnalytics.WeekVolume? {
        guard let selectedWeek else { return weekly.last { $0.setCount > 0 } }
        return weekly.min { abs($0.weekStart.timeIntervalSince(selectedWeek)) < abs($1.weekStart.timeIntervalSince(selectedWeek)) }
    }
}

private struct FoodJournalRow: View {
    let entries: [FoodLogEntry]

    private var totals: FoodDayTotals {
        FoodDayTotals.summing(entries)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "fork.knife")
                .font(.title3)
                .foregroundStyle(.gymBroAccent)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text("Food")
                    .font(.headline)
                Text("\(entries.count) logged · P \(Int(totals.protein.rounded())) · C \(Int(totals.carbs.rounded())) · F \(Int(totals.fat.rounded()))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Text("\(Int(totals.calories.rounded())) kcal")
                .font(.subheadline.monospacedDigit())
        }
        .padding(.vertical, 6)
    }
}

private struct FoodJournalDayView: View {
    @Environment(FoodDiaryStore.self) private var food
    let day: Date
    @State private var showShare = false

    private var entries: [FoodLogEntry] {
        food.entries(on: day).sorted { $0.loggedAt > $1.loggedAt }
    }

    private var totals: FoodDayTotals {
        FoodDayTotals.summing(entries)
    }

    var body: some View {
        List {
            Section {
                labeled("Energy", totals.calories, unit: "kcal", digits: 0)
                labeled("Protein", totals.protein, unit: "g", digits: 0)
                labeled("Carbs", totals.carbs, unit: "g", digits: 0)
                labeled("Fat", totals.fat, unit: "g", digits: 0)
                labeled("Fiber", totals.fiber, unit: "g", digits: 1)
                labeled("Sugars", totals.sugars, unit: "g", digits: 1)
                labeled("Saturated fat", totals.saturatedFat, unit: "g", digits: 1)
                labeled("Salt", totals.salt, unit: "g", digits: 1)
            }
            ForEach(MealSlot.allCases) { meal in
                let items = entries.filter { $0.meal == meal }
                if !items.isEmpty {
                    Section(meal.title) {
                        ForEach(items) { entry in
                            FoodLogRow(entry: entry)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(WorkoutFormatting.dayHeader(day))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !entries.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showShare = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Share this day’s food")
                }
            }
        }
        .sheet(isPresented: $showShare) {
            let share = FoodLogBuilder.shareText(
                entries: entries,
                goal: Calendar.current.isDateInToday(day) ? food.calorieGoal : nil,
                on: day
            )
            ShareActivitySheet(
                navigationTitle: "Share food",
                signInDetail: "The summary goes only to your trainer or athletes.",
                localActivityId: FoodLogBuilder.dayKey(for: day),
                kind: "food",
                title: share.title,
                summary: share.summary,
                performedAt: entries.map(\.loggedAt).max() ?? day
            )
        }
    }

    private func labeled(_ title: String, _ value: Double, unit: String, digits: Int) -> some View {
        LabeledContent(title, value: "\(String(format: "%.\(digits)f", value)) \(unit)")
    }
}
