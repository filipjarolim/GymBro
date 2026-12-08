import Foundation

/// Cable attachments the stage can show. Each one ships as
/// `GymBro/Resources/Models/stage-<id>.usdz`. The parts below are only a fallback.
enum StageModel: String, CaseIterable, Identifiable, Sendable {
    case straightBar = "straight-bar"
    case latBar = "lat-bar"
    case rope = "rope"
    case vBar = "v-bar"
    case dHandle = "d-handle"
    case ankleCuff = "ankle-cuff"

    var id: String { rawValue }

    var resourceName: String { "stage-\(rawValue)" }

    var title: String {
        switch self {
        case .straightBar: "Straight bar"
        case .latBar: "Lat bar"
        case .rope: "Rope"
        case .vBar: "V-bar"
        case .dHandle: "D-handle"
        case .ankleCuff: "Ankle cuff"
        }
    }

    var kind: StageModelKind { .attachment }

    var bundledURL: URL? {
        Bundle.main.url(forResource: resourceName, withExtension: "usdz")
    }

    var parts: [StagePart] {
        switch self {
        case .straightBar, .latBar:
            return [Self.part(.cylinder, 0.05, 2.2, roll: .pi / 2, color: StagePaint.steel, metal: 0.8, roughness: 0.3)]
        case .rope:
            return [
                Self.part(.cylinder, 0.05, 1.1, x: -0.08, color: StagePaint.rubber, metal: 0, roughness: 0.6),
                Self.part(.cylinder, 0.05, 1.1, x: 0.08, color: StagePaint.rubber, metal: 0, roughness: 0.6),
            ]
        case .vBar:
            return [
                Self.part(.cylinder, 0.05, 0.7, x: -0.12, roll: 0.6, color: StagePaint.steel, metal: 0.8, roughness: 0.3),
                Self.part(.cylinder, 0.05, 0.7, x: 0.12, roll: -0.6, color: StagePaint.steel, metal: 0.8, roughness: 0.3),
            ]
        case .dHandle:
            return [Self.part(.cylinder, 0.08, 0.4, roll: .pi / 2, color: StagePaint.rubber, metal: 0, roughness: 0.6)]
        case .ankleCuff:
            return [Self.part(.cylinder, 0.28, 0.16, color: StagePaint.rubber, metal: 0, roughness: 0.6)]
        }
    }

    static func models(in kind: StageModelKind) -> [StageModel] {
        allCases.filter { $0.kind == kind }
    }

    private static func part(
        _ shape: StageShape,
        _ width: Float,
        _ height: Float,
        _ depth: Float = 0,
        x: Float = 0,
        y: Float = 0,
        z: Float = 0,
        roll: Float = 0,
        color: StageRGB,
        metal: Float = 0.12,
        roughness: Float = 0.48
    ) -> StagePart {
        StagePart(
            shape: shape,
            width: width,
            height: height,
            depth: depth,
            x: x,
            y: y,
            z: z,
            roll: roll,
            color: color,
            metal: metal,
            roughness: roughness
        )
    }
}

enum StageModelKind: String, CaseIterable, Identifiable, Sendable {
    case attachment

    var id: String { rawValue }

    var title: String { "Attachments" }
}

enum StageShape: Sendable, Equatable {
    case box
    case sphere
    case cylinder
}

struct StageRGB: Sendable, Equatable {
    var r: Float
    var g: Float
    var b: Float
}

enum StagePaint {
    static let steel = StageRGB(r: 0.78, g: 0.80, b: 0.83)
    static let rubber = StageRGB(r: 0.07, g: 0.07, b: 0.08)
}

struct StagePart: Sendable, Equatable {
    var shape: StageShape
    var width: Float
    var height: Float
    var depth: Float
    var x: Float
    var y: Float
    var z: Float
    var roll: Float
    var color: StageRGB
    var metal: Float
    var roughness: Float
}
