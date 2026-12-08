import SwiftUI

/// Hero / header stage for Bro: body, optional speech line, optional primary CTA.
struct BroStageView: View {
    var mood: BroMood = .idle
    var size: BroStageSize = .hero
    var line: String? = nil
    var showsSpeechBubble: Bool = true
    var onTapBody: (() -> Void)? = nil
    var ctaTitle: String? = nil
    var onCTA: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: GymBroSpacing.md) {
            if showsSpeechBubble, let line, !line.isEmpty, size == .hero || size == .header {
                speechBubble(line)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            bodyButton
                .frame(maxWidth: .infinity, maxHeight: size == .hero ? .infinity : nil)

            if let ctaTitle, let onCTA, size == .hero {
                Button(action: onCTA) {
                    Text(ctaTitle)
                        .font(.headline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, GymBroSpacing.md)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal, GymBroSpacing.xxl)
            }
        }
    }

    @ViewBuilder
    private var bodyButton: some View {
        let art = BroBodyContainer(mood: mood, size: size)
            .frame(width: size.fixedSide, height: size.fixedSide)
            .frame(maxWidth: size == .hero || size == .header ? .infinity : nil)
            .frame(maxHeight: size == .hero || size == .header ? .infinity : nil)

        Group {
            if let onTapBody {
                Button(action: onTapBody) {
                    art
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(L10n.text("Bro")))
                .accessibilityHint(Text(L10n.text("Talk to Bro")))
            } else {
                art
            }
        }
        .frame(minHeight: size == .hero ? 180 : (size == .header ? 72 : 36))
        .padding(.horizontal, size == .hero ? GymBroSpacing.xl : GymBroSpacing.sm)
    }

    private func speechBubble(_ text: String) -> some View {
        Text(text)
            .font(size == .hero ? .subheadline.weight(.semibold) : .caption.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(.gymBroInk)
            .padding(.horizontal, GymBroSpacing.lg)
            .padding(.vertical, GymBroSpacing.sm)
            .background {
                RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                    .fill(Color.gymBroChip)
            }
            // Glass is costly in scrollable chat headers — keep it for the Home hero only.
            .modifier(BroSpeechGlassModifier(enabled: size == .hero))
            .padding(.horizontal, GymBroSpacing.xl)
    }
}

private struct BroSpeechGlassModifier: ViewModifier {
    var enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.glassEffect(.regular, in: .rect(cornerRadius: GymBroSpacing.Radius.card))
        } else {
            content
        }
    }
}

/// Tiny Bro for nav / list rows.
struct BroAvatarView: View {
    var mood: BroMood = .idle
    /// When false, skip mood-driven scale so list rows don’t invalidate on every mood tick.
    var reactsToMood: Bool = true

    var body: some View {
        BroBodyContainer(mood: reactsToMood ? mood : .idle, size: .avatar)
            .frame(width: 28, height: 28)
    }
}

/// Ultra-light avatar for dense chat rows (no tiger decode per bubble).
struct BroChatGlyph: View {
    var pulse: Bool = false

    var body: some View {
        CubeMascot(size: 32, trick: pulse ? .nod : .idle, interactive: false)
            .accessibilityHidden(true)
    }
}

/// Compact nav chip that opens Bro chat.
struct BroNavChip: View {
    var mood: BroMood = .idle
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            BroBodyContainer(mood: .idle, size: .chip)
                .frame(width: 36, height: 36)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(L10n.text("Bro")))
    }
}
