import SwiftUI

/// Compact drum-style dial — center value large, neighbors smaller (old-phone wheel).
struct WorkoutDialWheel: View {
    @Binding var value: Int
    var range: ClosedRange<Int>
    var unitLabel: String
    var step: Int = 1
    /// When set, center shows this instead of raw `value` (e.g. formatted kg).
    var displayText: ((Int) -> String)? = nil

    @State private var dragOffset: CGFloat = 0
    @State private var lastTick: Int = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var rowHeight: CGFloat = 38

    private var below: Int? {
        let candidate = clamped(value - step)
        return candidate == value ? nil : candidate
    }

    private var above: Int? {
        let candidate = clamped(value + step)
        return candidate == value ? nil : candidate
    }

    var body: some View {
        VStack(spacing: 2) {
            dialColumn
            Text(unitLabel)
                .font(GymBroType.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .padding(.horizontal, 2)
        .background(
            .quaternary.opacity(0.45),
            in: RoundedRectangle(cornerRadius: GymBroSpacing.Radius.control, style: .continuous)
        )
        // Invisible larger hit target — layout stays the same.
        .gymBroHitTarget(extra: 22)
        .gesture(dragGesture)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(unitLabel)
        .accessibilityValue(label(for: value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: nudge(by: step)
            case .decrement: nudge(by: -step)
            @unknown default: break
            }
        }
    }

    private var dialColumn: some View {
        ZStack {
            if let below {
                Text(label(for: below))
                    .font(GymBroType.dialNeighbor)
                    .monospacedDigit()
                    .foregroundStyle(.secondary.opacity(0.5))
                    .scaleEffect(0.72)
                    .offset(y: -rowHeight + dragOffset * 0.25)
                    .allowsHitTesting(false)
            }

            Text(label(for: value))
                .font(GymBroType.dialValue)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .contentTransition(.numericText())
                .offset(y: dragOffset * 0.15)
                .scaleEffect(1 - min(0.06, abs(dragOffset) / 220))

            if let above {
                Text(label(for: above))
                    .font(GymBroType.dialNeighbor)
                    .monospacedDigit()
                    .foregroundStyle(.secondary.opacity(0.5))
                    .scaleEffect(0.72)
                    .offset(y: rowHeight + dragOffset * 0.25)
                    .allowsHitTesting(false)
            }
        }
        .frame(height: rowHeight * 2.35)
        .clipped()
        .animation(reduceMotion ? nil : GymBroMotion.cardSwap, value: value)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { gesture in
                // Drag up → higher value (spinning the drum forward).
                let ticks = Int((-gesture.translation.height / rowHeight).rounded())
                dragOffset = gesture.translation.height.truncatingRemainder(dividingBy: rowHeight)
                let deltaTicks = ticks - lastTick
                if deltaTicks != 0 {
                    nudge(by: deltaTicks * step)
                    lastTick = ticks
                }
            }
            .onEnded { _ in
                lastTick = 0
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.18)) {
                    dragOffset = 0
                }
            }
    }

    private func label(for raw: Int) -> String {
        if let displayText { return displayText(raw) }
        return "\(raw)"
    }

    private func nudge(by delta: Int) {
        let next = clamped(value + delta)
        guard next != value else { return }
        value = next
        GymBroHaptics.selection()
    }

    private func clamped(_ raw: Int) -> Int {
        let snapped = ((raw - range.lowerBound) / max(step, 1)) * step + range.lowerBound
        return min(max(snapped, range.lowerBound), range.upperBound)
    }
}

/// Weight dial in plate steps — same wheel language as reps.
struct WorkoutWeightDial: View {
    @Binding var weightText: String
    var plateStep: Double
    var unitLabel: String = L10n.text("kg")

    private var plateIndex: Binding<Int> {
        Binding(
            get: {
                let kg = parsedWeight ?? 0
                return Int((kg / max(plateStep, 0.5)).rounded())
            },
            set: { steps in
                let kg = max(0, Double(steps) * plateStep)
                weightText = kg <= 0 ? "" : WorkoutExerciseIntel.weightText(for: kg)
            }
        )
    }

    var body: some View {
        WorkoutDialWheel(
            value: plateIndex,
            range: 0...480,
            unitLabel: unitLabel,
            step: 1,
            displayText: { steps in
                let kg = Double(steps) * plateStep
                if kg <= 0 { return "—" }
                return WorkoutExerciseIntel.weightText(for: kg)
            }
        )
    }

    private var parsedWeight: Double? {
        let normalized = weightText.replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty else { return nil }
        return Double(normalized)
    }
}
