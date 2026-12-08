import Foundation

enum WorkoutEquipment: Sendable {
    case barbell
    case dumbbell
    case bodyweight
    case machine
}

struct WorkoutLift: Sendable, Identifiable {
    var id: String
    var name: String
    var equipment: WorkoutEquipment
    var aliases: [String]
}

/// Turns a model's workout guess into sets that can be logged. Names, kilograms, and set counts come from the sentence when the model swaps them.
enum WorkoutGrounding {
    static let maxSets = 12
    static let maxReps = 50
    static let maxKg = 500.0

    static let all: [WorkoutLift] = [
        lift("bench-press", "Bench Press", .barbell, ["bench press", "bench", "barbell bench", "flat bench", "benchpress", "tlak na lavici", "benč"]),
        lift("incline-bench", "Incline Bench Press", .barbell, ["incline bench press", "incline bench", "incline press", "šikmá lavice", "sikma lavice"]),
        lift("dumbbell-bench", "Dumbbell Bench Press", .dumbbell, ["dumbbell bench press", "dumbbell bench", "db bench", "jednoruční tlak", "jednorucni tlak"]),
        lift("incline-dumbbell", "Incline Dumbbell Press", .dumbbell, ["incline dumbbell press", "incline db press"]),
        lift("overhead-press", "Overhead Press", .barbell, ["overhead press", "ohp", "military press", "shoulder press", "tlak nad hlavu"]),
        lift("squat", "Back Squat", .barbell, ["back squat", "squat", "barbell squat", "dřep", "drep", "dřepy", "drepy"]),
        lift("front-squat", "Front Squat", .barbell, ["front squat", "přední dřep", "predni drep"]),
        lift("goblet-squat", "Goblet Squat", .dumbbell, ["goblet squat", "goblet"]),
        lift("deadlift", "Deadlift", .barbell, ["deadlift", "conventional deadlift", "mrtvý tah", "mrtvy tah"]),
        lift("romanian-deadlift", "Romanian Deadlift", .barbell, ["romanian deadlift", "rdl", "rumunský mrtvý tah", "rumunsky mrtvy tah"]),
        lift("barbell-row", "Barbell Row", .barbell, ["barbell row", "bent over row", "bent-over row", "přítah v předklonu", "pritah v predklonu"]),
        lift("dumbbell-row", "Dumbbell Row", .dumbbell, ["dumbbell row", "db row", "jednoruční přítah", "jednorucni pritah"]),
        lift("pull-up", "Pull-Up", .bodyweight, ["pull-up", "pull up", "pullup", "pull-ups", "pull ups", "shyb", "shyby"]),
        lift("chin-up", "Chin-Up", .bodyweight, ["chin-up", "chin up", "chinup", "shyby podhmatem"]),
        lift("dip", "Dip", .bodyweight, ["dip", "dips", "dipy"]),
        lift("push-up", "Push-Up", .bodyweight, ["push-up", "push up", "pushup", "push-ups", "push ups", "klik", "kliky"]),
        lift("lat-pulldown", "Lat Pulldown", .machine, ["lat pulldown", "lat pull-down", "pulldown", "stahování kladky", "stahovani kladky"]),
        lift("seated-row", "Seated Row", .machine, ["seated row", "seated cable row", "přítah vsedě", "pritah vsede"]),
        lift("leg-press", "Leg Press", .machine, ["leg press", "legpress", "lis na nohy"]),
        lift("lunge", "Lunge", .dumbbell, ["lunge", "lunges", "výpad", "vypad", "výpady", "vypady"]),
        lift("hip-thrust", "Hip Thrust", .barbell, ["hip thrust", "hip-thrust", "hipthrust"]),
        lift("biceps-curl", "Biceps Curl", .dumbbell, ["biceps curl", "barbell curl", "curl", "biceps", "bicepsový zdvih", "bicepsovy zdvih"]),
        lift("hammer-curl", "Hammer Curl", .dumbbell, ["hammer curl", "kladivo"]),
        lift("lateral-raise", "Lateral Raise", .dumbbell, ["lateral raise", "lateral raises", "upažování", "upazovani"]),
        lift("leg-curl", "Leg Curl", .machine, ["leg curl", "lying leg curl", "zakopávání", "zakopavani"]),
        lift("leg-extension", "Leg Extension", .machine, ["leg extension", "předkopávání", "predkopavani"]),
        lift("calf-raise", "Calf Raise", .machine, ["calf raise", "calf raises", "lýtka", "lytka"]),
        lift("face-pull", "Face Pull", .machine, ["face pull", "facepull"]),
        lift("plank", "Plank", .bodyweight, ["plank", "planky", "prkno"]),
        lift("triceps-pushdown", "Triceps Pushdown", .machine, ["triceps pushdown", "pushdown", "stahování tricepsu", "stahovani tricepsu"]),
        lift("skull-crusher", "Skull Crusher", .barbell, ["skull crusher", "skullcrushers", "francouzský tlak", "francouzsky tlak"]),
    ]

