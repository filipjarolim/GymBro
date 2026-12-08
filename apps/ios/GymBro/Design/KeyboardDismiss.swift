import SwiftUI
import UIKit

enum KeyboardDismiss {
    static func endEditing() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

extension View {
    /// Scroll or tap outside fields to dismiss the keyboard without delaying row taps.
    func gymBroKeyboardDismiss() -> some View {
        self
            .scrollDismissesKeyboard(.interactively)
            .background(KeyboardDismissOnTap())
    }

    func gymBroKeyboardToolbar(_ style: GymBroKeyboardToolbarStyle = .standard) -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                switch style {
                case .standard:
                    Spacer()
                    Button("Done") {
                        KeyboardDismiss.endEditing()
                    }
                    .fontWeight(.semibold)
                case .trainer:
                    Image(systemName: "figure.strengthtraining.traditional")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Spacer()
                    Button {
                        KeyboardDismiss.endEditing()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .symbolRenderingMode(.hierarchical)
                            .font(.title3)
                    }
                    .accessibilityLabel("Close keyboard")
                }
            }
        }
    }
}

enum GymBroKeyboardToolbarStyle {
    case standard
    case trainer
}

/// Clears the keyboard on tap without swallowing the tap that hit a control.
private struct KeyboardDismissOnTap: UIViewRepresentable {
    func makeUIView(context: Context) -> TapView {
        let view = TapView()
        view.onTap = { KeyboardDismiss.endEditing() }
        return view
    }

    func updateUIView(_ uiView: TapView, context: Context) {}

    final class TapView: UIView {
        var onTap: (() -> Void)?

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isUserInteractionEnabled = true
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
            tap.cancelsTouchesInView = false
            addGestureRecognizer(tap)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        @objc private func tapped() {
            onTap?()
        }
    }
}
