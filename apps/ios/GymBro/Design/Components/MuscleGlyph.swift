import MuscleMap
import SwiftUI

/// Mini muscle thumbnail from [MuscleMap](https://github.com/melihcolpan/MuscleMap) (MIT).
/// Same open-source SVG body paths as the interactive map — not SF Symbols / AI blobs.
struct MuscleGlyph: View {
    @Environment(GymBroTheme.self) private var theme
    @Environment(\.gymBroAccent) private var accent

    let group: MuscleGroup
    var size: CGFloat = 28

    private var side: MuscleBodySide { group.preferredBodySide }

    var body: some View {
        BodyView(
            gender: MuscleMapBridge.bodyGender(from: theme.sex),
            side: MuscleMapBridge.bodySide(side),
            style: thumbnailStyle
        )
        .highlight(MuscleMapBridge.sdkMuscles(for: group), color: accent, opacity: 1)
        .allowsHitTesting(false)
        .frame(width: size * 0.55, height: size)
        .clipped()
        .accessibilityHidden(true)
    }

    private var thumbnailStyle: BodyViewStyle {
        BodyViewStyle(
            defaultFillColor: Color(.tertiarySystemFill),
            strokeColor: Color(.separator).opacity(0.35),
            strokeWidth: 0.4,
            selectionColor: accent,
            selectionStrokeColor: .clear,
            selectionStrokeWidth: 0,
            headColor: Color(.tertiarySystemFill),
            hairColor: Color(.tertiarySystemFill)
        )
    }
}

struct MuscleGlyphLabel: View {
    let group: MuscleGroup
    var title: String? = nil
    var glyphSize: CGFloat = 28
    var font: Font = .subheadline.weight(.semibold)

    var body: some View {
        HStack(spacing: 8) {
            MuscleGlyph(group: group, size: glyphSize)
            Text(title ?? group.displayName)
                .font(font)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title ?? group.displayName)
    }
}
