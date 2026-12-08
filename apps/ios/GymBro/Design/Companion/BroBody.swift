import SwiftUI

/// How Bro is rendered. Swap to `.scene` when a RealityKit USDZ ships.
enum BroBodyKind: String, Sendable, Equatable {
    case image
    case scene
}

enum BroMood: String, Sendable, Equatable {
    case idle
    case training
    case resting
    case celebrate
    case coach
}

/// Shared size tokens for Bro across Home, chat, and chrome chips.
enum BroStageSize: Sendable, Equatable {
    case hero
    case header
    case chip
    case avatar

    var maxWidthFraction: CGFloat {
        switch self {
        case .hero: 0.78
        case .header: 0.28
        case .chip: 0.14
        case .avatar: 0.0
        }
    }

    var fixedSide: CGFloat? {
        switch self {
        case .hero, .header, .chip: nil
        case .avatar: 28
        }
    }
}

/// Protocol for Bro’s visual body — 2D image now, RealityKit later.
protocol BroBodyView: View {
    var mood: BroMood { get }
    var size: BroStageSize { get }
}

/// Current production body: `GymBroTiger` asset.
struct BroImageBody: BroBodyView {
    var mood: BroMood = .idle
    var size: BroStageSize = .hero

    var body: some View {
        Image("GymBroTiger")
            .resizable()
            // Avatars/chips are dense in lists — skip expensive resampling + shadows.
            .interpolation(isCompact ? .medium : .high)
            .scaledToFit()
            .shadow(
                color: .black.opacity(isCompact ? 0 : shadowOpacity),
                radius: isCompact ? 0 : shadowRadius,
                y: isCompact ? 0 : shadowY
            )
            .scaleEffect(isCompact ? 1 : moodScale)
            .accessibilityHidden(true)
    }

    private var isCompact: Bool {
        size == .avatar || size == .chip
    }

    private var moodScale: CGFloat {
        switch mood {
        case .celebrate: 1.04
        case .coach: 1.02
        case .resting: 0.98
        case .training, .idle: 1
        }
    }

    private var shadowOpacity: Double { 0.18 }
    private var shadowRadius: CGFloat { 14 }
    private var shadowY: CGFloat { 8 }
}

/// Bro stays flat. The 3D stage is for cable attachments, not a person.
struct BroSceneBody: BroBodyView {
    var mood: BroMood = .idle
    var size: BroStageSize = .hero

    var body: some View {
        CubeMascot(
            size: pointSize,
            trick: mood.cubeTrick,
            animates: size == .hero || size == .header,
            interactive: size == .hero
        )
        .accessibilityHidden(true)
    }

    private var pointSize: CGFloat {
        switch size {
        case .hero: 168
        case .header: 84
        case .chip: 36
        case .avatar: 28
        }
    }
}

/// Resolves which body to show. Default stays the cube until a screen opts into `.scene`.
struct BroBodyContainer: View {
    var kind: BroBodyKind = .image
    var mood: BroMood = .idle
    var size: BroStageSize = .hero

    var body: some View {
        switch kind {
        case .image:
            CubeMascot(
                size: pointSize,
                trick: mood.cubeTrick,
                animates: size == .hero || size == .header,
                interactive: size == .hero
            )
            .accessibilityHidden(true)
        case .scene:
            BroSceneBody(mood: mood, size: size)
        }
    }

    private var pointSize: CGFloat {
        switch size {
        case .hero: 168
        case .header: 84
        case .chip: 36
        case .avatar: 28
        }
    }
}
