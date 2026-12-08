import Foundation

/// Gym-only product surface; legacy outdoor values may still decode from old sessions.
enum ActivityKind: String, Codable, Sendable, Hashable {
    case strength
    case running
    case walking
    case cycling

    var displayName: String {
        switch self {
        case .strength: L10n.text("Strength")
        case .running: L10n.text("Run")
        case .walking: L10n.text("Walk")
        case .cycling: L10n.text("Ride")
        }
    }

    var systemImage: String {
        switch self {
        case .strength: "figure.strengthtraining.traditional"
        case .running, .walking, .cycling: "figure.run"
        }
    }

    var isStrengthWorkout: Bool {
        self == .strength
    }

    var isOutdoor: Bool {
        switch self {
        case .running, .walking, .cycling: true
        case .strength: false
        }
    }
}

struct RouteCoordinate: Codable, Sendable, Hashable {
    var latitude: Double
    var longitude: Double
    var recordedAt: Date?

    init(latitude: Double, longitude: Double, recordedAt: Date? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.recordedAt = recordedAt
    }
}
