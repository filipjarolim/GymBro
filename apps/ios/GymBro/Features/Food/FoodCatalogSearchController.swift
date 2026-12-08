import Foundation
import Observation

/// Debounced catalog search with a generation guard so stale responses are ignored.
@Observable
@MainActor
final class FoodCatalogSearchController {
    var results: [FoodProduct] = []
    var isSearching = false
    var searchError: String?

    private var generation = 0

    static let searchFailedMessage = "Couldn’t search foods. Check the connection and try again."

    func schedule(_ text: String) {
        generation += 1
        let current = generation
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            guard current == generation else { return }
            await run(text, generation: current)
        }
    }

    func run(_ text: String, generation current: Int) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            searchError = nil
            return
        }
        isSearching = true
        searchError = nil
        defer { isSearching = false }
        do {
            let page = try await OpenFoodFactsAPI.shared.search(matching: trimmed)
            guard current == generation else { return }
            results = page.foods
        } catch {
            guard current == generation else { return }
            results = []
            searchError = Self.searchFailedMessage
        }
    }
}
