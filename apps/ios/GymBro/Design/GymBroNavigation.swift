import SwiftUI

/// Large, left-aligned root title with optional trailing actions on the **same** row.
/// More top/bottom padding than stock large-title chrome; no Apple split (title below, icons above).
struct GymBroRootTitleBar<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: GymBroSpacing.md) {
            Text(title)
                .font(.largeTitle.bold())
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .accessibilityAddTraits(.isHeader)

            trailing()
        }
        .padding(.horizontal, GymBroSpacing.Screen.horizontal)
        // Extra air under the Dynamic Island / status bar…
        .padding(.top, GymBroSpacing.md)
        // …and before the first content (segmented control / list).
        .padding(.bottom, GymBroSpacing.lg)
        .frame(maxWidth: .infinity)
        .background(GymBroForestPalette.base.opacity(0.01))
    }
}

private struct GymBroRootTitleModifier<Trailing: View>: ViewModifier {
    let title: LocalizedStringKey
    @ViewBuilder var trailing: () -> Trailing

    func body(content: Content) -> some View {
        content
            // Keep a title for the navigation path / accessibility; hide stock chrome.
            .navigationTitle(title)
            .toolbarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                GymBroRootTitleBar(title: title, trailing: trailing)
            }
            .toolbarBackground(GymBroForestPalette.base, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }
}

extension View {
    /// Root-tab title: big, left, same-row trailing actions, roomy vertical padding.
    /// Prefer this on tab roots only — pushed screens should use `navigationTitle` so the back button stays.
    func gymBroRootNavigationTitle<Trailing: View>(
        _ title: LocalizedStringKey,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) -> some View {
        modifier(GymBroRootTitleModifier(title: title, trailing: trailing))
    }

    func gymBroRootNavigationTitle(_ title: LocalizedStringKey) -> some View {
        gymBroRootNavigationTitle(title) { EmptyView() }
    }
}

@MainActor
func gymBroNavIconButton(
    _ systemImage: String,
    label: LocalizedStringKey,
    action: @escaping () -> Void
) -> some View {
    Button(action: action) {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .frame(width: 36, height: 36)
            .contentShape(Rectangle())
            // Inline hit slop — avoids View.gymBroHitTarget isolation edge on free functions.
            .padding(6)
            .contentShape(Rectangle())
            .padding(-6)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
}
