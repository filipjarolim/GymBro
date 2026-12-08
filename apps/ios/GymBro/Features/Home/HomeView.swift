import SwiftUI

struct HomeView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(FoodDiaryStore.self) private var food
    @Environment(SupplementStore.self) private var supplements
    @Environment(AthletePulse.self) private var pulse
    @Environment(GymBroTheme.self) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var showNewWorkout = false
    @State private var selectedDay: Date?

    private var gymHistory: [WorkoutSession] {
        store.history.filter(\.isStrengthWorkout)
    }

    private var activitySessions: [WorkoutSession] {
        var sessions = store.history
        if let active = store.activeSession {
            sessions.append(active)
        }
        return sessions
    }

    private var days: [WorkoutAnalytics.DayActivity] {
        WorkoutAnalytics.dailyActivity(from: activitySessions)
    }

    private struct HomeReadout {
        var pulse: AthletePulseSnapshot
        var trainedToday: Bool
        var days: [WorkoutAnalytics.DayActivity]
    }

    private var hasActiveWorkout: Bool {
        store.activeSession?.isStrengthWorkout == true
    }

    private var pulseSnapshot: AthletePulseSnapshot {
        pulse.snapshot(
            food: food,
            supplements: supplements,
            workouts: store,
            sex: theme.sex
        )
    }

    var body: some View {
        let snapshot = pulseSnapshot
        let readout = HomeReadout(pulse: snapshot, trainedToday: snapshot.trainedToday, days: days)
        return GeometryReader { geo in
            let bottomChrome = max(geo.safeAreaInsets.bottom, 12)
            let metrics = HomeRhythm.metrics(
                height: max(0, geo.size.height - bottomChrome),
                width: geo.size.width,
                dynamicType: dynamicTypeSize
            )

            Group {
                if metrics.scrolls {
                    ScrollView {
                        homeColumn(readout, metrics: metrics, pinned: false)
                            .padding(.bottom, bottomChrome)
                    }
                } else {
                    homeColumn(readout, metrics: metrics, pinned: true)
                        .padding(.bottom, bottomChrome)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                }
            }
        }
        .background(HomeCleanBackground())
        .toolbar(.hidden, for: .navigationBar)
        .animation(GymBroMotion.cardSwap, value: store.activeSession?.id)
        .animation(GymBroMotion.muscleHeat, value: store.snapshot.streakDays)
        .sheet(isPresented: $showNewWorkout) {
            NewWorkoutSheet()
        }
        .task {
            if HealthKitService.shared.isAuthorized {
                await pulse.refreshHealth()
            }
        }
    }

    @ViewBuilder
    private func homeColumn(_ readout: HomeReadout, metrics: HomeRhythm.Metrics, pinned: Bool) -> some View {
        VStack(alignment: .leading, spacing: pinned ? 0 : metrics.gap) {
            homeHeader
                .padding(.top, pinned ? GymBroSpacing.sm : GymBroSpacing.xs)
            if pinned { Spacer(minLength: metrics.gap) }
            statsStrip(readout, metrics: metrics)
                .layoutPriority(1)
            if pinned { Spacer(minLength: metrics.gap) }
            quickActionsGrid(readout, metrics: metrics)
                .layoutPriority(2)
            if pinned { Spacer(minLength: metrics.gap) }
            primaryWorkoutButton(readout)
                .layoutPriority(3)
                .padding(.bottom, GymBroSpacing.sm)
        }
        .padding(.horizontal, metrics.horizontalInset)
    }

    // MARK: - Header

    private var homeHeader: some View {
        HStack(alignment: .top, spacing: GymBroSpacing.md) {
            VStack(alignment: .leading, spacing: GymBroSpacing.xxs) {
                Text(greeting)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.gymBroInkSecondary)
                Text(GymBroManifest.productName)
                    .font(GymBroType.largeTitle)
                    .foregroundStyle(.gymBroInk)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: GymBroSpacing.sm)
            if hasActiveWorkout, let active = store.activeSession {
                Button {
                    store.resumeActiveWorkout()
                } label: {
                    HStack(spacing: GymBroSpacing.xs) {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 7, height: 7)
                        WorkoutElapsedTimerView(
                            startedAt: active.startedAt,
                            style: .caption.weight(.semibold).monospacedDigit()
                        )
                    }
                    .foregroundStyle(.gymBroInkSecondary)
                    .padding(.horizontal, GymBroSpacing.sm)
                    .padding(.vertical, GymBroSpacing.xs)
                    .background(.gymBroChip.opacity(0.92), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.gymBroHairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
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

    // MARK: - Stats

    private func statsStrip(_ readout: HomeReadout, metrics: HomeRhythm.Metrics) -> some View {
        VStack(alignment: .leading, spacing: metrics.gap) {
            statTiles(readout, metrics: metrics)

            HomeWeekDots(
                days: readout.days,
                selectedDay: selectedDay,
                onSelect: selectDay
            )
        }
        .homeGlassCard(cornerRadius: GymBroSpacing.Radius.homeCard, padding: metrics.cardPadding)
    }

    private func statTiles(_ readout: HomeReadout, metrics: HomeRhythm.Metrics) -> some View {
        let streak = HomeStatTile(
            title: L10n.text("Streak"),
            value: "\(store.snapshot.streakDays)",
            unit: L10n.text("days"),
            systemImage: GymBroIcon.streak
        )
        let week = HomeStatTile(
            title: L10n.text("Week"),
            value: "\(readout.pulse.weeklySets)",
            unit: L10n.text("sets"),
            systemImage: GymBroIcon.week
        )
        let third = thirdStat(readout)
        return Group {
            if metrics.stacksStats {
                VStack(alignment: .leading, spacing: metrics.gap) {
                    streak
                    week
                    third
                }
            } else {
                HStack(alignment: .top, spacing: GymBroSpacing.sm) {
                    streak
                    week
                    third
                }
            }
        }
    }

    private func thirdStat(_ readout: HomeReadout) -> HomeStatTile {
        if let target = readout.pulse.proteinTarget {
            return HomeStatTile(
                title: L10n.text("Protein"),
                value: "\(Int(readout.pulse.proteinEaten.rounded()))",
                unit: " / \(Int(target.rounded())) g",
                systemImage: GymBroIcon.protein
            )
        }
        return HomeStatTile(
            title: L10n.text("Today"),
            value: readout.trainedToday || hasActiveWorkout ? L10n.text("On") : L10n.text("Rest"),
            unit: readout.trainedToday ? L10n.text("trained") : L10n.text("day"),
            systemImage: readout.trainedToday ? GymBroIcon.trained : GymBroIcon.rest
        )
    }

    // MARK: - Quick actions

    private func quickActionsGrid(_ readout: HomeReadout, metrics: HomeRhythm.Metrics) -> some View {
        let minHeight = metrics.tileMinHeight > 0 ? metrics.tileMinHeight : nil
        let actions = homeActions(readout)
        return Group {
            if metrics.oneColumnActions {
                VStack(spacing: metrics.gap) {
                    ForEach(actions) { action in
                        quickTile(action, minHeight: minHeight)
                    }
                }
            } else {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: metrics.gap),
                        GridItem(.flexible(), spacing: metrics.gap),
                    ],
                    spacing: metrics.gap
                ) {
                    ForEach(actions) { action in
                        quickTile(action, minHeight: minHeight)
                    }
                }
            }
        }
    }

    private func quickTile(_ action: HomeAction, minHeight: CGFloat?) -> some View {
        HomeQuickTile(
            title: action.title,
            subtitle: action.subtitle,
            systemImage: action.systemImage,
            minHeight: minHeight,
            action: action.run
        )
    }

    private func homeActions(_ readout: HomeReadout) -> [HomeAction] {
        var actions = [
            HomeAction(
                id: "food",
                title: L10n.text("Food"),
                subtitle: foodSubtitle(readout),
                systemImage: GymBroIcon.food
            ) {
                NotificationCenter.default.post(name: GymBroNotifications.openFoodTab, object: nil)
            },
            HomeAction(
                id: "journal",
                title: L10n.text("Journal"),
                subtitle: L10n.text("History & stats"),
                systemImage: GymBroIcon.journal
            ) {
                NotificationCenter.default.post(name: GymBroNotifications.openJournalTab, object: nil)
            },
        ]
        if let last = gymHistory.first {
            actions.append(
                HomeAction(
                    id: "repeat",
                    title: L10n.text("Repeat"),
                    subtitle: last.name,
                    systemImage: GymBroIcon.repeatLast
                ) {
                    GymBroHaptics.mediumImpact()
                    store.beginWorkout(repeating: last)
                }
            )
        } else {
            actions.append(
                HomeAction(
                    id: "supplements",
                    title: L10n.text("Supplements"),
                    subtitle: L10n.text("Today’s stack"),
                    systemImage: GymBroIcon.supplements
                ) {
                    NotificationCenter.default.post(
                        name: GymBroNotifications.openFoodTab,
                        object: nil,
                        userInfo: [GymBroNotifications.UserInfoKey.foodSection: "supplements"]
                    )
                }
            )
        }
        actions.append(
            HomeAction(
                id: "bro",
                title: L10n.text("Bro"),
                subtitle: L10n.text("Ask your coach"),
                systemImage: GymBroIcon.bro
            ) {
                NotificationCenter.default.post(name: GymBroNotifications.openBroTab, object: nil)
            }
        )
        return actions
    }

    private func foodSubtitle(_ readout: HomeReadout) -> String {
        let kcal = readout.pulse.foodCalories
        if kcal > 0 {
            return L10n.text("\(Int(kcal.rounded())) kcal today")
        }
        return L10n.text("Log a meal")
    }

    // MARK: - Primary CTA

    private func primaryWorkoutButton(_ readout: HomeReadout) -> some View {
        Button {
            primaryAction()
        } label: {
            HStack(spacing: GymBroSpacing.md) {
                GymBroSymbol(
                    name: hasActiveWorkout ? GymBroIcon.resume : GymBroIcon.play,
                    size: 22,
                    weight: .bold
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(hasActiveWorkout ? L10n.text("Resume workout") : L10n.text("Start workout"))
                        .font(GymBroType.title3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(startSubtitle(readout))
                        .font(GymBroType.caption)
                        .opacity(0.85)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .opacity(0.7)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, GymBroSpacing.xl)
            .padding(.vertical, GymBroSpacing.lg)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: GymBroSpacing.Radius.panel, style: .continuous)
                    .fill(.gymBroAccentFill)
            )
            .shadow(color: Color.black.opacity(0.22), radius: 16, y: 8)
        }
        .buttonStyle(DashboardPressStyle())
        .accessibilityAddTraits(.isButton)
    }

    private func startSubtitle(_ readout: HomeReadout) -> String {
        if hasActiveWorkout, let name = store.activeSession?.name {
            return name
        }
        if store.snapshot.streakDays > 0, !readout.trainedToday {
            return L10n.text("Train today to keep your streak")
        }
        if readout.trainedToday {
            return L10n.text("Add another session")
        }
        if let last = gymHistory.first {
            let relative = (last.endedAt ?? last.startedAt)
                .formatted(.relative(presentation: .named).locale(AppLanguageController.resolvedLocale))
            return L10n.text("Last was \(relative)")
        }
        return L10n.text("Log your first session")
    }

    private func primaryAction() {
        if hasActiveWorkout {
            store.resumeActiveWorkout()
        } else {
            GymBroHaptics.mediumImpact()
            showNewWorkout = true
        }
    }

    private func selectDay(_ day: Date) {
        withAnimation(GymBroMotion.muscleHeat) {
            if let selectedDay, Calendar.current.isDate(selectedDay, inSameDayAs: day) {
                self.selectedDay = nil
                GymBroHaptics.softImpact()
            } else {
                selectedDay = day
                GymBroHaptics.selection()
            }
        }
    }
}

