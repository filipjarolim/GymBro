import SwiftUI

struct DashboardPulseCard: View {
    let snapshot: AthletePulseSnapshot
    let onFood: () -> Void
    let onSupplements: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Pulse")
                    .font(.headline)
                    .foregroundStyle(.gymBroInk)
                Spacer()
                Text(L10n.text("\(snapshot.weeklySets) sets this week"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.gymBroInkSecondary)
            }

            if let target = snapshot.proteinTarget {
                Button(action: onFood) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Protein")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.gymBroInk)
                            Spacer()
                            Text("\(Int(snapshot.proteinEaten.rounded())) / \(Int(target.rounded())) g")
                                .font(.subheadline.monospacedDigit().weight(.semibold))
                                .foregroundStyle(.gymBroAccent)
                        }
                        ProgressView(value: min(1, snapshot.proteinEaten / max(target, 1)))
                            .tint(Color.accentColor)
                    }
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 12) {
                pulseChip(
                    title: L10n.text("Stack"),
                    value: "\(Int((snapshot.supplementAdherenceToday * 100).rounded()))%",
                    action: onSupplements
                )
                if let steps = snapshot.stepsToday {
                    pulseChip(
                        title: L10n.text("Steps"),
                        value: Int(steps.rounded()).formatted(.number.notation(.compactName)),
                        action: onFood
                    )
                } else {
                    pulseChip(
                        title: snapshot.trainedToday ? L10n.text("Trained") : L10n.text("Rest"),
                        value: snapshot.trainedToday ? L10n.text("Today") : L10n.text("Ready"),
                        action: onFood
                    )
                }
            }

            if let name = snapshot.nextSupplementName, let time = snapshot.nextSupplementTime {
                Button(action: onSupplements) {
                    HStack(spacing: 8) {
                        Image(systemName: "pills.fill")
                            .foregroundStyle(.gymBroAccent)
                        Text(L10n.text("Next · \(name) · \(time)"))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.gymBroInkSecondary)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.gymBroInkTertiary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .homeGlassCard(cornerRadius: 24, padding: 16)
        .gymBroAppearAnimation(index: 2)
    }

    private func pulseChip(title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.gymBroInkSecondary)
                Text(value)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.gymBroInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.gymBroFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
