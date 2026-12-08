import SwiftUI
import UIKit

/// Turns the Bro search-tab field into a message composer: bubble icon, Send key,
/// and a cross that only hides the keyboard.
struct TrainerSearchKeyboardConfigurator: UIViewRepresentable {
    var isActive: Bool
    /// False right after the cross, so the search navbar stays without the keyboard popping back.
    var allowsFocus: Bool
    var onCommit: (String) -> Void
    var onDraftChange: (String) -> Void
    /// Fired when the cross asks to leave search. The tab should stay on Bro.
    var onDismissKeyboard: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCommit: onCommit, onDraftChange: onDraftChange, onDismissKeyboard: onDismissKeyboard)
    }

    func makeUIView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.coordinator = context.coordinator
        context.coordinator.startObserving()
        return view
    }

    func updateUIView(_ uiView: AnchorView, context: Context) {
        context.coordinator.onCommit = onCommit
        context.coordinator.onDraftChange = onDraftChange
        context.coordinator.onDismissKeyboard = onDismissKeyboard
        context.coordinator.isActive = isActive
        context.coordinator.allowsFocus = allowsFocus
        uiView.coordinator = context.coordinator
        uiView.setActive(isActive)
    }

    static func dismantleUIView(_ uiView: AnchorView, coordinator: Coordinator) {
        uiView.setActive(false)
        coordinator.stopObserving()
    }

    final class Coordinator: NSObject, UISearchBarDelegate, UITextFieldDelegate {
        var onCommit: (String) -> Void
        var onDraftChange: (String) -> Void
        var onDismissKeyboard: () -> Void
        var isActive = false
        var allowsFocus = true
        /// After the cross hides the keyboard, don't immediately focus the field again.
        private var suppressFocus = false
        private var beginEditingObserver: NSObjectProtocol?
        private weak var styledField: UITextField?
        private weak var styledBar: UISearchBar?

        init(
            onCommit: @escaping (String) -> Void,
            onDraftChange: @escaping (String) -> Void,
            onDismissKeyboard: @escaping () -> Void
        ) {
            self.onCommit = onCommit
            self.onDraftChange = onDraftChange
            self.onDismissKeyboard = onDismissKeyboard
        }

        func startObserving() {
            guard beginEditingObserver == nil else { return }
            beginEditingObserver = NotificationCenter.default.addObserver(
                forName: UITextField.textDidBeginEditingNotification,
                object: nil,
                queue: .main
            ) { [weak self] note in
                guard let self, self.isActive,
                      let field = note.object as? UITextField,
                      self.looksLikeBroComposer(field)
                else { return }
                self.styleField(field, refreshKeyboard: true)
                if let bar = field.findAncestor(of: UISearchBar.self) {
                    self.styleSearchBar(bar)
                }
            }
        }

        func stopObserving() {
            if let beginEditingObserver {
                NotificationCenter.default.removeObserver(beginEditingObserver)
                self.beginEditingObserver = nil
            }
            styledField = nil
            styledBar = nil
        }

        func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
            commit(text: searchBar.text, field: searchBar.searchTextField)
        }

        func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
            onDraftChange(searchText)
        }

        /// The search-tab cross. Hide the keyboard and stay on Bro.
        func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
            hideKeyboard(searchBar.searchTextField)
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            commit(text: textField.text, field: textField)
            return true
        }

        func textFieldShouldClear(_ textField: UITextField) -> Bool {
            onDraftChange("")
            DispatchQueue.main.async { [weak self, weak textField] in
                guard let textField else { return }
                self?.hideKeyboard(textField)
            }
            return true
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            guard let bar = textField.findAncestor(of: UISearchBar.self) else { return }
            retargetDismissButtons(around: bar)
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            guard let bar = textField.findAncestor(of: UISearchBar.self) else { return }
            styleSearchBar(bar)
            styleField(textField, refreshKeyboard: false)
        }

        func configure(searchBar: UISearchBar) {
            styleSearchBar(searchBar)
            styleField(searchBar.searchTextField, refreshKeyboard: false)
            clearSearchPlatter(searchBar)
            retargetDismissButtons(around: searchBar)
        }

        /// The cross next to the search field. Point it at keyboard dismissal instead of leaving Bro.
        private func retargetDismissButtons(around bar: UISearchBar) {
            let field = bar.searchTextField
            var host: UIView? = bar
            for _ in 0..<8 {
                guard let current = host else { break }
                for button in current.findSubviews(of: UIButton.self) where !button.isDescendant(of: field) {
                    guard looksLikeDismiss(button) else { continue }
                    let already = button.allTargets.contains { ($0 as AnyObject) === self }
                    guard !already else { continue }
                    for target in button.allTargets {
                        button.removeTarget(target, action: nil, for: .touchUpInside)
                    }
                    button.addTarget(self, action: #selector(dismissTapped), for: .touchUpInside)
                }
                host = current.superview
            }
        }

        private func looksLikeDismiss(_ button: UIButton) -> Bool {
            let raw = button.accessibilityLabel ?? button.currentTitle ?? ""
            let label = raw.folding(options: .diacriticInsensitive, locale: .current).lowercased()
            return label.contains("cancel")
                || label.contains("dismiss")
                || label.contains("close")
                || label.contains("collapse")
                || label.contains("zrus")
                || label.contains("zavri")
        }

        private var collapseButton: UIButton?

        /// Sits on the trailing edge of the message field. The search tab does not keep a system cross.
        func placeCollapseButton(in window: UIWindow) {
            guard isActive, let field = composerField(in: window) else {
                collapseButton?.isHidden = true
                return
            }
            let button = collapseButton ?? makeCollapseButton()
            collapseButton = button
            if field.rightView?.accessibilityIdentifier == "bro.collapse.pad" {
                field.rightView = nil
                field.rightViewMode = .never
            }
            if button.superview !== window {
                window.addSubview(button)
            }
            let fieldFrame = field.convert(field.bounds, to: window)
            guard fieldFrame.width > 40, fieldFrame.height > 20 else { return }
            let neighbor = bottomLeftNeighbor(of: field, in: window)
            let edge = neighbor?.minX ?? 12
            let size = min(max(neighbor?.width ?? fieldFrame.height, 40), 58)
            let gap = neighbor.map { max(6, fieldFrame.minX - $0.maxX) } ?? 8
            let buttonX = window.bounds.width - edge - size
            let frame = CGRect(
                x: buttonX,
                y: fieldFrame.midY - size / 2,
                width: size,
                height: size
            )
            button.frame = frame
            button.isHidden = false
            window.bringSubviewToFront(button)
            let limit = buttonX - gap
            let bar = field.findAncestor(of: UISearchBar.self) ?? field
            insetTrailing(of: bar, toWindowX: limit, in: window)
        }

        /// The Home control sits just left of the field. Mirror that inset on the right.
        private func bottomLeftNeighbor(of field: UITextField, in window: UIWindow) -> CGRect? {
            let fieldFrame = field.convert(field.bounds, to: window)
            var best: CGRect?
            for view in window.findSubviews(of: UIView.self) {
                if view === collapseButton || view.isDescendant(of: field) || field.isDescendant(of: view) { continue }
                if view.accessibilityIdentifier == "bro.collapse" { continue }
                let frame = view.convert(view.bounds, to: window)
                guard frame.width > 32, frame.width < 78, frame.height > 32, frame.height < 78 else { continue }
                guard abs(frame.width - frame.height) < 18 else { continue }
                guard abs(frame.midY - fieldFrame.midY) < 28 else { continue }
                guard frame.maxX <= fieldFrame.minX + 6 else { continue }
                if best == nil || frame.maxX > (best?.maxX ?? 0) {
                    best = frame
                }
            }
            return best
        }

        private func insetTrailing(of bar: UIView, toWindowX limit: CGFloat, in window: UIWindow) {
            let frame = bar.convert(bar.bounds, to: window)
            let overflow = frame.maxX - limit
            guard overflow > 1, frame.width - overflow > 80 else { return }
            bar.frame.size.width -= overflow
            guard let host = bar.superview else { return }
            let hostFrame = host.convert(host.bounds, to: window)
            let inset = hostFrame.maxX - limit
            if let pin = host.constraints.first(where: { $0.identifier == "bro.fieldTrailing" }) {
                pin.constant = -inset
                return
            }
            for constraint in host.constraints where constraint.identifier != "bro.fieldTrailing" {
                let hitsTrailing = (constraint.firstItem as? UIView) === bar && constraint.firstAttribute == .trailing
                    || (constraint.secondItem as? UIView) === bar && constraint.secondAttribute == .trailing
                if hitsTrailing { constraint.priority = UILayoutPriority(750) }
            }
            let pin = bar.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -inset)
            pin.identifier = "bro.fieldTrailing"
            pin.priority = .required
            pin.isActive = true
        }

        func hideCollapseButton() {
            collapseButton?.isHidden = true
        }

        private func makeCollapseButton() -> UIButton {
            var config = UIButton.Configuration.glass()
            config.image = UIImage(
                systemName: "keyboard.chevron.compact.down",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
            )
            config.baseForegroundColor = .label
            config.cornerStyle = .capsule
            let button = UIButton(configuration: config)
            button.accessibilityIdentifier = "bro.collapse"
            button.accessibilityLabel = L10n.text("Collapse")
            button.addTarget(self, action: #selector(dismissTapped), for: .touchUpInside)
            return button
        }

        private func composerField(in window: UIWindow) -> UITextField? {
            let fields = window.findSubviews(of: UITextField.self)
            if let matched = fields.first(where: { looksLikeBroComposer($0) && $0.bounds.width > 40 }) {
                return matched
            }
            return fields
                .filter { field in
                    let frame = field.convert(field.bounds, to: window)
                    return field.bounds.width > 140 && frame.midY > window.bounds.height * 0.55
                }
                .max { lhs, rhs in
                    lhs.convert(lhs.bounds, to: window).maxY < rhs.convert(rhs.bounds, to: window).maxY
                }
        }

        /// The search tab paints a light plate behind the field. Drop it so the chat shadow can reach the screen edge.
        private func clearSearchPlatter(_ bar: UISearchBar) {
            bar.backgroundImage = UIImage()
            bar.setBackgroundImage(UIImage(), for: .any, barMetrics: .default)
            bar.backgroundColor = .clear
            bar.isTranslucent = true
            bar.searchBarStyle = .minimal
            let field = bar.searchTextField
            for view in bar.findSubviews(of: UIView.self) {
                if view === field || view.isDescendant(of: field) { continue }
                if field.isDescendant(of: view) { continue }
                let name = NSStringFromClass(type(of: view))
                let isPlate = view is UIVisualEffectView
                    || name.contains("Background")
                    || name.contains("Backdrop")
                    || name.contains("Platter")
                guard isPlate else { continue }
                view.alpha = 0
                view.isUserInteractionEnabled = false
                (view as? UIVisualEffectView)?.effect = nil
            }
            var ancestor = bar.superview
            for _ in 0..<3 {
                guard let current = ancestor else { break }
                let height = current.bounds.height
                if height > 0, height < 220 {
                    current.backgroundColor = .clear
                    if let effect = current as? UIVisualEffectView {
                        effect.effect = nil
                    }
                }
                ancestor = current.superview
            }
        }

        @objc private func dismissTapped() {
            hideKeyboard(styledField)
        }

        private func styleSearchBar(_ searchBar: UISearchBar) {
            styledBar = searchBar
            if searchBar.delegate !== self {
                searchBar.delegate = self
            }
            let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
            let bubble = UIImage(systemName: "bubble.left.fill", withConfiguration: config)?
                .withTintColor(.secondaryLabel, renderingMode: .alwaysOriginal)
            let clear = UIImage(systemName: "xmark.circle.fill", withConfiguration: config)?
                .withTintColor(.tertiaryLabel, renderingMode: .alwaysOriginal)
            searchBar.setImage(bubble, for: .search, state: .normal)
            searchBar.setImage(bubble, for: .search, state: .highlighted)
            searchBar.setImage(clear, for: .clear, state: .normal)
            searchBar.returnKeyType = .send
            searchBar.searchBarStyle = .minimal
            searchBar.autocapitalizationType = .sentences
            searchBar.autocorrectionType = .yes
        }

        private func styleField(_ field: UITextField, refreshKeyboard: Bool) {
            styledField = field
            if field.delegate !== self {
                field.delegate = self
            }
            field.keyboardType = .default
            field.enablesReturnKeyAutomatically = true
            field.autocapitalizationType = .sentences
            field.autocorrectionType = .yes
            field.clearButtonMode = field.rightView == nil ? .whileEditing : .never
            if field.constraints.contains(where: { $0.identifier == "bro.fieldHeight" }) == false {
                let height = field.heightAnchor.constraint(equalToConstant: 48)
                height.identifier = "bro.fieldHeight"
                height.priority = UILayoutPriority(999)
                height.isActive = true
            }

            // Replace the default magnifying-glass left accessory with a message glyph.
            let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
            let bubble = UIImage(systemName: "bubble.left.fill", withConfiguration: config)?
                .withTintColor(.secondaryLabel, renderingMode: .alwaysOriginal)
            let iconView = UIImageView(image: bubble)
            iconView.contentMode = .scaleAspectFit
            iconView.frame = CGRect(x: 0, y: 0, width: 28, height: 22)
            field.leftView = iconView
            field.leftViewMode = .always

            let needsSendKey = field.returnKeyType != .send
            if needsSendKey {
                field.returnKeyType = .send
            }
            // Search keyboards often ignore returnKeyType until input views refresh once.
            if refreshKeyboard, field.isFirstResponder, needsSendKey {
                field.reloadInputViews()
            }
        }

        private func looksLikeBroComposer(_ field: UITextField) -> Bool {
            guard let placeholder = field.placeholder?.lowercased() else {
                // Prompt can lag one frame on the search tab.
                return field.findAncestor(of: UISearchBar.self) != nil
            }
            return placeholder.contains("bro")
                || placeholder.contains("trainer")
                || placeholder.contains("trenér")
                || placeholder.contains("trener")
                || placeholder.contains("message")
        }

        private func commit(text: String?, field: UITextField) {
            let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !trimmed.isEmpty else { return }
            onDraftChange(trimmed)
            onCommit(trimmed)
            hideKeyboard(field)
        }

        private func hideKeyboard(_ field: UITextField?) {
            suppressFocus = true
            onDismissKeyboard()
            field?.resignFirstResponder()
            styledBar?.resignFirstResponder()
        }

        fileprivate func noteTabEntered() {
            suppressFocus = false
        }

        fileprivate func focusIfNeeded() {
            guard isActive, allowsFocus, !suppressFocus, let field = styledField, !field.isFirstResponder else { return }
            field.becomeFirstResponder()
        }
    }

    final class AnchorView: UIView {
        weak var coordinator: Coordinator?
        private var isActive = false
        private var pending: DispatchWorkItem?
        private var link: CADisplayLink?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            backgroundColor = .clear
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil, isActive {
                scheduleStylePass()
                startLink()
            } else if window == nil {
                stopLink()
            }
        }

        func setActive(_ active: Bool) {
            guard active != isActive else { return }
            isActive = active
            pending?.cancel()
            pending = nil
            if active {
                coordinator?.noteTabEntered()
                scheduleStylePass()
                startLink()
            } else {
                stopLink()
                coordinator?.hideCollapseButton()
            }
        }

        private func startLink() {
            guard link == nil else { return }
            let link = CADisplayLink(target: self, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        private func stopLink() {
            link?.invalidate()
            link = nil
        }

        @objc nonisolated func tick() {
            DispatchQueue.main.async { [weak self] in
                self?.placeCollapse()
            }
        }

        private func placeCollapse() {
            guard isActive, let root = window ?? Self.keyWindow else { return }
            coordinator?.placeCollapseButton(in: root)
        }

        private func scheduleStylePass() {
            pending?.cancel()
            let work = DispatchWorkItem { [weak self] in
                self?.styleVisibleBars()
            }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
        }

        private func styleVisibleBars() {
            guard let coordinator, let root = window ?? Self.keyWindow else { return }
            for bar in root.findSubviews(of: UISearchBar.self) {
                let placeholder = (bar.placeholder ?? bar.searchTextField.placeholder ?? "").lowercased()
                let matches = placeholder.contains("bro")
                    || placeholder.contains("message")
                    || placeholder.contains("trainer")
                    || placeholder.contains("trenér")
                    || placeholder.contains("trener")
                    || placeholder.isEmpty
                guard matches else { continue }
                coordinator.configure(searchBar: bar)
                coordinator.focusIfNeeded()
            }
            coordinator.placeCollapseButton(in: root)
        }

        private static var keyWindow: UIWindow? {
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
                .first { $0.isKeyWindow }
        }
    }
}

private extension UIView {
    func findSubviews<T: UIView>(of type: T.Type) -> [T] {
        var matches: [T] = []
        var stack: [UIView] = [self]
        while let view = stack.popLast() {
            if let match = view as? T { matches.append(match) }
            stack.append(contentsOf: view.subviews)
        }
        return matches
    }

    func findAncestor<T: UIView>(of type: T.Type) -> T? {
        var view: UIView? = superview
        while let current = view {
            if let match = current as? T { return match }
            view = current.superview
        }
        return nil
    }
}