    static func lift(id: String) -> WorkoutLift? {
        byID[id]
    }

    /// Longest alias wins. Two different lifts in one phrase match nothing.
    static func match(_ raw: String) -> WorkoutLift? {
        let key = loose(fold(displayName(raw)))
        guard key.count >= 2 else { return nil }
        if isCombined(key) { return nil }
        let hits = index.filter { alias in
            alias.folded.count >= 3 && containsPhrase(key, alias.folded)
        }
        guard let best = hits.first else { return nil }
        let outsiders = hits.filter { $0.lift.id != best.lift.id }
        if outsiders.isEmpty { return best.lift }
        let covered = outsiders.allSatisfy { best.folded.contains($0.folded) }
        return covered ? best.lift : nil
    }

    static func expand(_ move: SmartWorkoutMove) -> [SmartWorkoutMove] {
        let parts = split(move.name)
        guard parts.count > 1 else { return [move] }
        return parts.map { part in
            SmartWorkoutMove(name: part, weightKg: move.weightKg, reps: move.reps, sets: move.sets)
        }
    }

    static func resolve(_ move: SmartWorkoutMove) -> SmartWorkoutMove {
        let original = move.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsed = prescription(in: original)
        let cleaned = displayName(original)
        let known = match(cleaned)
        let name = known?.name ?? (cleaned.isEmpty ? original : cleaned)
        let sets = clampCount(parsed.sets ?? legal(move.sets, max: maxSets) ?? 3, max: maxSets)
        var reps = clampCount(parsed.reps ?? legal(move.reps, max: maxReps) ?? 8, max: maxReps)
        let weighted = fold(original).contains("weighted")
            || fold(original).contains("s vahou")
            || fold(original).contains("se zatezi")
        let stripped = loose(fold(cleaned)) != loose(fold(original))
        let canonical = loose(fold(known?.name ?? ""))
        let alreadyNamed = !canonical.isEmpty && loose(fold(original)) == canonical
        let weight: Double
        if let stated = parsed.kilograms {
            weight = clampKg(stated)
        } else if known?.equipment == .bodyweight, !weighted, !alreadyNamed, parsed.bodyweight || stripped || move.weightKg >= 40 {
            weight = 0
            if parsed.reps == nil, let bare = parsed.bare {
                reps = clampCount(Int(bare.rounded()), max: maxReps)
            }
        } else if parsed.bodyweight {
            weight = 0
        } else if let bare = parsed.bare {
            weight = clampKg(bare)
        } else {
            weight = clampKg(finite(move.weightKg))
        }
        return SmartWorkoutMove(name: name, weightKg: weight, reps: reps, sets: sets)
    }

    static func ground(_ moves: [SmartWorkoutMove]) -> [SmartWorkoutMove] {
        moves
            .flatMap(expand)
            .map(resolve)
            .filter { $0.name.count >= 2 }
    }

    static func displayName(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let patterns = [
            #"\d+\s*[x×]\s*\d+"#,
            #"\d+(?:[.,]\d+)?\s*(?:kg|kgs|kilo|kila|lb|lbs|pounds|pound)\b"#,
            #"\d+\s*(?:sets|set|reps|rep|sérií|série|serii|serie)\b"#,
            #"\b(?:po|of)\s+\d+\b"#,
            #"\b(?:bodyweight|weighted|bw)\b"#,
        ]
        for pattern in patterns {
            while let range = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) {
                text.removeSubrange(range)
            }
        }
        while let range = text.range(of: #"\b\d+(?:[.,]\d+)?\b"#, options: .regularExpression) {
            text.removeSubrange(range)
        }
        return text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static let byID: [String: WorkoutLift] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private static let index: [(lift: WorkoutLift, folded: String)] = {
        all.flatMap { lift in
            lift.aliases.map { (lift, loose(fold($0))) }
        }
        .sorted { $0.folded.count > $1.folded.count }
    }()

    private struct Prescription {
        var sets: Int?
        var reps: Int?
        var kilograms: Double?
        /// A number with no unit, such as the 80 in "bench 80". Not used as added weight for a bodyweight exercise.
        var bare: Double?
        var bodyweight = false
    }

