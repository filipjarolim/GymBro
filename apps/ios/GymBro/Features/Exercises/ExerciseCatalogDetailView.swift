import Charts
import SwiftUI

struct ExerciseCatalogDetailView: View {
    enum Mode {
        case browse
        case picker(onAdd: () -> Void)
    }

    let exercise: WgerExerciseInfo
    let mode: Mode

    @Environment(WorkoutStore.self) private var store
    @State private var loadedExercise: WgerExerciseInfo?
    @State private var isLoadingDetail = false
    @State private var muscleSide: MuscleBodySide = .front
    @State private var selectedMuscle: MuscleGroup?

    private var displayExercise: WgerExerciseInfo {
        loadedExercise ?? exercise
    }

    private var historyRecords: [WorkoutAnalytics.SetRecord] {
        WorkoutAnalytics.setRecords(
            wgerExerciseID: exercise.id,
            name: exercise.displayName,
            in: store.history
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                heroImage
                    .gymBroAppearAnimation(index: 0)
                headerBlock
                    .gymBroAppearAnimation(index: 1)
                if !displayExercise.plainDescription.isEmpty {
                    Text(displayExercise.plainDescription)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .gymBroAppearAnimation(index: 2)
                }
                personalHistorySection
                    .gymBroAppearAnimation(index: 3)
                primaryAction
                    .gymBroAppearAnimation(index: 4)
            }
            .gymBroScreenPadding()
            .padding(.bottom, GymBroSpacing.xxl)
        }
        .scrollContentBackground(.hidden)
        .background(Color.clear)
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadFullDetailIfNeeded() }
        .animation(GymBroMotion.muscleHeat, value: historyRecords.count)
        .sensoryFeedback(.impact(weight: .light), trigger: historyRecords.count)
    }

    @ViewBuilder
    private var heroImage: some View {
        if let url = displayExercise.thumbnailURL {
            ThumbnailImage(url: url, maxPixel: 900, showsProgress: true)
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private var headerBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(displayExercise.displayName)
                .font(.title2.bold())
            Label(displayExercise.category.name, systemImage: "tag.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if !displayExercise.resolvedMuscleGroups.isEmpty {
                MuscleTagPills(groups: displayExercise.resolvedMuscleGroups)
                exerciseMuscleMap
            } else if !displayExercise.muscleSummary.isEmpty {
                Text(displayExercise.muscleSummary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var exerciseMuscleMap: some View {
        let groups = displayExercise.resolvedMuscleGroups
        let intensities = Dictionary(uniqueKeysWithValues: groups.map { ($0, 1.0) })
        return MuscleBodyMapView(
            side: $muscleSide,
            intensities: intensities,
            selected: $selectedMuscle,
            compact: true
        )
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
        .onAppear {
            selectedMuscle = groups.first
            muscleSide = groups.first?.showsOnFront == true ? .front : .back
        }
    }

    @ViewBuilder
    private var personalHistorySection: some View {
        if historyRecords.isEmpty {
            ContentUnavailableView(
                "No history yet",
                systemImage: "clock",
                description: Text("Log sets during workouts to see progress here.")
            )
            .frame(maxWidth: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("Your history")
                    .font(.headline)

                if historyRecords.count >= 2 {
                    Chart(historyRecords.prefix(12).reversed()) { record in
                        if let weight = record.weightKg, weight > 0 {
                            AreaMark(
                                x: .value("Date", record.date),
                                y: .value("kg", weight)
                            )
                            .foregroundStyle(.gymBroAccent(opacity: 0.16))
                            .interpolationMethod(.catmullRom)
                            LineMark(
                                x: .value("Date", record.date),
                                y: .value("kg", weight)
                            )
                            .foregroundStyle(.gymBroAccent)
                            .interpolationMethod(.catmullRom)
                            PointMark(
                                x: .value("Date", record.date),
                                y: .value("kg", weight)
                            )
                            .foregroundStyle(.gymBroAccent)
                        }
                    }
                    .chartYScale(domain: WorkoutAnalytics.chartDomain(for: historyRecords.prefix(12).compactMap(\.weightKg)))
                    .chartYAxis { AxisMarks(position: .leading) }
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        }
                    }
                    .frame(height: 180)
                }

                if let best = WorkoutAnalytics.bestWeight(on: historyRecords) {
                    Label("Best weight: \(WorkoutFormatting.weight(best))", systemImage: "trophy.fill")
                        .font(.subheadline.weight(.semibold))
                        .symbolEffect(.bounce, value: best)
                }

                Text("\(historyRecords.count) logged sets")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ForEach(historyRecords.prefix(8)) { record in
                    HStack {
                        Text(record.date, format: .dateTime.month().day())
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(record.reps) × \(WorkoutFormatting.weight(record.weightKg))")
                            .monospacedDigit()
                    }
                    .font(.subheadline)
                }
            }
            .padding(16)
            .glassEffect(.regular, in: .rect(cornerRadius: 16))
        }
    }

    @ViewBuilder
    private var primaryAction: some View {
        switch mode {
        case .browse:
            Button {
                store.logSetForExercise(
                    named: displayExercise.displayName,
                    wgerExerciseID: displayExercise.id,
                    reps: historyRecords.first?.reps ?? 10,
                    weightKg: historyRecords.first?.weightKg
                )
                if !store.isShowingActiveWorkout, store.hasActiveWorkout {
                    store.resumeActiveWorkout()
                }
            } label: {
                Label("Log set", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.gymBroGlass)
        case .picker(let onAdd):
            Button {
                onAdd()
            } label: {
                Label("Add to workout", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.gymBroGlass)
        }
    }

    private func loadFullDetailIfNeeded() async {
        guard exercise.thumbnailURL == nil, exercise.plainDescription.isEmpty else { return }
        isLoadingDetail = true
        defer { isLoadingDetail = false }
        if let loaded = try? await WgerAPI.shared.fetchExercise(id: exercise.id) {
            loadedExercise = loaded
            let groups = loaded.resolvedMuscleGroups
            if !groups.isEmpty {
                ExerciseMuscleCache.store(groups: groups, forWgerExerciseID: loaded.id)
            }
        }
    }
}
