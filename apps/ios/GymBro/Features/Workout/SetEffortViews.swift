import SwiftUI

enum EffortPrompt: Equatable {
    case draft
    case logged(UUID)
}

struct SetEffortMark: View {
    @Environment(\.gymBroAccent) private var accent

    let effort: SetEffort
    var size: CGFloat = 18
    var showsBackground: Bool = true

    var body: some View {
        Image(systemName: effort.systemImage)
            .font(.system(size: size * 0.72, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background {
                if showsBackground {
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .fill(tint.opacity(effort == .mid ? 0.18 : 0.12))
                }
            }
            .accessibilityLabel(effort.title)
    }

    private var tint: Color {
        switch effort {
        case .warmup: Color.orange
        case .mid: accent
        case .failure: Color.red
        }
    }
}

/// Compact 3-way effort control — same visual language as set marks.
struct SetEffortPicker: View {
    @Binding var effort: SetEffort

    var body: some View {
        HStack(spacing: 4) {
            ForEach(SetEffort.allCases) { option in
                Button {
                    effort = option
                    GymBroHaptics.selection()
                } label: {
                    Image(systemName: option.systemImage)
                        .font(.system(size: 15, weight: .semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(option == effort ? tint(for: option) : Color.secondary)
                        .frame(width: 38, height: 34)
                        .background {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(option == effort ? tint(for: option).opacity(0.12) : Color.clear)
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    option == effort ? tint(for: option).opacity(0.45) : Color.clear,
                                    lineWidth: 1
                                )
                        }
                        .gymBroHitTarget(extra: 6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(option == effort ? .isSelected : [])
            }
        }
        .padding(3)
        .background(
            .quaternary.opacity(0.45),
            in: RoundedRectangle(cornerRadius: GymBroSpacing.Radius.chip, style: .continuous)
        )
    }

    private func tint(for effort: SetEffort) -> Color {
        switch effort {
        case .warmup: .orange
        case .mid: Color.accentColor
        case .failure: .red
        }
    }
}

/// Shared − value + control for reps and weight.
struct WorkoutValueStepper<Center: View>: View {
    let unitLabel: String
    let valueText: String
    var minusEnabled: Bool = true
    var plusEnabled: Bool = true
    var onMinus: () -> Void
    var onPlus: () -> Void
    @ViewBuilder var center: () -> Center

    init(
        unitLabel: String,
        valueText: String,
        minusEnabled: Bool = true,
        plusEnabled: Bool = true,
        onMinus: @escaping () -> Void,
        onPlus: @escaping () -> Void,
        @ViewBuilder center: @escaping () -> Center = { EmptyView() }
    ) {
        self.unitLabel = unitLabel
        self.valueText = valueText
        self.minusEnabled = minusEnabled
        self.plusEnabled = plusEnabled
        self.onMinus = onMinus
        self.onPlus = onPlus
        self.center = center
    }

    var body: some View {
        HStack(spacing: 0) {
            stepButton(systemImage: "minus", enabled: minusEnabled, action: onMinus)

            VStack(spacing: 1) {
                if Center.self == EmptyView.self {
                    Text(valueText)
                        .font(.body.weight(.semibold).monospacedDigit())
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                } else {
                    center()
                }
                Text(unitLabel)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)

            stepButton(systemImage: "plus", enabled: plusEnabled, action: onPlus)
        }
        .padding(GymBroSpacing.xxs)
        .background(
            .quaternary.opacity(0.45),
            in: RoundedRectangle(cornerRadius: GymBroSpacing.Radius.control, style: .continuous)
        )
    }

    private func stepButton(systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.bold))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
                .gymBroHitTarget(extra: 12)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(systemImage == "plus" ? "Increase \(unitLabel)" : "Decrease \(unitLabel)")
    }
}
