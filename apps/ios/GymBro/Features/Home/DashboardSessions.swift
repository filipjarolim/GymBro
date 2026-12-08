import SwiftUI

struct DashboardMuscleCard: View {
    @Environment(EntitlementStore.self) private var entitlements
    let intensities: [MuscleGroup: Double]
    let top: MuscleGroup?
    @State private var showPaywall = false

    var body: some View {
        Group {
            if entitlements.allows(.advancedInsights) {
                NavigationLink {
                    MuscleSetLevelsView()
                        .toolbar(.visible, for: .navigationBar)
                        .navigationTitle("Set Levels")
                        .navigationBarTitleDisplayMode(.inline)
                } label: {
                    cardLabel
                }
            } else {
                Button {
                    showPaywall = true
                    GymBroHaptics.selection()
                } label: {
                    cardLabel
                }
            }
        }
        .buttonStyle(DashboardPressStyle())
        .simultaneousGesture(TapGesture().onEnded { GymBroHaptics.selection() })
        .gymBroAppearAnimation(index: 4)
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }

    private var cardLabel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Image(systemName: "figure.stand")
                    .font(.title2)
                    .foregroundStyle(.gymBroAccent)
                    .symbolEffect(.bounce, value: top?.id)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Set Levels")
                        .font(.headline)
                        .foregroundStyle(.gymBroInk)
                    if entitlements.allows(.advancedInsights), let top {
                        Text(L10n.text("\(top.displayName) leads the last 28 days"))
                            .font(.caption)
                            .foregroundStyle(.gymBroInkSecondary)
                    } else if entitlements.allows(.advancedInsights) {
                        Text("Muscle heat map from your logged sets")
                            .font(.caption)
                            .foregroundStyle(.gymBroInkSecondary)
                    } else {
                        Text(L10n.text("On Pro — tap to see plans"))
                            .font(.caption)
                            .foregroundStyle(.gymBroInkSecondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.gymBroInkTertiary)
            }

            MuscleSetLevelsPreview(intensities: intensities)
                .frame(height: 152)
        }
        .homeGlassCard(cornerRadius: 24, padding: 16)
    }
}

struct DashboardRecentSessions: View {
    let sessions: [WorkoutSession]
    let onSeeAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent")
                    .font(.title3.bold())
                    .foregroundStyle(.gymBroInk)
                Spacer()
                Button(action: onSeeAll) {
                    Text("See all")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.gymBroAccent)
            }

            ForEach(Array(sessions.prefix(3).enumerated()), id: \.element.id) { index, session in
                NavigationLink {
                    WorkoutHistoryDetailView(session: session)
                        .toolbar(.visible, for: .navigationBar)
                } label: {
                    recentRow(session)
                }
                .buttonStyle(DashboardPressStyle())
                .simultaneousGesture(TapGesture().onEnded { GymBroHaptics.selection() })
                .gymBroAppearAnimation(index: index + 5)
            }
        }
    }

    private func recentRow(_ session: WorkoutSession) -> some View {
        let volume = WorkoutAnalytics.volumeKg(of: session)
        let when = session.endedAt ?? session.startedAt
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(session.name)
                    .font(.headline)
                    .foregroundStyle(.gymBroInk)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(WorkoutFormatting.relativeDay(when))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.gymBroInkSecondary)
            }
            Text(WorkoutFormatting.exercisePreview(of: session, limit: 2))
                .font(.caption)
                .foregroundStyle(.gymBroInkSecondary)
                .lineLimit(1)
            HStack(spacing: 10) {
                Text(WorkoutFormatting.duration(session.duration))
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(.gymBroInk)
                Text("\(session.totalSets) sets")
                    .font(.caption)
                    .foregroundStyle(.gymBroInkSecondary)
                if volume > 0 {
                    Text(DashboardFormat.volume(volume))
                        .font(.caption)
                        .foregroundStyle(.gymBroInkSecondary)
                }
                Spacer(minLength: 0)
            }
        }
        .homeGlassCard(cornerRadius: 18, padding: 14)
    }
}

struct DashboardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(GymBroMotion.press, value: configuration.isPressed)
    }
}
