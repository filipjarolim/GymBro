import Foundation

enum ExerciseCatalogLogic {
    static let descriptionCharacterLimit = 320

    /// wger language IDs — always fall back to English (2).
    static func preferredWgerLanguageIDs(preference: AppLanguage = AppLanguageController.preference) -> [Int] {
        switch preference {
        case .cs: [9, 2]
        case .en, .system: [2]
        }
    }

    static func normalizedNameKey(_ name: String) -> String {
        name
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func pickTranslation(
        from translations: [WgerExerciseInfo.Translation],
        languageIDs: [Int]
    ) -> WgerExerciseInfo.Translation? {
        for languageID in languageIDs {
            if let match = translations.first(where: { $0.language == languageID && !$0.name.isEmpty }) {
                return match
            }
        }
        if let latin = translations.first(where: { $0.language == 2 && !$0.name.isEmpty }) {
            return latin
        }
        if let latin = translations.first(where: { !$0.name.isEmpty && $0.name.isLikelyLatinCatalogName }) {
            return latin
        }
        return translations.first(where: { !$0.name.isEmpty && $0.name.isLikelyLatinCatalogName })
    }

    static func trimmedDescription(_ html: String?) -> String {
        guard let html, !html.isEmpty else { return "" }
        let plain = html.strippingBasicHTML
        guard plain.count > descriptionCharacterLimit else { return plain }
        let index = plain.index(plain.startIndex, offsetBy: descriptionCharacterLimit)
        return String(plain[..<index]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    static func qualityScore(_ exercise: WgerExerciseInfo) -> Int {
        var score = 0
        if exercise.thumbnailURL != nil { score += 12 }
        if !exercise.muscles.isEmpty { score += 10 }
        if !exercise.musclesSecondary.isEmpty { score += 3 }
        if !exercise.translations.isEmpty { score += 2 }
        score -= min(exercise.displayName.count / 24, 6)
        return score
    }

    static func deduplicated(_ exercises: [WgerExerciseInfo], limit: Int? = nil) -> [WgerExerciseInfo] {
        var bestByKey: [String: WgerExerciseInfo] = [:]
        var bestScore: [String: Int] = [:]

        var seenUUID = Set<String>()
        for exercise in exercises {
            if !exercise.uuid.isEmpty, !seenUUID.insert(exercise.uuid).inserted { continue }
            let key = normalizedNameKey(exercise.displayName)
            guard !key.isEmpty else { continue }
            let score = qualityScore(exercise)
            if let existing = bestScore[key], existing >= score { continue }
            bestByKey[key] = exercise
            bestScore[key] = score
        }

        let sorted = bestByKey.values.sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
        if let limit {
            return Array(sorted.prefix(limit))
        }
        return sorted
    }

    static func rankSearchResults(
        query: String,
        exercises: [WgerExerciseInfo],
        limit: Int,
        frequencyByName: [String: Int] = [:],
        recentKeys: Set<String> = []
    ) -> [WgerExerciseInfo] {
        let forms = matchForms(for: query)
        guard !forms.isEmpty else { return [] }

        var ranked: [(score: Int, exercise: WgerExerciseInfo)] = []
        for exercise in exercises {
            let nameSets = exercise.translations
                .map { tokens(fold($0.name)) }
                .filter { !$0.isEmpty }
            let names = nameSets.isEmpty ? [tokens(fold(exercise.displayName))] : nameSets
            let context = contextTokens(for: exercise)
            guard let matched = bestMatch(forms, names: names, context: context) else { continue }
            let quality = 8 - min(qualityScore(exercise) / 3, 8)
            let key = normalizedNameKey(exercise.displayName)
            let freqBoost = min(frequencyByName[key, default: 0], 24)
            let recentBoost = recentKeys.contains(key) ? 18 : 0
            let customBoost = exercise.isLocalCatalogEntry && exercise.id <= -1_000_000 ? 10 : 0
            ranked.append((matched + quality - freqBoost - recentBoost - customBoost, exercise))
        }

        return deduplicated(
            ranked.sorted {
                if $0.score != $1.score { return $0.score < $1.score }
                return $0.exercise.displayName.localizedCaseInsensitiveCompare($1.exercise.displayName) == .orderedAscending
            }.map(\.exercise),
            limit: limit
        )
    }

    /// Browse / suggested list: customs & frequents first, then quality.
    static func smartSorted(
        _ exercises: [WgerExerciseInfo],
        frequencyByName: [String: Int] = [:],
        recentKeys: Set<String> = []
    ) -> [WgerExerciseInfo] {
        exercises.sorted { lhs, rhs in
            let l = smartRank(lhs, frequencyByName: frequencyByName, recentKeys: recentKeys)
            let r = smartRank(rhs, frequencyByName: frequencyByName, recentKeys: recentKeys)
            if l != r { return l > r }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }
    }

    private static func smartRank(
        _ exercise: WgerExerciseInfo,
        frequencyByName: [String: Int],
        recentKeys: Set<String>
    ) -> Int {
        let key = normalizedNameKey(exercise.displayName)
        var score = qualityScore(exercise)
        score += min(frequencyByName[key, default: 0], 40) * 3
        if recentKeys.contains(key) { score += 50 }
        if exercise.isLocalCatalogEntry && exercise.id <= -1_000_000 { score += 80 }
        return score
    }
}

extension ExerciseCatalogLogic {
    static func fold(_ raw: String) -> String {
        raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
    }

    private static func matchForms(for query: String) -> [[String]] {
        let foldedQuery = fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard foldedQuery.count >= 2 else { return [] }
        let own = tokens(foldedQuery)
        guard !own.isEmpty else { return [] }
        var forms = [own]
        let joined = tokens(foldedQuery.replacingOccurrences(
            of: #"(?<=[a-z0-9])-(?=[a-z0-9])"#,
            with: "",
            options: .regularExpression
        ))
        if joined != own { forms.append(joined) }
        for group in exerciseAliasGroups {
            let foldedGroup = group.map { tokens(fold($0)) }
            guard foldedGroup.contains(own) else { continue }
            for form in foldedGroup where form != own && !forms.contains(form) {
                forms.append(form)
            }
        }
        for words in muscleAliases.values where words.contains(where: { tokens(fold($0)) == own }) {
            for word in words {
                let form = tokens(fold(word))
                if form != own, !forms.contains(form) { forms.append(form) }
            }
        }
        return forms
    }

    private static func bestMatch(_ forms: [[String]], names: [[String]], context: [String]) -> Int? {
        var best: Int?
        for form in forms {
            for name in names {
                if let score = nameCloseness(form: form, nameTokens: name), best == nil || score < best! {
                    best = score
                }
            }
            if form.allSatisfy({ context.contains($0) }), best == nil || 36 < best! {
                best = 36
            }
        }
        return best
    }

    private static func nameCloseness(form: [String], nameTokens: [String]) -> Int? {
        guard !form.isEmpty, !nameTokens.isEmpty else { return nil }
        if nameTokens == form { return 0 }
        if nameTokens.starts(with: form) {
            return 3 + (nameTokens.count - form.count) * 2
        }
        if form.allSatisfy({ token in
            nameTokens.contains(token) || (token.count >= 3 && nameTokens.contains { $0.hasPrefix(token) })
        }) {
            let extra = nameTokens.filter { token in
                !form.contains { candidate in token == candidate || (candidate.count >= 3 && token.hasPrefix(candidate)) }
            }.count
            let prefixes = form.filter { !nameTokens.contains($0) }.count
            return 8 + extra * 2 + prefixes * 4
        }
        if form.count == 1, let token = form.first, token.count >= 4,
           nameTokens.contains(where: { $0.hasPrefix(token) }) {
            return 20
        }
        return nil
    }

    private static func contextTokens(for exercise: WgerExerciseInfo) -> [String] {
        var words = tokens(fold(exercise.category.name))
        words.append(contentsOf: tokens(fold(exercise.muscleSummary)))
        words.append(contentsOf: exercise.equipment.map { tokens(fold($0.name)) }.flatMap { $0 })
        let joined = Set(words)
        for (english, aliases) in muscleAliases where joined.contains(english) || aliases.contains(where: { joined.contains(fold($0)) }) {
            words.append(contentsOf: aliases.flatMap { tokens(fold($0)) })
        }
        return words
    }

    private static func tokens(_ folded: String) -> [String] {
        folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 2 }
    }

    private static let exerciseAliasGroups: [[String]] = [
        ["bench press", "bench", "benč", "tlak na lavici"],
        ["incline dumbbell press", "incline dumbbell bench press", "incline db press"],
        ["incline bench press", "incline barbell bench press"],
        ["dumbbell bench press", "dumbbell press", "db press"],
        ["squat", "dřep"],
        ["deadlift", "mrtvý tah"],
        ["pull up", "pull-up", "shyb", "shyby"],
        ["chin up", "chin-up"],
        ["overhead press", "military press", "tlak nad hlavu"],
        ["romanian deadlift", "rdl", "rumunský mrtvý tah"],
        ["lat pulldown", "pulldown", "stahování kladky"],
        ["biceps curl", "bicep curl", "biceps"],
        ["triceps extension", "triceps"],
        ["triceps pushdown", "tricep pushdown", "pushdown"],
        ["lateral raise", "upažování"],
        ["hip thrust"],
        ["lunge", "výpad"],
        ["plank", "prkno"],
        ["crunch", "sklapovačky"],
        ["dip", "dipy"],
        ["calf raise", "výpony"],
        ["leg press"],
        ["face pull"],
        ["hammer curl", "dumbbell hammer curl"],
    ]

    private static let muscleAliases: [String: [String]] = [
        "chest": ["chest", "pecs", "prsa", "hrudník"],
        "shoulders": ["shoulders", "shoulder", "ramena"],
        "biceps": ["biceps"],
        "triceps": ["triceps"],
        "abs": ["abs", "core", "břicho"],
        "quads": ["quads", "quadriceps"],
        "hamstrings": ["hamstrings"],
        "glutes": ["glutes", "hýždě"],
        "calves": ["calves", "lýtka"],
        "lats": ["lats"],
        "traps": ["traps"],
        "back": ["back", "záda"],
        "legs": ["legs", "nohy"],
    ]
}

private extension String {
    var isLikelyLatinCatalogName: Bool {
        guard !isEmpty else { return false }
        let latin = filter { $0.isLetter || $0.isNumber || $0.isWhitespace || "-()'".contains($0) }
        return Double(latin.count) / Double(count) > 0.85
    }
}
