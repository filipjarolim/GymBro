import Foundation

enum ExerciseNameGrouping {
    struct Bucket: Identifiable {
        var key: String
        var exercises: [WgerExerciseInfo]

        var id: String { key }

        var title: String {
            exercises.min { $0.displayName.count < $1.displayName.count }?.displayName ?? key
        }
    }

    static func buckets(from exercises: [WgerExerciseInfo]) -> [Bucket] {
        var order: [String] = []
        var grouped: [String: [WgerExerciseInfo]] = [:]
        for exercise in exercises {
            let key = core(of: exercise.displayName)
            if grouped[key] == nil {
                order.append(key)
            }
            grouped[key, default: []].append(exercise)
        }
        return order.compactMap { key in
            guard let items = grouped[key], !items.isEmpty else { return nil }
            return Bucket(key: key, exercises: items)
        }
    }

    /// Drops equipment words and parentheticals so "Barbell bench press" and
    /// "Dumbbell bench press" land together, while incline and close-grip stay apart.
    static func core(of name: String) -> String {
        var text = name.lowercased()
        text = text.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
        let phrases = [
            ("pull down", "pulldown"),
            ("push down", "pushdown"),
            ("pull-down", "pulldown"),
            ("push-down", "pushdown"),
        ]
        for (from, to) in phrases {
            text = text.replacingOccurrences(of: from, with: to)
        }

        let equipment: Set<String> = [
            "barbell", "dumbbell", "dumbell", "db", "cable", "machine", "smith",
            "ez", "bar", "the", "with", "using",
        ]
        let words = text
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { word in
                word.count > 1 && !equipment.contains(word)
            }
        let joined = words.joined(separator: " ")
        return joined.isEmpty ? name.lowercased() : joined
    }
}
