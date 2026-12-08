import MuscleMap
import SwiftUI

struct MuscleBodyMapView: View {
    @Environment(GymBroTheme.self) private var theme
    @Environment(\.gymBroAccent) private var accent

    @Binding var side: MuscleBodySide
    var intensities: [MuscleGroup: Double]
    @Binding var selected: MuscleGroup?
    var pulseGroups: [MuscleGroup] = []
    var pulseTrigger: Int = 0
    var compact = false
    var allowsInteraction = true
    var showsSelectionCaption = true

    @State private var pulseSelection: Set<Muscle> = []

    private var mapHeight: CGFloat { compact ? 168 : 268 }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 10) {
            mapChrome

            if showsSelectionCaption, !compact {
                selectionFooter
                    .transition(.opacity.animation(GymBroMotion.muscleFade))
            }
        }
        .animation(GymBroMotion.muscleHeat, value: selected)
        .onChange(of: pulseTrigger) { _, _ in
            guard !pulseGroups.isEmpty else { return }
            withAnimation(GymBroMotion.muscleFade) {
                pulseSelection = MuscleMapBridge.selectedSDKMuscles(for: pulseGroups)
            }
            Task {
                try? await Task.sleep(for: .milliseconds(900))
                await MainActor.run {
                    withAnimation(GymBroMotion.muscleHeat) {
                        pulseSelection = []
                    }
                }
            }
        }
        .onChange(of: selected) { _, group in
            guard let group else { return }
            let preferred = group.preferredBodySide
            guard preferred != side else { return }
            // Only auto-flip when the muscle isn't visible on the current side.
            let visible = side == .front ? group.showsOnFront : group.showsOnBack
            guard !visible else { return }
            withAnimation(GymBroMotion.bodyFlip) {
                side = preferred
            }
        }
    }

    private var mapChrome: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.tertiarySystemFill).opacity(0.45))

            bodyMap
                .padding(.horizontal, compact ? 18 : 28)
                .padding(.top, compact ? 18 : 24)
                .padding(.bottom, compact ? 10 : 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack {
                HStack(alignment: .top) {
                    sideDots
                    Spacer()
                    flipControl
                }
                Spacer()
            }
            .padding(10)
        }
        .frame(height: mapHeight)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color(.separator).opacity(0.3), lineWidth: 0.5)
        }
        .gymBroSwipeFlipSide($side, enabled: true)
        .accessibilityHint(LocalizedStringKey("Swipe left or right to turn the body"))
    }

    private var sideDots: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(side == .front ? accent : Color.secondary.opacity(0.25))
                .frame(width: 6, height: 6)
            Circle()
                .fill(side == .back ? accent : Color.secondary.opacity(0.25))
                .frame(width: 6, height: 6)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(side == .front ? Text("Front") : Text("Back"))
    }

    private var flipControl: some View {
            Button {
                withAnimation(GymBroMotion.bodyFlip) {
                    side = side == .front ? .back : .front
                }
                GymBroHaptics.muscleBodyFlip()
            } label: {
            HStack(spacing: 5) {
                Text(side == .front ? L10n.text("Front") : L10n.text("Back"))
                    .font(.caption2.weight(.bold))
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(.primary.opacity(0.8))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LocalizedStringKey(side == .front ? "Show back" : "Show front"))
    }

    @ViewBuilder
    private var selectionFooter: some View {
        if let selected, let level = intensities[selected] {
            HStack(spacing: 10) {
                MuscleGlyph(group: selected, size: 26)
                    .foregroundStyle(accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(selected.displayName)
                        .font(.subheadline.weight(.semibold))
                    Text(L10n.text("\(Int((level * 100).rounded()))% relative volume"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Text(side == .front ? L10n.text("Front") : L10n.text("Back"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        } else {
            Text("Tap a muscle or swipe to flip")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    @ViewBuilder
    private var bodyMap: some View {
        let selection = MuscleMapBridge.selectedSDKMuscles(for: selected).union(pulseSelection)
        let stepped = MuscleMapBridge.steppedIntensities(from: intensities)
        let styled = BodyView(
            gender: MuscleMapBridge.bodyGender(from: theme.sex),
            side: MuscleMapBridge.bodySide(side),
            style: MuscleMapBridge.bodyStyle(secondary: accent)
        )
        .bodyStyle(.minimal)
        .animated(duration: 0.4)
        .intensities(stepped, colorScale: MuscleMapBridge.accentHeatmapScale(secondary: accent))
        .heatmapThreshold(0.05)
        .selected(selection)

        if !pulseSelection.isEmpty {
            interactive(styled.pulseSelected(speed: 0.4, range: 0.88...1.0))
        } else {
            interactive(styled)
        }
    }

    @ViewBuilder
    private func interactive(_ view: BodyView) -> some View {
        if allowsInteraction {
            view.onMuscleSelected { muscle, _ in
                guard let group = MuscleMapBridge.gymBroGroup(for: muscle) else { return }
                withAnimation(GymBroMotion.muscleHeat) {
                    selected = selected == group ? nil : group
                }
                GymBroHaptics.muscleMapSelect(intensity: intensities[group] ?? 0)
            }
        } else {
            view.allowsHitTesting(false)
        }
    }
}

struct MuscleSetLevelsPreview: View {
    let intensities: [MuscleGroup: Double]

    @State private var side: MuscleBodySide = .front
    @State private var selected: MuscleGroup?

    var body: some View {
        MuscleBodyMapView(
            side: $side,
            intensities: intensities,
            selected: $selected,
            compact: true,
            allowsInteraction: false,
            showsSelectionCaption: false
        )
    }
}