// MARK: - Home building blocks

private struct HomeCleanBackground: View {
    var body: some View {
        GymBroForestWash()
    }
}

private struct HomeStatTile: View {
    let title: String
    let value: String
    let unit: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.xs) {
                GymBroSymbol(name: systemImage, size: 14)
                    .foregroundStyle(.gymBroAccent)
            Text(value)
                .font(GymBroType.statValue)
                .monospacedDigit()
                .foregroundStyle(.gymBroInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
            Text(title)
                .font(GymBroType.caption)
                .foregroundStyle(.gymBroInkTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(unit)
                .font(GymBroType.caption2)
                .foregroundStyle(.gymBroInkTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GymBroSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                .fill(Color.gymBroFill)
        )
    }
}

private struct HomeWeekDots: View {
    let days: [WorkoutAnalytics.DayActivity]
    let selectedDay: Date?
    let onSelect: (Date) -> Void

    @Environment(\.gymBroAccent) private var accent

    private var weekDays: [WorkoutAnalytics.DayActivity] {
        Array(days.suffix(7))
    }

    private var maxSets: Int {
        max(weekDays.map(\.setCount).max() ?? 0, 1)
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(weekDays) { day in
                let isSelected = selectedDay.map { Calendar.current.isDate($0, inSameDayAs: day.day) } ?? false
                let isToday = Calendar.current.isDateInToday(day.day)
                Button {
                    onSelect(day.day)
                } label: {
                    VStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(fill(for: day.setCount))
                            .frame(width: isSelected ? 14 : 12, height: isSelected ? 14 : 12)
                            .overlay {
                                if isToday {
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .strokeBorder(accent, lineWidth: 1.5)
                                        .frame(width: 18, height: 18)
                                }
                            }
                            .frame(height: 20)
                        Text(day.day, format: .dateTime.weekday(.narrow))
                            .font(.caption2.weight(isToday || isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected || isToday ? AnyShapeStyle(accent) : AnyShapeStyle(.gymBroInkTertiary))
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .gymBroHitTarget(extra: 8)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func fill(for sets: Int) -> Color {
        guard sets > 0 else { return Color.gymBroTrack }
        let t = min(1, Double(sets) / Double(maxSets))
        return accent.opacity(0.28 + t * 0.72)
    }
}

private struct HomeAction: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let run: () -> Void
}

private struct HomeQuickTile: View {
    let title: String
    let subtitle: String
    let systemImage: String
    var minHeight: CGFloat? = 108
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
                GymBroSymbol(name: systemImage, size: 17)
                    .foregroundStyle(.gymBroAccent)
                    .frame(width: 30, height: 30)
                    .background(
                        .gymBroAccent(opacity: 0.12),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                Text(title)
                    .font(GymBroType.subheadline)
                    .foregroundStyle(.gymBroInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(GymBroType.caption)
                    .foregroundStyle(.gymBroInkSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .homeGlassCard(cornerRadius: 20, padding: 14, minHeight: minHeight)
        }
        .buttonStyle(DashboardPressStyle())
    }
}
