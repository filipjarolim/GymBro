import SwiftUI

struct DashboardGreeting: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(greeting)
                .font(.title2.weight(.bold))
                .foregroundStyle(.gymBroInk)
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.abbreviated))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.gymBroInkSecondary)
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
                                .foregroundStyle(.gymBroInk)
                                .monospacedDigit()
                                .contentTransition(.numericText(value: Double(streakDays)))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Text("Day streak")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.gymBroInkSecondary)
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
        .homeGlassCard(cornerRadius: 24, padding: 18)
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
                .stroke(Color.gymBroTrack, lineWidth: 7)
            Circle()
                .trim(from: 0, to: ring)
                .stroke(.gymBroAccentGradient, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(trainedCount)")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.gymBroInk)
                    .contentTransition(.numericText())
                Text("of 7")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.gymBroInkSecondary)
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
                .foregroundStyle(.gymBroInkSecondary)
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
                .fill(Color.gymBroTrack)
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
                                    .fill(day.workoutCount > 0 ? AnyShapeStyle(.gymBroAccentGradient) : AnyShapeStyle(Color.gymBroTrack))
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
                                .foregroundStyle(isSelected || isToday ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.gymBroInkSecondary))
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

struct DashboardBreathModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .phaseAnimator([0.82, 1]) { view, phase in
                view.opacity(phase)
            } animation: { _ in
                .easeInOut(duration: 1.35)
            }
    }
}