    private static func prescription(in raw: String) -> Prescription {
        var text = fold(raw)
        var parsed = Prescription()
        if text.contains("bodyweight") || text.contains("vlastni vah") || text.contains(" bw") {
            parsed.bodyweight = true
        }
        if let found = text.firstMatch(of: /(\d+)\s*[x×]\s*(\d+)/) {
            parsed.sets = Int(found.1)
            parsed.reps = Int(found.2)
            text.removeSubrange(found.range)
        }
        if let found = text.firstMatch(of: /(\d+(?:[.,]\d+)?)\s*(kg|kgs|kilo|kila|lb|lbs|pounds|pound)\b/) {
            parsed.kilograms = kilograms(String(found.1), unit: String(found.2))
            text.removeSubrange(found.range)
        }
        if parsed.sets == nil, let found = text.firstMatch(of: /(\d+)\s*(sets|set|serii|serie)\b/) {
            parsed.sets = Int(found.1)
            text.removeSubrange(found.range)
        }
        if parsed.reps == nil, let found = text.firstMatch(of: /(\d+)\s*(reps|rep)\b/) {
            parsed.reps = Int(found.1)
            text.removeSubrange(found.range)
        }
        if parsed.reps == nil, let found = text.firstMatch(of: /\bpo\s+(\d+)/) {
            parsed.reps = Int(found.1)
            text.removeSubrange(found.range)
        }
        if parsed.reps == nil, parsed.sets != nil, let found = text.firstMatch(of: /\bof\s+(\d+)/) {
            parsed.reps = Int(found.1)
        }
        let bare = text.matches(of: /\b(\d+(?:[.,]\d+)?)\b/).compactMap {
            Double(String($0.1).replacingOccurrences(of: ",", with: "."))
        }
        parsed.bare = bare.filter { $0 >= 15 }.max()
        return parsed
    }

    private static func kilograms(_ number: String, unit: String) -> Double? {
        guard let value = Double(number.replacingOccurrences(of: ",", with: ".")), value > 0 else { return nil }
        if unit.hasPrefix("l") || unit.hasPrefix("p") {
            return (value * 0.45359237 * 10).rounded() / 10
        }
        return value
    }

    private static func lift(
        _ id: String,
        _ name: String,
        _ equipment: WorkoutEquipment,
        _ aliases: [String]
    ) -> WorkoutLift {
        WorkoutLift(id: id, name: name, equipment: equipment, aliases: [name] + aliases)
    }

    private static func legal(_ value: Int, max limit: Int) -> Int? {
        guard value >= 1, value <= limit else { return nil }
        return value
    }

    private static func clampCount(_ value: Int, max limit: Int) -> Int {
        min(max(value, 1), limit)
    }

    private static func clampKg(_ value: Double) -> Double {
        guard value.isFinite, value > 0 else { return 0 }
        return min(value, maxKg)
    }

    private static func finite(_ value: Double) -> Double {
        value.isFinite ? value : 0
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ"))
            .lowercased()
    }

    private static func loose(_ text: String) -> String {
        text.split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
    }

    private static func containsPhrase(_ haystack: String, _ needle: String) -> Bool {
        if haystack == needle { return true }
        return " \(haystack) ".contains(" \(needle) ")
    }

    private static func isCombined(_ key: String) -> Bool {
        key.contains(" and ") || key.contains(" then ") || key.contains(" a ") || key.contains(" & ") || key.contains(" + ")
    }

    private static func split(_ raw: String) -> [String] {
        let source = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else { return [] }
        let folded = fold(source)
        guard folded.count == source.count else { return [source] }
        let separators = [" and ", " then ", " a ", ",", " & ", " + ", "+"]
        for separator in separators {
            guard let range = firstSeparator(in: folded, separator: separator) else { continue }
            let start = source.index(source.startIndex, offsetBy: folded.distance(from: folded.startIndex, to: range.lowerBound))
            let end = source.index(start, offsetBy: separator.count)
            let left = source[..<start].trimmingCharacters(in: .whitespacesAndNewlines)
            let right = source[end...].trimmingCharacters(in: .whitespacesAndNewlines)
            let parts = (split(String(left)) + split(String(right))).filter { $0.count >= 2 }
            return parts.count > 1 ? parts : [source]
        }
        return [source]
    }

    private static func firstSeparator(in folded: String, separator: String) -> Range<String.Index>? {
        var search = folded.startIndex
        while let range = folded.range(of: separator, range: search..<folded.endIndex) {
            if separator == ",", isDecimalComma(folded, at: range.lowerBound) {
                search = range.upperBound
                continue
            }
            return range
        }
        return nil
    }

    private static func isDecimalComma(_ text: String, at index: String.Index) -> Bool {
        guard index > text.startIndex else { return false }
        let before = text.index(before: index)
        guard text[before].isNumber else { return false }
        let after = text.index(after: index)
        guard after < text.endIndex else { return false }
        return text[after].isNumber
    }
}
