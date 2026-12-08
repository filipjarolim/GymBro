import Foundation
import MuscleMap
import SwiftUI

/// Maps GymBro `MuscleGroup` (wger) ↔ [MuscleMap](https://github.com/melihcolpan/MuscleMap) SDK (MIT).
enum MuscleMapBridge {
    static func bodyGender(from sex: AthleteSex?) -> BodyGender {
        switch sex {
        case .woman: .female
        case .man, .none: .male
        }
    }

    static func bodySide(_ side: MuscleBodySide) -> BodySide {
        switch side {
        case .front: .front
        case .back: .back
        }
    }

    /// Primary MuscleMap slug for a GymBro group.
    static func sdkMuscle(for group: MuscleGroup) -> Muscle? {
        switch group {
        case .chest: .chest
        case .shoulders: .deltoids
        case .biceps: .biceps
        case .triceps: .triceps
        case .forearms: .forearm
        case .abs: .abs
        case .obliques: .obliques
        case .quads: .quadriceps
        case .hamstrings: .hamstring
        case .glutes: .gluteal
        case .calves: .calves
        case .lats: .upperBack
        case .traps: .trapezius
        }
    }

    /// All MuscleMap regions that light up for a GymBro group (bolder coverage).
    static func sdkMuscles(for group: MuscleGroup) -> [Muscle] {
        switch group {
        case .chest: [.chest]
        case .shoulders: [.deltoids]
        case .biceps: [.biceps]
        case .triceps: [.triceps]
        case .forearms: [.forearm]
        case .abs: [.abs]
        case .obliques: [.obliques]
        case .quads: [.quadriceps]
        case .hamstrings: [.hamstring]
        case .glutes: [.gluteal]
        case .calves: [.calves]
        case .lats: [.upperBack, .lowerBack]
        case .traps: [.trapezius]
        }
    }

    static func gymBroGroup(for muscle: Muscle) -> MuscleGroup? {
        switch muscle {
        case .chest, .upperChest, .lowerChest: .chest
        case .deltoids, .frontDeltoid, .rearDeltoid: .shoulders
        case .biceps: .biceps
        case .triceps: .triceps
        case .forearm: .forearms
        case .abs, .upperAbs, .lowerAbs: .abs
        case .obliques, .serratus: .obliques
        case .quadriceps, .innerQuad, .outerQuad, .hipFlexors: .quads
        case .hamstring, .adductors: .hamstrings
        case .gluteal: .glutes
        case .calves, .tibialis, .ankles: .calves
        case .upperBack, .lowerBack, .rhomboids: .lats
        case .trapezius, .upperTrapezius, .lowerTrapezius: .traps
        case .rotatorCuff: .shoulders
        case .feet, .hands, .head, .neck, .knees: nil
        }
    }

    static func heatmapData(from intensities: [MuscleGroup: Double]) -> [MuscleIntensity] {
        var merged: [Muscle: Double] = [:]
        for (group, value) in intensities {
            let clamped = min(1, max(0, value))
            for muscle in sdkMuscles(for: group) {
                merged[muscle] = max(merged[muscle] ?? 0, clamped)
            }
        }
        return merged.map { MuscleIntensity(muscle: $0.key, intensity: $0.value) }
    }

    /// Discrete 1–4 levels for a bold, readable heat map.
    static func steppedIntensities(from intensities: [MuscleGroup: Double]) -> [Muscle: Int] {
        var merged: [Muscle: Int] = [:]
        for (group, value) in intensities where value > 0.04 {
            let step = min(4, max(1, Int((value * 4).rounded(.up))))
            for muscle in sdkMuscles(for: group) {
            merged[muscle] = max(merged[muscle] ?? 0, step)
            }
        }
        return merged
    }

    static func selectedSDKMuscles(for group: MuscleGroup?) -> Set<Muscle> {
        guard let group else { return [] }
        return Set(sdkMuscles(for: group))
    }

    static func selectedSDKMuscles(for groups: [MuscleGroup]) -> Set<Muscle> {
        Set(groups.flatMap { sdkMuscles(for: $0) })
    }

    static func accentHeatmapScale(secondary: Color) -> HeatmapColorScale {
        HeatmapColorScale(
            colors: [
                Color(.tertiarySystemFill),
                secondary.opacity(0.42),
                secondary.opacity(0.72),
                secondary,
            ],
            interpolation: .step(count: 4)
        )
    }

    static func bodyStyle(secondary: Color) -> BodyViewStyle {
        BodyViewStyle(
            defaultFillColor: Color(.secondarySystemFill).opacity(0.72),
            strokeColor: Color(.label).opacity(0.22),
            strokeWidth: 1.35,
            selectionColor: secondary.opacity(0.88),
            selectionStrokeColor: secondary,
            selectionStrokeWidth: 3,
            headColor: Color(.secondarySystemFill).opacity(0.65),
            hairColor: Color(.secondarySystemFill).opacity(0.55)
        )
    }
}
