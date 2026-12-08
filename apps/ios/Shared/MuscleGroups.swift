import Foundation

/// Canonical muscle groups for body map, set levels, and exercise tags (aligned with wger).
enum MuscleGroup: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case chest
    case shoulders
    case biceps
    case triceps
    case forearms
    case abs
    case obliques
    case quads
    case hamstrings
    case glutes
    case calves
    case lats
    case traps

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .chest: L10n.text("Chest")
        case .shoulders: L10n.text("Shoulders")
        case .biceps: L10n.text("Biceps")
        case .triceps: L10n.text("Triceps")
        case .forearms: L10n.text("Forearms")
        case .abs: L10n.text("Abs")
        case .obliques: L10n.text("Obliques")
        case .quads: L10n.text("Quads")
        case .hamstrings: L10n.text("Hamstrings")
        case .glutes: L10n.text("Glutes")
        case .calves: L10n.text("Calves")
        case .lats: L10n.text("Lats")
        case .traps: L10n.text("Traps")
        }
    }

    var showsOnFront: Bool {
        switch self {
        case .chest, .shoulders, .biceps, .forearms, .abs, .obliques, .quads, .calves:
            true
        case .triceps, .hamstrings, .glutes, .lats, .traps:
            false
        }
    }

    var showsOnBack: Bool {
        switch self {
        case .triceps, .hamstrings, .glutes, .calves, .lats, .traps, .shoulders, .forearms:
            true
        case .chest, .biceps, .abs, .obliques, .quads:
            false
        }
    }

    /// Prefer `MuscleGlyph` in UI — SF Symbols have no accurate muscle icons.
    /// Kept only for rare system APIs that require a symbol name.
    var systemImage: String {
        switch self {
        case .chest: "figure.strengthtraining.traditional"
        case .shoulders: "figure.arms.open"
        case .biceps, .triceps: "dumbbell.fill"
        case .forearms: "hand.raised.fill"
        case .abs, .obliques: "figure.core.training"
        case .quads: "figure.squat"
        case .hamstrings, .glutes: "figure.step.training"
        case .calves: "figure.walk"
        case .lats: "figure.rower"
        case .traps: "figure.strengthtraining.functional"
        }
    }

    /// Preferred body view when selecting this muscle.
    var preferredBodySide: MuscleBodySide {
        showsOnFront ? .front : .back
    }

    func volumeLabel(averageWeeklySets: Double) -> String {
        switch averageWeeklySets {
        case ..<4: L10n.text("Light")
        case ..<10: L10n.text("Moderate")
        case ..<16: L10n.text("High")
        default: L10n.text("Very high")
        }
    }

    /// Primary wger `/api/v2/muscle/` ID for local/custom catalog entries.
    var primaryWgerMuscleID: Int {
        switch self {
        case .chest: 4
        case .shoulders: 2
        case .biceps: 1
        case .triceps: 5
        case .forearms: 13
        case .abs: 6
        case .obliques: 14
        case .quads: 10
        case .hamstrings: 11
        case .glutes: 8
        case .calves: 7
        case .lats: 12
        case .traps: 9
        }
    }

    /// wger `/api/v2/muscle/` IDs
    static func fromWgerMuscle(id: Int) -> MuscleGroup? {
        switch id {
        case 4: .chest
        case 2: .shoulders
        case 1: .biceps
        case 5: .triceps
        case 13: .biceps // brachialis — closer to arm flexors than forearm extensors
        case 6: .abs
        case 14: .obliques
        case 10: .quads
        case 11: .hamstrings
        case 8: .glutes
        case 7, 15: .calves
        case 12: .lats
        case 9: .traps
        case 3: .shoulders // serratus anterior — grouped with shoulders
        default: nil
        }
    }

    static func resolve(fromWgerMuscleIDs ids: [Int]) -> [MuscleGroup] {
        var seen = Set<MuscleGroup>()
        var ordered: [MuscleGroup] = []
        for id in ids {
            guard let group = fromWgerMuscle(id: id), seen.insert(group).inserted else { continue }
            ordered.append(group)
        }
        return ordered
    }

    static func fromStored(rawValues: [String]) -> [MuscleGroup] {
        rawValues.compactMap { MuscleGroup(rawValue: $0) }
    }
}

enum MuscleBodySide: String, CaseIterable, Sendable {
    case front
    case back
}
