import SwiftUI

struct WorkoutElapsedTimerView: View {
    let startedAt: Date
    var style: Font = .system(.largeTitle, design: .rounded, weight: .semibold)

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let elapsed = context.date.timeIntervalSince(startedAt)
            Text(WorkoutFormatting.duration(elapsed))
                .font(style)
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: false))
        }
    }
}

struct ActiveWorkoutClockHeader: View {
    @Environment(WorkoutStore.self) private var store
    let startedAt: Date
    let setCount: Int
    let exerciseCount: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                WorkoutElapsedTimerView(
                    startedAt: startedAt,
                    style: .system(.title, design: .rounded, weight: .semibold)
                )
                Text("\(setCount) sets · \(exerciseCount) exercises")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if store.isRestActive {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(WorkoutFormatting.duration(store.restRemaining))
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                .accessibilityLabel("Rest remaining")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
        .animation(.snappy, value: store.isRestActive)
    }
}

struct RestTimerBanner: View {
    @Environment(WorkoutStore.self) private var store

    var body: some View {
        if store.isRestActive {
            ActiveRestControls()
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}
