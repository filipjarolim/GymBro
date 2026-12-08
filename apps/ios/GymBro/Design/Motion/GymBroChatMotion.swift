import SwiftUI

/// Math-backed Bro chat motion.
///
/// Design goals:
/// - Critically damped inserts (ζ = 1) → no overshoot / bounce bugs
/// - Polynomial easings map linear progress → perception curves (C¹ / C²)
/// - Schmitt-trigger hysteresis for jump chrome (no flicker)
/// - Raised-cosine typing phasors for continuous, non-stepped dots
enum GymBroChatMotion {
    // MARK: - Time-domain curves

    /// Critically damped (ζ ≈ 1). Settles in ~response without ringing.
    static let insert = Animation.interpolatingSpring(duration: 0.42, bounce: 0)
    /// Approximate cubic ease-out for scroll pin: 1 − (1−t)³ via bezier.
    static let scrollPin = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.38)
    /// Jump chip / suggestion chrome — short, lightly underdamped for tactility.
    static let chrome = Animation.spring(response: 0.3, dampingFraction: 0.92)
    /// Finger-down: snappy (higher ζ still, short response).
    static let pressDown = Animation.spring(response: 0.12, dampingFraction: 0.88)
    /// Finger-up: slower so release doesn’t “snap”.
    static let pressUp = Animation.spring(response: 0.26, dampingFraction: 0.9)
    static let pulse = Animation.easeInOut(duration: 0.28)

    // MARK: - Polynomial easings (unit interval)

    /// Hermite smoothstep — C¹ at endpoints: 3t² − 2t³.
    static func smoothstep(_ t: CGFloat) -> CGFloat {
        let x = clamped01(t)
        return x * x * (3 - 2 * x)
    }

    /// Perlin smootherstep — C² at endpoints: 6t⁵ − 15t⁴ + 10t³.
    static func smootherstep(_ t: CGFloat) -> CGFloat {
        let x = clamped01(t)
        return x * x * x * (x * (x * 6 - 15) + 10)
    }

    /// Cubic ease-out: 1 − (1−t)³.
    static func easeOutCubic(_ t: CGFloat) -> CGFloat {
        let u = 1 - clamped01(t)
        return 1 - u * u * u
    }

    /// Quartic ease-out: 1 − (1−t)⁴ — heavier settle for lift.
    static func easeOutQuart(_ t: CGFloat) -> CGFloat {
        let u = 1 - clamped01(t)
        let u2 = u * u
        return 1 - u2 * u2
    }

    static func clamped01(_ t: CGFloat) -> CGFloat {
        min(max(t, 0), 1)
    }

    static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * clamped01(t)
    }

    // MARK: - Bubble reveal (progress → visuals)

    /// Opacity leads slightly (smootherstep) so text reads before full scale lands.
    static func bubbleOpacity(progress: CGFloat) -> CGFloat {
        smootherstep(progress)
    }

    static func bubbleScale(progress: CGFloat) -> CGFloat {
        lerp(0.97, 1, smoothstep(progress))
    }

    static func bubbleLift(progress: CGFloat) -> CGFloat {
        (1 - easeOutQuart(progress)) * 8
    }

    // MARK: - Typing phasors

    /// f ≈ 1.25 Hz — calm traveling wave.
    private static let typingOmega = 2 * Double.pi * 1.25
    /// 2π/3 → equal phase separation across 3 dots.
    private static let typingPhaseStep = 2 * Double.pi / 3

    /// Raised-cosine envelope in [0, 1]: ½(1 − cos θ). Softer peaks than raw |sin|.
    static func typingEnvelope(time: TimeInterval, index: Int) -> Double {
        let theta = typingOmega * time + Double(index) * typingPhaseStep
        return 0.5 * (1 - cos(theta))
    }

    static func typingY(envelope: Double) -> CGFloat {
        // Ease the vertical travel with smoothstep so the apex isn’t pointy.
        let e = smoothstep(CGFloat(envelope))
        return -e * 3.0
    }

    static func typingScale(envelope: Double) -> CGFloat {
        lerp(0.84, 1.08, smoothstep(CGFloat(envelope)))
    }

    static func typingOpacity(envelope: Double) -> Double {
        Double(lerp(0.34, 0.9, smoothstep(CGFloat(envelope))))
    }

    // MARK: - Jump-to-latest (Schmitt trigger)

    struct BottomProximityGate {
        private(set) var isAwayFromBottom = false
        /// Tuned to end-pad height — “away” once roughly one screen-card above bottom.
        var showThreshold: CGFloat = 120
        var hideThreshold: CGFloat = 48

        mutating func update(distanceFromBottom remaining: CGFloat) -> Bool {
            if isAwayFromBottom {
                if remaining < hideThreshold { isAwayFromBottom = false }
            } else if remaining > showThreshold {
                isAwayFromBottom = true
            }
            return isAwayFromBottom
        }

        mutating func resetToBottom() {
            isAwayFromBottom = false
        }
    }

    /// Scroll viewport snapshot for jump-chip + search-chrome settle.
    struct ViewportMetrics: Equatable {
        var remaining: CGFloat
        var containerHeight: CGFloat
    }

    // MARK: - Press

    static func pressScale(isPressed: Bool) -> CGFloat { isPressed ? 0.97 : 1 }
    static func pressOpacity(isPressed: Bool) -> Double { isPressed ? 0.9 : 1 }

    /// Layout settle after LazyVStack insert (≈ 5 frames @ 120 Hz).
    static let layoutSettleNanos: UInt64 = 42_000_000
    /// Search-tab chrome / keyboard inset settle before a second ease-out pin.
    static let chromeSettleNanos: UInt64 = 140_000_000
    /// Treat container shrink beyond this as “composer/search appeared”.
    static let containerShrinkThreshold: CGFloat = 10

    // MARK: - Chat layout tokens (single source — don’t magic-number in the view)

    /// Scroll end pad so the last bubble clears the search field.
    static let endPad: CGFloat = 64
    /// Soft fade into the search field.
    static let bottomFade: CGFloat = 48
    /// Jump chip above the search field.
    static let jumpChipBottom: CGFloat = 40
}
