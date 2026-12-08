import SwiftUI

/// Turntable for cable attachments. Drag to orbit, pinch to zoom.
struct Stage3DGalleryView: View {
    @State private var selection: StageModel = .straightBar

    var body: some View {
        VStack(spacing: 0) {
            Stage3DView(model: selection)
                .frame(maxWidth: .infinity)
                .frame(height: 300)
                .background(Color.clear)

            VStack(alignment: .leading, spacing: GymBroSpacing.xxs) {
                Text(selection.title)
                    .font(.headline)
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, GymBroSpacing.xl)
            .padding(.vertical, GymBroSpacing.md)

            ScrollView {
                VStack(alignment: .leading, spacing: GymBroSpacing.lg) {
                    ForEach(StageModelKind.allCases) { kind in
                        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
                            Text(kind.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            chipRow(StageModel.models(in: kind))
                        }
                    }
                }
                .padding(.horizontal, GymBroSpacing.xl)
                .padding(.bottom, GymBroSpacing.xxl)
            }
        }
        .navigationTitle("3D stage")
        .navigationBarTitleDisplayMode(.inline)
        .gymBroForestChrome()
    }

    private var caption: String {
        if selection.bundledURL != nil {
            return "Drag to orbit"
        }
        return "Stand-in. Add \(selection.resourceName).usdz to replace it."
    }

    private func chipRow(_ models: [StageModel]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: GymBroSpacing.sm) {
                ForEach(models) { model in
                    Button {
                        selection = model
                    } label: {
                        Text(model.title)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, GymBroSpacing.md)
                            .padding(.vertical, GymBroSpacing.sm)
                            .background(selection == model ? Color.primary : Color(.tertiarySystemFill), in: Capsule())
                            .foregroundStyle(selection == model ? Color(.systemBackground) : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
