import SwiftUI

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
    let onRepeat: (WorkoutSession) -> Void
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
                                .foregroundStyle(.gymBroInkSecondary)
                            Text(active.name)
                                .font(.headline)
                                .foregroundStyle(.gymBroInk)
                                .lineLimit(1)
                            DashboardRestOrSets(endsAt: restEndsAt, setCount: active.totalSets)
                        }
                        Spacer(minLength: 8)
                        WorkoutElapsedTimerView(
                            startedAt: active.startedAt,
                            style: .system(.title3, design: .rounded, weight: .semibold)
                        )
                        .foregroundStyle(.gymBroInk)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.gymBroInkTertiary)
                    }
                    .homeGlassCard(cornerRadius: 22, padding: 16)
                }
                .buttonStyle(DashboardPressStyle())
            } else {
                Button(action: onStart) {
                    HStack(spacing: 14) {
                        actionIcon("play.fill", pulsing: false)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Start workout")
                                .font(.headline)
                                .foregroundStyle(.gymBroInk)
                            Text(startSubtitle)
                                .font(.caption)
                                .foregroundStyle(.gymBroInkSecondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.gymBroInkTertiary)
                    }
                    .homeGlassCard(cornerRadius: 22, padding: 16)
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
                    action: { onRepeat(lastSession) }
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
                    .foregroundStyle(.gymBroInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(tile.subtitle)
                    .font(.caption)
                    .foregroundStyle(.gymBroInkSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .homeGlassCard(cornerRadius: 20, padding: 14, minHeight: 118)
    }

    private func actionIcon(_ systemImage: String, pulsing: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .foregroundStyle(.gymBroAccent)
            .frame(width: 36, height: 36)
            .background(
                .gymBroAccent(opacity: 0.14),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .symbolEffect(.bounce, value: systemImage)
            .symbolEffect(.pulse, options: .repeating, isActive: pulsing)
    }
}

struct DashboardTile: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let action: (() -> Void)?
}

struct DashboardRestOrSets: View {
    let endsAt: Date?
    let setCount: Int

    var body: some View {
        if let endsAt, RestDeadline.wait(until: endsAt, now: .now) != nil {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = endsAt.timeIntervalSince(context.date)
                if remaining > 0 {
                    HStack(spacing: 6) {
                        Text("Rest")
                        Text(WorkoutFormatting.duration(remaining))
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.gymBroAccent)
                } else {
                    setLine
                }
            }
        } else {
            setLine
        }
    }

    private var setLine: some View {
        Text("\(setCount) sets")
            .font(.caption)
            .foregroundStyle(.gymBroInkSecondary)
    }
}
