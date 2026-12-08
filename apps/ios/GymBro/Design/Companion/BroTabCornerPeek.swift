import SwiftUI
import UIKit

/// Marshmallow peeking in from the bottom-right corner on a diagonal. The system
/// search glass stays in the tab bar so its behavior is unchanged, but it is
/// invisible. Tapping the marshmallow selects that tab, and the tap lifts it.
struct BroMarshmallowTabButton: View {
    var onOpen: () -> Void

    @Environment(GymBroTheme.self) private var theme
    @State private var lifted = false

    var body: some View {
        let stretch = theme.blobPeekStretch
        Button {
            guard !lifted else { return }
            GymBroHaptics.selection()
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                lifted = true
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(170))
                onOpen()
                try? await Task.sleep(for: .milliseconds(280))
                lifted = false
            }
        } label: {
            CubeMascot(
                size: 158,
                trick: lifted ? .peek : .idle,
                animates: true,
                interactive: false
            )
            .rotationEffect(.degrees(lifted ? -14 : -26), anchor: .bottomTrailing)
            .scaleEffect(
                x: 1 + stretch * 0.55,
                y: 1 + stretch * 0.12,
                anchor: .bottomTrailing
            )
            .offset(
                x: (lifted ? 40 : 68) + stretch * 24,
                y: (lifted ? 10 : 28) + stretch * 16
            )
            .frame(width: 92, height: 86, alignment: .bottomTrailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Bro"))
        .accessibilityIdentifier("bro.marshmallow")
    }
}

/// Hides the separated search glass and its symbol. The tab itself stays, so the
/// marshmallow can trigger the same selection.
struct BroSearchGlassHider: UIViewRepresentable {
    var selection: GymBroTab

    func makeUIView(context: Context) -> BroGlassHiderView {
        let view = BroGlassHiderView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: BroGlassHiderView, context: Context) {
        uiView.start()
    }
}

final class BroGlassHiderView: UIView {
    private var link: CADisplayLink?

    func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
        hideNow()
    }

    @objc nonisolated func tick() {
        DispatchQueue.main.async { [weak self] in
            self?.hideNow()
        }
    }

    fileprivate func hideNow() {
        guard let window = window ?? Self.keyWindow else { return }
        hideBroGlass(in: window)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            link?.invalidate()
            link = nil
        } else {
            start()
        }
    }

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
    }
}

@MainActor
private func hideBroGlass(in window: UIWindow) {
    let bounds = window.bounds
    guard bounds.width > 1, bounds.height > 1 else { return }
    for view in window.broSubviews(of: UIView.self) {
        if view is BroGlassHiderView { continue }
        if view.broIsSearchChrome { continue }
        if view.broHasAncestor(identifier: "bro.marshmallow") { continue }
        let frame = view.convert(view.bounds, to: window)
        guard frame.width > 22, frame.height > 22 else { continue }
        guard frame.width < 112, frame.height < 112 else { continue }
        guard frame.midX > bounds.width - 92 else { continue }
        guard frame.midY > bounds.height - 132, frame.midY < bounds.height - 6 else { continue }
        let square = abs(frame.width - frame.height) < 30
        let reachesEdge = frame.maxX > bounds.width - 28
        guard square || reachesEdge else { continue }
        view.alpha = 0
        view.layer.opacity = 0
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
    }
}

private extension UIView {
    func broSubviews<T: UIView>(of type: T.Type) -> [T] {
        var matches: [T] = []
        var stack: [UIView] = [self]
        while let view = stack.popLast() {
            if let match = view as? T { matches.append(match) }
            stack.append(contentsOf: view.subviews)
        }
        return matches
    }

    var broIsSearchChrome: Bool {
        var view: UIView? = self
        while let current = view {
            if current is UISearchBar { return true }
            if current.accessibilityIdentifier == "bro.collapse" { return true }
            view = current.superview
        }
        return false
    }

    func broHasAncestor(identifier: String) -> Bool {
        var view: UIView? = self
        while let current = view {
            if current.accessibilityIdentifier == identifier { return true }
            view = current.superview
        }
        return false
    }
}
