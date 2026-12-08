import SwiftUI

enum GymBroSwipe {
    static let flipThreshold: CGFloat = 36
}

extension View {
    /// Swipe left/right to flip muscle map front ↔ back.
    func gymBroSwipeFlipSide(_ side: Binding<MuscleBodySide>, enabled: Bool = true) -> some View {
        modifier(GymBroMuscleSideFlipSwipeModifier(side: side, enabled: enabled))
    }

    /// Swipe left/right to move between adjacent segments (e.g. Journal tabs).
    func gymBroSwipeCycleSegment<S: Hashable>(
        selection: Binding<S>,
        segments: [S],
        enabled: Bool = true
    ) -> some View {
        modifier(GymBroSegmentCycleSwipeModifier(selection: selection, segments: segments, enabled: enabled))
    }
}

private struct GymBroMuscleSideFlipSwipeModifier: ViewModifier {
    @Binding var side: MuscleBodySide
    let enabled: Bool

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(flipGesture)
    }

    private var flipGesture: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .local)
            .onEnded { value in
                guard enabled else { return }
                let dx = value.translation.width
                guard abs(dx) > GymBroSwipe.flipThreshold else { return }
                guard abs(dx) > abs(value.translation.height) else { return }

                withAnimation(GymBroMotion.bodyFlip) {
                    if dx < 0 {
                        side = .back
                    } else {
                        side = .front
                    }
                }
                GymBroHaptics.muscleBodyFlip()
            }
    }
}

private struct GymBroSegmentCycleSwipeModifier<S: Hashable>: ViewModifier {
    @Binding var selection: S
    let segments: [S]
    let enabled: Bool

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(cycleGesture)
    }

    private var cycleGesture: some Gesture {
        DragGesture(minimumDistance: 24, coordinateSpace: .local)
            .onEnded { value in
                guard enabled, segments.count > 1 else { return }
                let dx = value.translation.width
                guard abs(dx) > 48 else { return }
                guard abs(dx) > abs(value.translation.height) * 1.2 else { return }
                guard let index = segments.firstIndex(of: selection) else { return }

                let next: S?
                if dx < 0, index < segments.count - 1 {
                    next = segments[index + 1]
                } else if dx > 0, index > 0 {
                    next = segments[index - 1]
                } else {
                    next = nil
                }

                guard let next else { return }
                withAnimation(GymBroMotion.cardSwap) {
                    selection = next
                }
                GymBroHaptics.selection()
            }
    }
}
