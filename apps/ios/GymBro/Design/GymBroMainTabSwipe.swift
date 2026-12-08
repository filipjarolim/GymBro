import SwiftUI
import UIKit

extension GymBroTab {
    static let swipeOrder: [GymBroTab] = [.home, .journal, .food, .profile, .trainer]

    func tabBySwiping(offset: Int) -> GymBroTab? {
        guard let index = Self.swipeOrder.firstIndex(of: self) else { return nil }
        let target = index + offset
        guard Self.swipeOrder.indices.contains(target) else { return nil }
        return Self.swipeOrder[target]
    }
}

/// Edge swipes between root tabs without replacing `TabView` style (keeps tab bar + layout).
struct GymBroMainTabSwipe: UIViewRepresentable {
    @Binding var selection: GymBroTab

    func makeCoordinator() -> Coordinator {
        Coordinator(selection: $selection)
    }

    func makeUIView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.coordinator = context.coordinator
        return view
    }

    func updateUIView(_ uiView: AnchorView, context: Context) {
        uiView.coordinator = context.coordinator
        DispatchQueue.main.async {
            uiView.attachIfNeeded()
        }
    }

    static func dismantleUIView(_ uiView: AnchorView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var selection: Binding<GymBroTab>
        private weak var window: UIWindow?
        private var leftEdge: UIScreenEdgePanGestureRecognizer?
        private var rightEdge: UIScreenEdgePanGestureRecognizer?
        private var horizontalPan: UIPanGestureRecognizer?

        init(selection: Binding<GymBroTab>) {
            self.selection = selection
        }

        func attach(to window: UIWindow) {
            guard self.window !== window else { return }
            detach()

            let left = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleLeftEdge(_:)))
            left.edges = .left
            left.delegate = self
            window.addGestureRecognizer(left)

            let right = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleRightEdge(_:)))
            right.edges = .right
            right.delegate = self
            window.addGestureRecognizer(right)

            let pan = UIPanGestureRecognizer(target: self, action: #selector(handleHorizontalPan(_:)))
            pan.delegate = self
            pan.cancelsTouchesInView = false
            window.addGestureRecognizer(pan)

            self.window = window
            leftEdge = left
            rightEdge = right
            horizontalPan = pan
        }

        func detach() {
            if let leftEdge, let window {
                window.removeGestureRecognizer(leftEdge)
            }
            if let rightEdge, let window {
                window.removeGestureRecognizer(rightEdge)
            }
            if let horizontalPan, let window {
                window.removeGestureRecognizer(horizontalPan)
            }
            leftEdge = nil
            rightEdge = nil
            horizontalPan = nil
            window = nil
        }

        @objc private func handleLeftEdge(_ gesture: UIScreenEdgePanGestureRecognizer) {
            guard gesture.state == .ended else { return }
            let translation = gesture.translation(in: gesture.view).x
            guard translation > 50 else { return }
            switchTab(by: -1)
        }

        @objc private func handleRightEdge(_ gesture: UIScreenEdgePanGestureRecognizer) {
            guard gesture.state == .ended else { return }
            let translation = gesture.translation(in: gesture.view).x
            guard translation < -50 else { return }
            switchTab(by: 1)
        }

        @objc private func handleHorizontalPan(_ gesture: UIPanGestureRecognizer) {
            guard gesture.state == .ended else { return }
            let translation = gesture.translation(in: gesture.view)
            guard abs(translation.x) > abs(translation.y) * 1.35, abs(translation.x) > 72 else { return }
            switchTab(by: translation.x < 0 ? 1 : -1)
        }

        private func switchTab(by offset: Int) {
            guard let next = selection.wrappedValue.tabBySwiping(offset: offset) else { return }
            // Instant tab swap — animating selection also animates nav/safe-area fill.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                selection.wrappedValue = next
            }
            GymBroHaptics.selection()
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            if beginsOnListRow(gestureRecognizer) { return false }
            guard gestureRecognizer === horizontalPan,
                  let pan = gestureRecognizer as? UIPanGestureRecognizer,
                  let view = pan.view
            else { return true }
            let velocity = pan.velocity(in: view)
            return abs(velocity.x) > abs(velocity.y) * 1.2
        }

        /// Row actions (delete, repeat, move meal) use the same horizontal drag as tab switching.
        private func beginsOnListRow(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let host = gestureRecognizer.view else { return false }
            let hit = host.hitTest(gestureRecognizer.location(in: host), with: nil)
            var current = hit
            while let node = current {
                if node is UITableViewCell || node is UICollectionViewCell { return true }
                current = node.superview
            }
            return false
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            guard gestureRecognizer === horizontalPan else { return false }
            guard let scroll = nearestScrollView(from: otherGestureRecognizer.view) else { return false }
            return scroll.contentSize.width > scroll.bounds.width + 1
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }

        private func nearestScrollView(from view: UIView?) -> UIScrollView? {
            var current = view
            while let node = current {
                if let scroll = node as? UIScrollView { return scroll }
                current = node.superview
            }
            return nil
        }
    }

    final class AnchorView: UIView {
        weak var coordinator: Coordinator?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            backgroundColor = .clear
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            attachIfNeeded()
        }

        func attachIfNeeded() {
            guard let window, let coordinator else { return }
            coordinator.attach(to: window)
        }
    }
}
