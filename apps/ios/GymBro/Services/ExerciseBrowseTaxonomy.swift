import Foundation

/// Hierarchical browse tree: movement family → variation → laterality.
enum ExerciseBrowseTaxonomy {
    enum Family: String, CaseIterable, Identifiable, Hashable, Sendable {
        case curls
        case presses
        case rows
        case pulldowns
        case pullups
        case squats
        case deadlifts
        case lunges
        case flyes
        case raises
        case extensions
        case pushdowns
        case kicks
        case carries
        case other

        var id: String { rawValue }

        var title: String {
            switch self {
            case .curls: L10n.text("Curls")
            case .presses: L10n.text("Presses")
            case .rows: L10n.text("Rows")
            case .pulldowns: L10n.text("Pulldowns")
            case .pullups: L10n.text("Pull-ups")
            case .squats: L10n.text("Squats")
            case .deadlifts: L10n.text("Deadlifts")
            case .lunges: L10n.text("Lunges")
            case .flyes: L10n.text("Flyes")
            case .raises: L10n.text("Raises")
            case .extensions: L10n.text("Extensions")
            case .pushdowns: L10n.text("Pushdowns")
            case .kicks: L10n.text("Kicks")
            case .carries: L10n.text("Carries")
            case .other: L10n.text("Other")
            }
        }

        var systemImage: String {
            switch self {
            case .curls: "figure.strengthtraining.traditional"
            case .presses: "dumbbell.fill"
            case .rows: "figure.rower"
            case .pulldowns, .pullups: "figure.climbing"
            case .squats: "figure.cross.training"
            case .deadlifts: "figure.strengthtraining.functional"
            case .lunges: "figure.step.training"
            case .flyes: "heart.fill"
            case .raises: "arrow.up.to.line"
            case .extensions: "arrow.up.right"
            case .pushdowns: "arrow.down.to.line"
            case .kicks: "figure.kickboxing"
            case .carries: "figure.walk"
            case .other: "ellipsis.circle"
            }
        }

        /// Prefer these families in the grid (Other last).
        static var browseOrder: [Family] {
            allCases.filter { $0 != .other } + [.other]
        }
    }

    struct Variation: Identifiable, Hashable, Sendable {
        var id: String { key }
        var key: String
        var title: String
        var exercises: [WgerExerciseInfo]

        var representative: WgerExerciseInfo {
            exercises.max(by: { ExerciseCatalogLogic.qualityScore($0) < ExerciseCatalogLogic.qualityScore($1) })
                ?? exercises[0]
        }
    }

    struct Tree: Sendable {
        var families: [(family: Family, variations: [Variation])]
    }

    static func classify(_ exercise: WgerExerciseInfo) -> Family {
        let name = fold(exercise.displayName)
        let tokens = Set(name.split(separator: " ").map(String.init))

        if matches(tokens, name, anyOf: ["curl", "curls"]) { return .curls }
        if matches(tokens, name, anyOf: ["pulldown", "pulldowns", "lat pulldown"]) { return .pulldowns }
        if matches(tokens, name, anyOf: ["pullup", "pullups", "pull-up", "chinup", "chin-up", "chinups"]) { return .pullups }
        if matches(tokens, name, anyOf: ["pushdown", "pushdowns", "push-down"]) { return .pushdowns }
        if matches(tokens, name, anyOf: ["deadlift", "deadlifts", "rdl", "rdls"]) { return .deadlifts }
        if matches(tokens, name, anyOf: ["squat", "squats"]) { return .squats }
        if matches(tokens, name, anyOf: ["lunge", "lunges", "split squat"]) { return .lunges }
        if matches(tokens, name, anyOf: ["fly", "flye", "flyes", "flies"]) { return .flyes }
        if matches(tokens, name, anyOf: ["raise", "raises", "shrug", "shrugs"]) { return .raises }
        if matches(tokens, name, anyOf: ["extension", "extensions"]) { return .extensions }
        if matches(tokens, name, anyOf: ["kickback", "kickbacks", "kick", "kicks"]) { return .kicks }
        if matches(tokens, name, anyOf: ["carry", "carries", "farmer"]) { return .carries }
        if matches(tokens, name, anyOf: ["row", "rows"]) { return .rows }
        if matches(tokens, name, anyOf: ["press", "presses", "bench", "overhead", "ohp", "pushup", "push-up", "dip", "dips"]) {
            return .presses
        }
        return .other
    }

