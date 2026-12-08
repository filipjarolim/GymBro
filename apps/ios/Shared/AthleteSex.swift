import Foundation

/// Foundational split for the app. Drives the accent color and any later sex-specific behavior.
enum AthleteSex: String, Codable, CaseIterable, Sendable, Identifiable {
    case man
    case woman

    var id: String { rawValue }

    var title: String {
        switch self {
        case .man: L10n.text("Man")
        case .woman: L10n.text("Woman")
        }
    }
}
