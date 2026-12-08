import SwiftUI

/// Shared man/woman control. Onboarding uses full cards; settings uses one compact row.
struct AthleteSexChoice: View {
    enum Layout {
        case stacked
        case inline
    }

    var selection: AthleteSex?
    var layout: Layout = .stacked
    var onSelect: (AthleteSex) -> Void

    var body: some View {
        switch layout {
        case .stacked:
            VStack(spacing: 12) {
                ForEach(AthleteSex.allCases) { sex in
                    stackedOption(sex)
                }
            }
        case .inline:
            HStack(spacing: 8) {
                ForEach(AthleteSex.allCases) { sex in
                    inlineOption(sex)
                }
            }
        }
    }

    private func stackedOption(_ sex: AthleteSex) -> some View {
        let accent = GymBroPalette.accent(for: sex)
        let isSelected = selection == sex
        return Button {
            onSelect(sex)
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .fill(accent)
                    .frame(width: 14, height: 14)
                Text(sex.title)
                    .font(.headline)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(accent)
                }
            }
            .padding(.horizontal, 8)
            .foregroundStyle(.primary)
        }
        .buttonStyle(.gymBroGlass)
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(accent.opacity(0.7), lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func inlineOption(_ sex: AthleteSex) -> some View {
        let accent = GymBroPalette.accent(for: sex)
        let isSelected = selection == sex
        return Button {
            onSelect(sex)
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(accent)
                    .frame(width: 8, height: 8)
                Text(sex.title)
                    .font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .foregroundStyle(.primary)
        }
        .buttonStyle(.gymBroCapsule)
        .overlay {
            if isSelected {
                Capsule()
                    .strokeBorder(accent.opacity(0.7), lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