    static func buildTree(
        from exercises: [WgerExerciseInfo],
        frequencyByName: [String: Int] = [:],
        recentKeys: Set<String> = []
    ) -> Tree {
        let deduped = ExerciseCatalogLogic.deduplicated(exercises)
        var buckets: [Family: [String: [WgerExerciseInfo]]] = [:]

        for exercise in deduped {
            let family = classify(exercise)
            let key = variationKey(for: exercise, family: family)
            buckets[family, default: [:]][key, default: []].append(exercise)
        }

        var families: [(Family, [Variation])] = []
        for family in Family.browseOrder {
            guard let byKey = buckets[family], !byKey.isEmpty else { continue }
            let variations = byKey.map { key, items in
                let sortedItems = ExerciseCatalogLogic.smartSorted(
                    items,
                    frequencyByName: frequencyByName,
                    recentKeys: recentKeys
                )
                let title = preferredTitle(for: sortedItems) ?? key.capitalized
                return Variation(key: key, title: title, exercises: sortedItems)
            }
            .sorted { lhs, rhs in
                let l = variationRank(lhs, frequencyByName: frequencyByName, recentKeys: recentKeys)
                let r = variationRank(rhs, frequencyByName: frequencyByName, recentKeys: recentKeys)
                if l != r { return l > r }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            families.append((family, variations))
        }
        return Tree(families: families)
    }

    private static func preferredTitle(for exercises: [WgerExerciseInfo]) -> String? {
        // Prefer a short, clear staple name over a long wger translation.
        exercises.min(by: { lhs, rhs in
            if lhs.displayName.count != rhs.displayName.count {
                return lhs.displayName.count < rhs.displayName.count
            }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        })?.displayName
    }

    private static func variationRank(
        _ variation: Variation,
        frequencyByName: [String: Int],
        recentKeys: Set<String>
    ) -> Int {
        variation.exercises.map { exercise in
            let key = ExerciseCatalogLogic.normalizedNameKey(exercise.displayName)
            var score = ExerciseCatalogLogic.qualityScore(exercise)
            score += min(frequencyByName[key, default: 0], 40) * 3
            if recentKeys.contains(key) { score += 50 }
            if exercise.isLocalCatalogEntry && exercise.id <= -1_000_000 { score += 80 }
            return score
        }.max() ?? 0
    }

    /// Variation key keeps equipment + modifiers, drops only the family word
    /// so “Barbell Curl” and “Dumbbell Hammer Curl” stay distinct types.
    static func variationKey(for exercise: WgerExerciseInfo, family: Family) -> String {
        var text = fold(exercise.displayName)
        text = text.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)

        let noise: Set<String> = ["the", "with", "using", "a", "an", "and", "or"]
        let familyWords = familyTokenSet(family)
        var words = text
            .split(separator: " ")
            .map(String.init)
            .filter { word in
                word.count > 1
                    && !noise.contains(word)
                    && !familyWords.contains(word)
            }

        // Prefer catalog equipment when the name omitted it.
        if let equipmentName = exercise.equipment.first.map({ fold($0.name) }),
           !equipmentName.isEmpty,
           !words.contains(where: { $0 == equipmentName || equipmentName.contains($0) })
        {
            words.insert(equipmentName, at: 0)
        }

        let joined = words.joined(separator: " ")
        return joined.isEmpty ? fold(exercise.displayName) : joined
    }

    // MARK: - Helpers

    private static func fold(_ value: String) -> String {
        value
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func matches(_ tokens: Set<String>, _ name: String, anyOf needles: [String]) -> Bool {
        for needle in needles {
            if needle.contains(" ") {
                if name.contains(needle) { return true }
            } else if tokens.contains(needle) {
                return true
            }
        }
        return false
    }

    private static func familyTokenSet(_ family: Family) -> Set<String> {
        switch family {
        case .curls: ["curl", "curls"]
        case .presses: ["press", "presses"]
        case .rows: ["row", "rows"]
        case .pulldowns: ["pulldown", "pulldowns", "lat"]
        case .pullups: ["pullup", "pullups", "chinup", "chinups"]
        case .squats: ["squat", "squats"]
        case .deadlifts: ["deadlift", "deadlifts"]
        case .lunges: ["lunge", "lunges"]
        case .flyes: ["fly", "flye", "flyes", "flies"]
        case .raises: ["raise", "raises"]
        case .extensions: ["extension", "extensions"]
        case .pushdowns: ["pushdown", "pushdowns"]
        case .kicks: ["kick", "kicks", "kickback", "kickbacks"]
        case .carries: ["carry", "carries"]
        case .other: []
        }
    }
}
