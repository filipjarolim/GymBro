import SwiftUI

/// Tall forest plate (`imgbin/background.jpg`). Height / width.
enum ForestSceneLayout {
    static let imageHeightOverWidth: CGFloat = 3904.0 / 1088.0

    static func imageHeight(for width: CGFloat) -> CGFloat {
        width * imageHeightOverWidth
    }
}

/// Fixed scrim. Full screen, hanging slightly past the bottom edge.
/// Light: bottom third #D9D9D9. Dark: night gradient so the wordmark stays readable on the photo.
struct ForestEdgeFades: View {
    @Environment(\.colorScheme) private var colorScheme
    private static let dayScrim = Color(red: 217.0 / 255.0, green: 217.0 / 255.0, blue: 217.0 / 255.0)
    private static let night = Color(red: 0.039, green: 0.063, blue: 0.055)
    private static let overshoot: CGFloat = 36

    var body: some View {
        GeometryReader { geo in
            let screen = geo.size.height
            let total = screen + Self.overshoot
            Group {
                if colorScheme == .dark {
                    LinearGradient(
                        stops: [
                            .init(color: Self.night.opacity(0.92), location: 0),
                            .init(color: Self.night.opacity(0.78), location: 0.12),
                            .init(color: Self.night.opacity(0), location: 0.38),
                            .init(color: Self.night.opacity(0), location: 0.62),
                            .init(color: Self.night.opacity(0.55), location: 0.82),
                            .init(color: Self.night.opacity(0.88), location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                } else {
                    let fadeBegins = (screen * 2.0 / 3.0) / total
                    LinearGradient(
                        stops: [
                            .init(color: Self.dayScrim.opacity(0), location: 0),
                            .init(color: Self.dayScrim.opacity(0), location: fadeBegins),
                            .init(color: Self.dayScrim.opacity(0.59), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .frame(width: geo.size.width, height: total, alignment: .top)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Snaps only the opening move between the path and the canopy. The dashboard scrolls freely after that.
struct ForestPhaseSnap: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let page = context.containerSize.height
        guard page > 1 else { return }
        let y = target.rect.origin.y
        guard y < page * 1.05 else { return }
        let upward = context.velocity.dy > 80
        let downward = context.velocity.dy < -80
        let open = upward || (!downward && y > page * 0.28)
        var rect = target.rect
        rect.origin.y = open ? page : 0
        target.rect = rect
    }
}

struct ForestHomeHeader: View {
    var highlightsOn: Bool
    var activeName: String?
    var activeStarted: Date?
    var onHighlights: () -> Void
    var onActive: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(GymBroManifest.productName)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.gymBroInk)
                    .accessibilityAddTraits(.isHeader)
                if let activeName, let activeStarted {
                    Button(action: onActive) {
                        HStack(spacing: 6) {
                            Text(activeName)
                                .lineLimit(1)
                            WorkoutElapsedTimerView(
                                startedAt: activeStarted,
                                style: .caption.weight(.semibold).monospacedDigit()
                            )
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.gymBroInkSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 8)
            Button(action: onHighlights) {
                Image(systemName: "star.fill")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.gymBroInk)
                    .frame(width: 44, height: 44)
                    .background(.gymBroChip, in: Circle())
                    .overlay {
                        Circle()
                            .strokeBorder(.gymBroHairline, lineWidth: highlightsOn ? 1.5 : 1)
                    }
                    .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
            }
            .buttonStyle(DashboardPressStyle())
            .accessibilityLabel(Text("Highlights"))
            .accessibilityAddTraits(highlightsOn ? .isSelected : [])
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }
}

struct ForestHighlightTray: View {
    let streakDays: Int
    let weekSets: Int
    let weekVolume: Double
    let onStreak: () -> Void
    let onSets: () -> Void
    let onVolume: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            trayButton(
                systemImage: "flame.fill",
                value: streakDays.formatted(.number.locale(AppLanguageController.resolvedLocale)),
                title: "Day streak",
                action: onStreak
            )
            trayButton(
                systemImage: "square.stack.3d.up.fill",
                value: weekSets.formatted(.number.locale(AppLanguageController.resolvedLocale)),
                title: "Sets",
                action: onSets
            )
            trayButton(
                systemImage: "scalemass.fill",
                value: DashboardFormat.volume(weekVolume),
                title: "Volume",
                action: onVolume
            )
        }
        .padding(10)
        .gymBroPhotoGlass(cornerRadius: 22)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    private func trayButton(
        systemImage: String,
        value: String,
        title: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Image(systemName: systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.gymBroAccent)
                Text(value)
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.gymBroInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.gymBroInkSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ForestTiger: View {
    var body: some View {
        Image("GymBroTiger")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
            .accessibilityHidden(true)
    }
}
