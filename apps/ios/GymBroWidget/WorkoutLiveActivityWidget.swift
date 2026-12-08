import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Apple HIG Live Activity sizes (points). Always budget against the tighter
/// 393×852 slot so larger phones still fit; never rely on ideal timer width.
///
/// Dynamic Island danger zones:
/// - TrueDepth camera cutout (center of the capsule) — keep leading/trailing
///   snug beside it, never pad into it, and put glanceable controls in `.bottom`.
/// - Capsule corners (radius 44) — keep concentric inset so content does not
///   poke the curve; prefer `ContainerRelativeShape` for filled blocks.
private enum LiveActivityMetrics {
    /// Compact leading / trailing on 393×852 (52.33×36.67).
    static let compactWidth: CGFloat = 52
    static let compactHeight: CGFloat = 36
    /// Minimal oval / circle (36.67–45 × 36.67).
    static let minimalSize: CGFloat = 36
    /// Expanded + Lock Screen max height before the system truncates.
    static let bannerMaxHeight: CGFloat = 160
    /// Standard Lock Screen margin from HIG.
    static let bannerMargin: CGFloat = 14
    /// Expanded island corner radius (HIG).
    static let islandCornerRadius: CGFloat = 44
    /// Soft gap beside the TrueDepth sensor for leading/trailing.
    static let sensorSideInset: CGFloat = 2
    /// Outer inset for the top leading/trailing bands (away from capsule rim).
    static let islandTopEdgeInset: CGFloat = 14
    /// Bottom-band gutters — must clear the r=44 curve where pills sit.
    /// Empirically the usable chord near the floor needs ~32pt per side on 371-wide islands.
    static let islandBottomSideGutter: CGFloat = 32
    static let islandBottomFloorInset: CGFloat = 14
    /// Monospaced "99:59" width budgets (including scale headroom).
    static let timerCompact: CGFloat = 40
    static let timerExpanded: CGFloat = 44
    static let timerLock: CGFloat = 68
    /// Fixed bands that sum under 160 with margins.
    static let headerBand: CGFloat = 40
    static let statusBand: CGFloat = 36
    static let actionBand: CGFloat = 40
    static let islandTopBand: CGFloat = 32
    static let islandStatusBand: CGFloat = 26
    static let islandActionBand: CGFloat = 28
    static let islandActionHeight: CGFloat = 26
}

struct WorkoutLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            LiveActivityPresentation(state: context.state)
                .gymBroLocale()
                .gymBroChrome(for: GymBroUserPreferences.athleteSex)
                .activityBackgroundTint(
                    context.state.showAsEnded
                        ? .black.opacity(0.55)
                        : (context.state.isResting ? .orange.opacity(0.28) : .black.opacity(0.62))
                )
                .widgetURL(LiveActivityUpdater.workoutDeepLink)
        } dynamicIsland: { context in
            DynamicIsland {
                // Single bottom region only. Leading/trailing/center fight the
                // TrueDepth cutout and r=44 corners; bottom already clears the
                // sensor (~37pt) and we own every inset ourselves.
                DynamicIslandExpandedRegion(.bottom) {
                    IslandExpandedContent(state: context.state)
                }
                .contentMargins(.all, 0)
            } compactLeading: {
                CompactLeadingView(state: context.state)
            } compactTrailing: {
                CompactTrailingView(state: context.state)
            } minimal: {
                MinimalIslandView(state: context.state)
            }
            .keylineTint(context.state.isResting ? .orange : Color.accentColor.opacity(0.8))
            .widgetURL(LiveActivityUpdater.workoutDeepLink)
        }
        .supplementalActivityFamilies([.small])
    }
}

/// Picks Lock Screen vs Watch Smart Stack (`.small`) from the activity family.
private struct LiveActivityPresentation: View {
    @Environment(\.activityFamily) private var activityFamily
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        switch activityFamily {
        case .small:
            WorkoutLiveActivityWatchView(state: state)
        default:
            WorkoutLiveActivityLockView(state: state)
        }
    }
}

// MARK: - Shared chrome (Lock Screen + Island)

