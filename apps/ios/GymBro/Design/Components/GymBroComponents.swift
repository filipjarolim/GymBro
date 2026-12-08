import SwiftUI

// MARK: - Layout

struct GymBroScreenHeader: View {
    var title: LocalizedStringKey?
    var subtitle: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: GymBroUX.metaSpacing) {
            if let title {
                Text(title)
                    .font(.title2.weight(.bold))
            }
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct GymBroGlassCard<Content: View>: View {
    var cornerRadius: CGFloat = GymBroSpacing.Radius.panel
    var padding: CGFloat = GymBroSpacing.Screen.cardPadding
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
    }
}

struct GymBroPrimaryButton: View {
    let title: String
    var systemImage: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage {
                    Label(title, systemImage: systemImage)
                } else {
                    Text(title)
                }
            }
            .font(.headline)
        }
        .buttonStyle(.gymBroGlass)
    }
}

struct GymBroSecondaryButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        Button(title, action: action)
            .buttonStyle(.gymBro)
            .font(.subheadline.weight(.semibold))
    }
}

struct GymBroLoadingRow: View {
    var body: some View {
        HStack(spacing: GymBroSpacing.md) {
            ProgressView()
            Text("Loading…")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, GymBroSpacing.sm)
    }
}

struct GymBroErrorBanner: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .font(.subheadline)
            .foregroundStyle(.red)
            .padding(GymBroSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                .red.opacity(0.12),
                in: RoundedRectangle(cornerRadius: GymBroSpacing.Radius.control, style: .continuous)
            )
    }
}

/// Full-screen failure. Same red mark as `GymBroErrorBanner`.
struct GymBroFailureState: View {
    let title: LocalizedStringKey
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
        } description: {
            Text(message)
        }
    }
}

extension View {
    /// System red, so delete and sign-out stay red when the sex accent is blue or pink.
    func gymBroDestructive() -> some View {
        tint(.red)
    }

    /// Drop-in for `.padding(...).glassEffect(.regular, in: .rect(cornerRadius: ...))`.
    func gymBroGlassCard(
        cornerRadius: CGFloat = GymBroSpacing.Radius.panel,
        padding: CGFloat = GymBroSpacing.Screen.cardPadding
    ) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
    }

    /// Home dashboard cards over the forest: opaque adaptive fill under glass.
    func homeGlassCard(
        cornerRadius: CGFloat = GymBroSpacing.Radius.homeCard,
        padding: CGFloat = GymBroSpacing.Screen.homeCardPadding,
        minHeight: CGFloat? = nil
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .padding(padding)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .background {
                shape.fill(.gymBroCard)
            }
            .glassEffect(.regular, in: shape)
    }

    /// Photo-backed glass (forest home) — same opaque adaptive card fill.
    func gymBroPhotoGlass(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background {
            shape.fill(.gymBroCard)
        }
        .glassEffect(.regular, in: shape)
    }
}
