import SwiftUI

/// Canonical SF Symbols — avoid `*.circle.fill` when the chrome already draws a circular hit target.
enum GymBroIcon {
    // Tabs
    static let home = "house.fill"
    static let journal = "calendar"
    static let food = "fork.knife"
    static let profile = "person.fill"
    static let bro = "bubble.left.and.bubble.right.fill"

    // Workout
    static let bodyMap = "figure.stand"
    static let minimize = "chevron.down"
    static let expandSheet = "chevron.up"
    static let add = "plus"
    static let next = "arrow.right"
    static let undo = "arrow.uturn.backward"
    static let finish = "flag.checkered"
    static let log = "checkmark"
    static let reorder = "line.3.horizontal"
    static let discard = "trash"
    static let more = "ellipsis"
    static let dumbbell = "dumbbell.fill"
    static let play = "play.fill"
    static let resume = "arrow.clockwise"

    // Effort — plain glyphs (SetEffortMark supplies the soft disc)
    static let warmup = "flame.fill"
    static let working = "bolt.fill"
    static let failure = "xmark"

    // Home / misc
    static let streak = "flame.fill"
    static let week = "chart.bar.fill"
    static let protein = "leaf.fill"
    static let rest = "moon.zzz.fill"
    static let trained = "checkmark.seal.fill"
    static let supplements = "pills.fill"
    static let repeatLast = "arrow.counterclockwise"
}

struct GymBroSymbol: View {
    let name: String
    var size: CGFloat = 18
    var weight: Font.Weight = .semibold
    var rendering: SymbolRenderingMode = .hierarchical

    var body: some View {
        Image(systemName: name)
            .font(.system(size: size, weight: weight))
            .symbolRenderingMode(rendering)
            .contentTransition(.symbolEffect(.replace))
    }
}

extension View {
    /// Expand the interactive hit area without changing visible layout.
    func gymBroHitTarget(extra: CGFloat = 14) -> some View {
        padding(extra)
            .contentShape(Rectangle())
            .padding(-extra)
    }
}
