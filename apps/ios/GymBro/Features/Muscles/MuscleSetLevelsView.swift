import SwiftUI

struct MuscleSetLevelsView: View {
    @Environment(WorkoutStore.self) private var store

    @State private var bodySide: MuscleBodySide = .front
    @State private var selected: MuscleGroup?
    @State private var isBackfillingTags = false
    @State private var periodDays = 28

    private var gymHistory: [WorkoutSession] {
        store.history.filter(\.isStrengthWorkout)
    }

    private var levels: [WorkoutAnalytics.MuscleSetLevel] {
        WorkoutAnalytics.muscleSetLevels(from: gymHistory, periodDays: periodDays)
    }

    private var intensityMap: [MuscleGroup: Double] {
        Dictionary(uniqueKeysWithValues: levels.map { ($0.group, $0.intensity) })
    }

    private var periodStart: Date {
        Calendar.current.date(byAdding: .day, value: -periodDays, to: .now) ?? .now
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: GymBroSpacing.lg) {
                    header
                    periodPicker

                    if levels.isEmpty {
                        emptyState
                    } else {
                        summaryHero
                        mapSection
                        if let selected {
                            muscleDetailCard(for: selected)
                                .id("detail-\(selected.id)")
                        }
                        breakdownSection(proxy: proxy)
                    }
                }
                .gymBroScreenPadding()
                .padding(.bottom, GymBroSpacing.xxxl)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.clear)
        .animation(GymBroMotion.muscleHeat, value: levels.map(\.totalSets))
        .task(id: gymHistory.count) { await backfillMissingTagsIfNeeded() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Set Levels")
                .font(.title2.bold())
            Text(L10n.text("Average weekly sets over \(periodDays) days"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if isBackfillingTags {
                Label("Syncing muscle tags from wger…", systemImage: "arrow.triangle.2.circlepath")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .symbolEffect(.rotate, options: .repeating, value: isBackfillingTags)
            }
        }
        .gymBroAppearAnimation(index: 0)
    }

    private var periodOptions: [Int] { [7, 28, 90] }

    private var periodPicker: some View {
        Picker("Period", selection: $periodDays) {
            Text("7d").tag(7)
            Text("28d").tag(28)
            Text("90d").tag(90)
        }
        .pickerStyle(.segmented)
        .onChange(of: periodDays) { _, _ in GymBroHaptics.selection() }
        .gymBroSwipeCycleSegment(selection: $periodDays, segments: periodOptions)
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No muscle data yet",
            systemImage: "figure.strengthtraining.traditional",
            description: Text("Log gym sets with wger exercises to heat-map muscle groups.")
        )
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
    }

    @ViewBuilder
    private var summaryHero: some View {
        if let top = levels.first {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Top focus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    MuscleGlyphLabel(group: top.group, glyphSize: 26, font: .headline)
                    Text(L10n.text("\(top.averageWeeklySets) sets / week · \(top.group.volumeLabel(averageWeeklySets: top.averageWeeklySets))"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                ZStack {
                    Circle()
                        .stroke(Color(.tertiarySystemFill), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: top.intensity)
                        .stroke(.gymBroAccentGradient, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 52, height: 52)
            }
            .padding(16)
            .glassEffect(.regular, in: .rect(cornerRadius: 20))
            .gymBroAppearAnimation(index: 1)
        }
    }

    private var mapSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            MuscleBodyMapView(
                side: $bodySide,
                intensities: intensityMap,
                selected: $selected
            )
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .gymBroAppearAnimation(index: 2)
    }

    private func muscleDetailCard(for group: MuscleGroup) -> some View {
        let level = levels.first { $0.group == group }
        let contributions = WorkoutMuscleIntel.contributions(for: group, in: gymHistory, since: periodStart)

        return VStack(alignment: .leading, spacing: 12) {
            MuscleGlyphLabel(group: group, glyphSize: 26, font: .headline)

            if let level {
                Text(L10n.text("\(level.totalSets) sets total · \(level.averageWeeklySets) / week"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            if contributions.isEmpty {
                Text("No logged exercises for this muscle in the selected period.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Exercises")
                    .font(.subheadline.weight(.semibold))
                ForEach(contributions.prefix(5)) { item in
                    HStack {
                        Text(item.name)
                            .lineLimit(1)
                        Spacer()
                        Text("\(item.setCount) sets")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .font(.caption)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    private func breakdownSection(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Per muscle")
                .font(.headline)

            ForEach(Array(levels.enumerated()), id: \.element.id) { index, level in
                muscleRow(level)
                    .id(level.id)
                    .gymBroAppearAnimation(index: index + 3)
            }
        }
        .onChange(of: selected) { _, newValue in
            guard let newValue else { return }
            withAnimation(GymBroMotion.muscleHeat) {
                proxy.scrollTo(newValue.id, anchor: .center)
            }
        }
    }

    private func muscleRow(_ level: WorkoutAnalytics.MuscleSetLevel) -> some View {
        let isSelected = selected == level.group
        return Button {
            withAnimation(GymBroMotion.muscleHeat) {
                selected = selected == level.group ? nil : level.group
                bodySide = level.group.showsOnFront ? .front : .back
            }
            GymBroHaptics.selection()
        } label: {
            HStack(spacing: 12) {
                MuscleGlyph(group: level.group, size: 28)
                    .foregroundStyle(.gymBroAccent)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 4) {
                    Text(level.group.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(L10n.text("\(level.averageWeeklySets) sets / week"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                MuscleLevelBar(intensity: level.intensity)
                    .frame(width: 88, height: 8)
            }
            .padding(14)
            .glassEffect(.regular, in: .rect(cornerRadius: 16))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.gymBroAccent(opacity: 0.45), lineWidth: 1.5)
                }
            }
            .background(isSelected ? Color.primary.opacity(0.03) : .clear, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .animation(GymBroMotion.muscleHeat, value: isSelected)
    }

    private func backfillMissingTagsIfNeeded() async {
        let missingIDs = Set(
            gymHistory.flatMap(\.exercises)
                .filter { $0.muscleGroupRawValues.isEmpty }
                .compactMap(\.wgerExerciseID)
        )
        guard !missingIDs.isEmpty else { return }
        isBackfillingTags = true
        defer { isBackfillingTags = false }
        for id in missingIDs.prefix(24) {
            _ = await ExerciseMuscleResolver.shared.fetchAndCache(wgerExerciseID: id)
        }
    }
}

private struct MuscleTargetChip: View {
    @Environment(\.gymBroAccent) private var accent
    let group: MuscleGroup
    let sets: Int
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                MuscleGlyph(group: group, size: 32)
                    .foregroundStyle(accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(group.displayName)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Text("\(sets) sets")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .padding(12)
            .frame(width: 104, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: 14))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(accent.opacity(0.35), lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .animation(GymBroMotion.muscleHeat, value: isSelected)
    }
}

private struct MuscleLevelBar: View {
    let intensity: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color(.tertiarySystemFill))
                Capsule()
                    .fill(.gymBroAccentGradient)
                    .frame(width: max(4, geo.size.width * intensity))
            }
        }
        .animation(GymBroMotion.muscleHeat, value: intensity)
    }
}

struct WorkoutTargetMusclesStrip: View {
    let exercises: [WorkoutExerciseEntry]
    @Binding var selected: MuscleGroup?
    init(
        exercises: [WorkoutExerciseEntry],
        selected: Binding<MuscleGroup?> = .constant(nil),
        pulseTrigger: Int = 0
    ) {
        self.exercises = exercises
        _selected = selected
        _ = pulseTrigger
    }

    private var aggregates: [(MuscleGroup, Int)] {
        WorkoutMuscleIntel.aggregateSetCounts(in: exercises)
            .sorted { $0.value > $1.value }
            .map { ($0.key, $0.value) }
    }

    var body: some View {
        let top = aggregates.prefix(6)
        if top.isEmpty {
            EmptyView()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(top.enumerated()), id: \.element.0) { index, item in
                        let (group, sets) = item
                        MuscleTargetChip(
                            group: group,
                            sets: sets,
                            isSelected: selected == group
                        ) {
                            withAnimation(GymBroMotion.muscleHeat) {
                                selected = selected == group ? nil : group
                            }
                            GymBroHaptics.selection()
                        }
                        .gymBroAppearAnimation(index: index)
                    }
                }
            }
        }
    }
}
