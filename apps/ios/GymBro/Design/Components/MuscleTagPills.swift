import SwiftUI

struct MuscleTagPills: View {
    let groups: [MuscleGroup]
    var compact = false
    var highlighted: MuscleGroup?

    var body: some View {
        if groups.isEmpty {
            EmptyView()
        } else {
            FlowLayout(spacing: compact ? 6 : 8) {
                ForEach(groups) { group in
                    let isHighlighted = highlighted == group
                    HStack(spacing: 6) {
                        MuscleGlyph(group: group, size: compact ? 16 : 18)
                        Text(group.displayName)
                    }
                    .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                    .padding(.horizontal, compact ? 8 : 10)
                    .padding(.vertical, compact ? 5 : 7)
                    .background(.gymBroAccent(opacity: isHighlighted ? 0.24 : 0.12), in: Capsule())
                    .foregroundStyle(.gymBroAccent)
                    .animation(GymBroMotion.muscleHeat, value: isHighlighted)
                }
            }
        }
    }
}