private struct LiveActivityHeader: View {
    let state: WorkoutActivityAttributes.ContentState
    var titleFont: Font = .subheadline.weight(.semibold)
    var timerFont: Font = .title3.weight(.semibold)
    var timerWidth: CGFloat = LiveActivityMetrics.timerLock

    var body: some View {
        HStack(alignment: .center, spacing: GymBroSpacing.sm) {
            BroMark(size: 28, look: .current)
            VStack(alignment: .leading, spacing: 1) {
                Text(state.workoutName)
                    .font(titleFont)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(state.currentExerciseName)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: GymBroSpacing.xs)
            VStack(alignment: .trailing, spacing: 1) {
                Text(state.startedAt, style: .timer)
                    .font(timerFont)
                    .modifier(BoundedTimerText(width: timerWidth))
                Text(state.compactProgressLabel)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

private struct LiveActivityStatusRow: View {
    let state: WorkoutActivityAttributes.ContentState
    var compact: Bool = false

    var body: some View {
        if state.isResting, let rest = state.restEndsAt {
            HStack(spacing: GymBroSpacing.sm) {
                Label("Rest", systemImage: "timer")
                    .font((compact ? Font.caption2 : Font.caption).weight(.bold))
                    .foregroundStyle(.orange)
                    .labelStyle(.titleAndIcon)
                    .lineLimit(1)
                Spacer(minLength: GymBroSpacing.xs)
                Text(rest, style: .timer)
                    .font((compact ? Font.caption : Font.subheadline).weight(.bold))
                    .foregroundStyle(.orange)
                    .modifier(BoundedTimerText(width: compact ? 48 : 56))
                if !compact {
                    Button(intent: AdjustRestIntent(seconds: 15)) {
                        Text("+15")
                            .font(.caption2.weight(.bold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                    .controlSize(.mini)
                }
                Button(intent: SkipRestIntent()) {
                    Image(systemName: "forward.fill")
                        .font(.caption2.weight(.bold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .controlSize(.mini)
            }
            .padding(.horizontal, GymBroSpacing.sm)
            .padding(.vertical, compact ? 4 : GymBroSpacing.xs)
            .background(
                .orange.opacity(0.16),
                in: ContainerRelativeShape()
            )
        } else {
            HStack(spacing: GymBroSpacing.sm) {
                Text("Next \(state.draftLabel)")
                    .font((compact ? Font.caption : Font.subheadline).weight(.bold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let last = state.lastSetLabel {
                    Spacer(minLength: GymBroSpacing.xs)
                    Text("Last \(last)")
                        .font((compact ? Font.caption2 : Font.caption).weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
        }
    }
}

private struct LiveActivityActionRow: View {
    let state: WorkoutActivityAttributes.ContentState
    var height: CGFloat = 32

    var body: some View {
        HStack(spacing: GymBroSpacing.xs) {
            Button(intent: LogBilateralSetIntent()) {
                Text("B")
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
            Button(intent: LogLeftSetIntent()) {
                Text("L")
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
            Button(intent: LogRightSetIntent()) {
                Text("R")
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.mini)
        .disabled(state.isResting)
        .opacity(state.isResting ? 0.4 : 1)
    }
}

private struct LiveActivityRestActionRow: View {
    var height: CGFloat = 28

    var body: some View {
        HStack(spacing: GymBroSpacing.xs) {
            Button(intent: AdjustRestIntent(seconds: -15)) {
                Text("−15")
                    .font(.caption2.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
            Button(intent: SkipRestIntent()) {
                Label("Skip", systemImage: "forward.fill")
                    .font(.caption2.weight(.bold))
                    .labelStyle(.titleAndIcon)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
            Button(intent: AdjustRestIntent(seconds: 15)) {
                Text("+15")
                    .font(.caption2.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
        }
        .buttonStyle(.bordered)
        .tint(.orange)
        .controlSize(.mini)
    }
}

// MARK: - Expanded Island (single bottom region)

/// Full expanded chrome in `.bottom` only — same info as Lock Screen, with
/// gutters large enough that B/R never enter the r=44 floor corners.
private struct IslandExpandedContent: View {
    let state: WorkoutActivityAttributes.ContentState

    /// Hard gutters inside the bottom region. contentMargins is unreliable here;
    /// these paddings are the actual safe zone.
    private let side: CGFloat = 36
    private let floor: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.xs) {
            header
            status
            actions
        }
        .padding(.horizontal, side)
        .padding(.bottom, floor)
        .padding(.top, GymBroSpacing.xxs)
        // Keep total under the 160pt expanded cap (sensor already eats ~37pt).
        .frame(maxHeight: 118, alignment: .top)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: GymBroSpacing.sm) {
            BroMark(size: 20, look: .current)
            VStack(alignment: .leading, spacing: 1) {
                Text(state.workoutName)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(state.currentExerciseName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: GymBroSpacing.xs)
            Group {
                if state.isResting, let rest = state.restEndsAt {
                    Text(rest, style: .timer)
                        .foregroundStyle(.orange)
                } else {
                    Text(state.startedAt, style: .timer)
                }
            }
            .font(.caption.weight(.bold))
            .modifier(BoundedTimerText(width: 40))
        }
        .frame(height: LiveActivityMetrics.islandTopBand)
    }

    @ViewBuilder
    private var status: some View {
        if state.isResting, let rest = state.restEndsAt {
            HStack(spacing: GymBroSpacing.sm) {
                Text("Rest")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.orange)
                Text(rest, style: .timer)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.orange)
                    .modifier(BoundedTimerText(width: 40))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: LiveActivityMetrics.islandStatusBand)
        } else {
            Text("Next \(state.draftLabel) · \(state.compactProgressLabel)")
                .font(.caption.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: LiveActivityMetrics.islandStatusBand)
        }
    }

    @ViewBuilder
    private var actions: some View {
        if state.isResting {
            IslandPillRestRow(height: LiveActivityMetrics.islandActionHeight)
                .frame(height: LiveActivityMetrics.islandActionBand)
        } else {
            IslandPillActionRow(state: state, height: LiveActivityMetrics.islandActionHeight)
                .frame(height: LiveActivityMetrics.islandActionBand)
        }
    }
}

/// Fixed-width pills centered with flexible gutters — never `maxWidth: .infinity`
/// edge-to-edge, which is what was painting into the corner curve.
private struct IslandPillActionRow: View {
    let state: WorkoutActivityAttributes.ContentState
    var height: CGFloat

    var body: some View {
        HStack(spacing: GymBroSpacing.sm) {
            Spacer(minLength: 0)
            islandPill(title: "B", intent: LogBilateralSetIntent())
            islandPill(title: "L", intent: LogLeftSetIntent())
            islandPill(title: "R", intent: LogRightSetIntent())
            Spacer(minLength: 0)
        }
        .disabled(state.isResting)
        .opacity(state.isResting ? 0.4 : 1)
    }

    private func islandPill(title: String, intent: some LiveActivityIntent) -> some View {
        Button(intent: intent) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 64, height: height)
                .background(Color.accentColor, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct IslandPillRestRow: View {
    var height: CGFloat

    var body: some View {
        HStack(spacing: GymBroSpacing.sm) {
            Spacer(minLength: 0)
            Button(intent: AdjustRestIntent(seconds: -15)) {
                Text("−15")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.orange)
                    .frame(width: 64, height: height)
                    .background(.orange.opacity(0.28), in: Capsule())
            }
            .buttonStyle(.plain)

            Button(intent: SkipRestIntent()) {
                Text("Skip")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 72, height: height)
                    .background(.orange.opacity(0.9), in: Capsule())
            }
            .buttonStyle(.plain)

            Button(intent: AdjustRestIntent(seconds: 15)) {
                Text("+15")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.orange)
                    .frame(width: 64, height: height)
                    .background(.orange.opacity(0.28), in: Capsule())
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Compact / minimal

private struct CompactLeadingView: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        // Snug against the sensor — no trailing padding into the cutout.
        BroMark(size: 22, look: .current)
            .frame(width: 22, height: LiveActivityMetrics.compactHeight, alignment: .trailing)
            .frame(maxWidth: LiveActivityMetrics.compactWidth, maxHeight: LiveActivityMetrics.compactHeight, alignment: .trailing)
    }
}

private struct CompactTrailingView: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        // Rest uses rest timer; otherwise elapsed — single line only (36pt tall).
        Group {
            if state.isResting, let rest = state.restEndsAt {
                Text(rest, style: .timer)
                    .foregroundStyle(.orange)
            } else {
                Text(state.startedAt, style: .timer)
            }
        }
        .font(.system(size: 11, weight: .bold))
        .modifier(BoundedTimerText(width: LiveActivityMetrics.timerCompact))
        .frame(
            width: LiveActivityMetrics.compactWidth,
            height: LiveActivityMetrics.compactHeight,
            alignment: .leading
        )
        .frame(maxWidth: LiveActivityMetrics.compactWidth, maxHeight: LiveActivityMetrics.compactHeight)
    }
}

private struct MinimalIslandView: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        Group {
            if state.isResting {
                Image(systemName: "timer")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.orange)
            } else {
                BroMark(size: 22, look: .current)
            }
        }
        .frame(
            width: LiveActivityMetrics.minimalSize,
            height: LiveActivityMetrics.minimalSize
        )
    }
}

// MARK: - Lock Screen (max height 160)

private struct WorkoutLiveActivityLockView: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        Group {
            if state.showAsEnded {
                endedSummary
            } else {
                activeContent
            }
        }
        .padding(.horizontal, LiveActivityMetrics.bannerMargin)
        .padding(.vertical, LiveActivityMetrics.bannerMargin)
        .frame(maxHeight: LiveActivityMetrics.bannerMaxHeight, alignment: .top)
    }

    private var activeContent: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            LiveActivityHeader(state: state)
                .frame(height: LiveActivityMetrics.headerBand, alignment: .top)

            LiveActivityStatusRow(state: state)
                .frame(height: LiveActivityMetrics.statusBand, alignment: .center)

            Group {
                if state.isResting {
                    LiveActivityRestActionRow(height: 32)
                } else {
                    LiveActivityActionRow(state: state, height: 32)
                }
            }
            .frame(height: LiveActivityMetrics.actionBand, alignment: .center)
        }
    }

    private var endedSummary: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            HStack(spacing: GymBroSpacing.xs) {
                BroMark(size: 22, look: .current)
                Text("Workout complete")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(state.workoutName)
                .font(.headline)
                .lineLimit(1)
            HStack(spacing: GymBroSpacing.md) {
                Label(state.durationLabel, systemImage: "clock")
                Label("\(state.totalSets) sets", systemImage: "number")
                if !state.volumeLabel.isEmpty {
                    Label(state.volumeLabel, systemImage: "scalemass")
                }
            }
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Apple Watch Smart Stack (.small)

private struct WorkoutLiveActivityWatchView: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if state.showAsEnded {
                Text(state.workoutName)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(state.totalSets) sets · \(state.durationLabel)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                HStack {
                    BroMark(size: 16, look: .current)
                    Text(state.currentExerciseName)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    Group {
                        if state.isResting, let rest = state.restEndsAt {
                            Text(rest, style: .timer)
                                .foregroundStyle(.orange)
                        } else {
                            Text(state.startedAt, style: .timer)
                        }
                    }
                    .font(.caption.weight(.bold).monospacedDigit())
                    .lineLimit(1)
                    .frame(width: 40, alignment: .trailing)
                }
                Text(state.isResting ? "Rest" : "Next \(state.draftLabel)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(state.isResting ? .orange : .secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - Shared pieces

private struct BoundedTimerText: ViewModifier {
    var width: CGFloat

    func body(content: Content) -> some View {
        content
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: width, alignment: .trailing)
            .clipped()
    }
}

private extension WorkoutActivityAttributes.ContentState {
    /// Short progress for the 52pt compact / expanded trailing slot.
    var compactProgressLabel: String {
        guard exerciseCount > 0 else { return "\(totalSets)" }
        return "\(exerciseIndex)/\(exerciseCount)"
    }
}
