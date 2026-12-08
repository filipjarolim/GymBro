import SwiftUI

struct BroBlobCustomizeView: View {
    @Environment(GymBroTheme.self) private var theme

    var body: some View {
        List {
            Section {
                CubeMascot(size: 188, interactive: true)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, GymBroSpacing.sm)
                    .listRowBackground(Color.clear)
            }

            Section {
                HStack(spacing: GymBroSpacing.lg) {
                    ForEach(BroTint.allCases) { tint in
                        Button {
                            theme.blobTint = tint
                            GymBroHaptics.selection()
                        } label: {
                            Circle()
                                .fill(swatch(tint))
                                .frame(width: 36, height: 36)
                                .overlay {
                                    if theme.blobTint == tint {
                                        Circle().strokeBorder(Color.primary, lineWidth: 2)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(L10n.text(key: tint.title)))
                    }
                }
                HStack {
                    Text(L10n.text("Accent"))
                    Spacer()
                    Text(L10n.text("Cream"))
                    Spacer()
                    Text(L10n.text("Gray"))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } header: {
                Text(L10n.text("Color"))
            } footer: {
                Text(L10n.text("Accent follows the color you picked for the app."))
            }

            Section {
                HStack(spacing: GymBroSpacing.sm) {
                    ForEach(BroHat.allCases) { hat in
                        Button {
                            theme.blobHat = hat
                            GymBroHaptics.selection()
                        } label: {
                            CubeMascot(size: 58, interactive: false, hat: hat)
                                .frame(width: 64, height: 64)
                                .background(
                                    theme.blobHat == hat ? Color.primary.opacity(0.08) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(L10n.text(key: hat.title)))
                    }
                }
            } header: {
                Text(L10n.text("Hat"))
            }

            Section {
                BroCornerStretchPreview(stretch: theme.blobPeekStretch)
                    .listRowBackground(Color.clear)
                Slider(value: Bindable(theme).blobPeekStretch, in: 0 ... 1)
            } header: {
                Text(L10n.text("Corner"))
            } footer: {
                Text(L10n.text("Stretches Bro in the bottom-right corner."))
            }
        }
        .navigationTitle(L10n.text("Bro"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func swatch(_ tint: BroTint) -> Color {
        switch tint {
        case .accent: theme.secondary
        case .cream: Color(red: 0.96, green: 0.94, blue: 0.90)
        case .gray: Color(red: 0.72, green: 0.74, blue: 0.78)
        }
    }
}

private struct BroCornerStretchPreview: View {
    var stretch: Double

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(.tertiarySystemFill))
            CubeMascot(size: 92, interactive: false)
                .rotationEffect(.degrees(-26), anchor: .bottomTrailing)
                .scaleEffect(x: 1 + stretch * 0.55, y: 1 + stretch * 0.12, anchor: .bottomTrailing)
                .offset(x: 34 + stretch * 14, y: 18 + stretch * 10)
                .frame(width: 78, height: 70, alignment: .bottomTrailing)
                .allowsHitTesting(false)
        }
        .frame(height: 108)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
