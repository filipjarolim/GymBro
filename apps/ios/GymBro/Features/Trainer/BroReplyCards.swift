import SwiftUI

struct BroReplyCards: View {
    let blocks: [TrainerChatBlock]
    var actionsEnabled: Bool = true
    var onStartWorkout: ((TrainerChatBlock) -> Void)?
    var onLogFood: ((TrainerChatBlock) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            ForEach(blocks) { block in
                BroReplyCard(
                    block: block,
                    actionsEnabled: actionsEnabled,
                    onStartWorkout: onStartWorkout,
                    onLogFood: onLogFood
                )
            }
        }
    }
}

private struct BroReplyCard: View {
    let block: TrainerChatBlock
    var actionsEnabled: Bool = true
    var onStartWorkout: ((TrainerChatBlock) -> Void)?
    var onLogFood: ((TrainerChatBlock) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            HStack(spacing: GymBroSpacing.xs) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.gymBroAccent)
                Text(block.title.isEmpty ? fallbackTitle : block.title)
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
            }

            switch block.kind {
            case "stats":
                statsBody
            case "steps":
                stepsBody
            default:
                rowsBody
            }

            if let action {
                Button(action: action.run) {
                    Label(action.title, systemImage: action.symbol)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, GymBroSpacing.md)
                        .padding(.vertical, GymBroSpacing.sm)
                        .background(.gymBroAccentFill, in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .disabled(!actionsEnabled)
                .opacity(actionsEnabled ? 1 : 0.45)
            }
        }
        .padding(GymBroSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var icon: String {
        switch block.kind {
        case "workout": "dumbbell.fill"
        case "exercise": "figure.strengthtraining.traditional"
        case "food": "fork.knife"
        case "table": "tablecells"
        case "stats": "chart.bar.fill"
        case "steps": "list.number"
        default: "text.alignleft"
        }
    }

    private var action: (title: String, symbol: String, run: () -> Void)? {
        guard actionsEnabled else { return nil }
        if block.kind == "workout", BroCardActions.workoutPreset(from: block) != nil, let onStartWorkout {
            return (L10n.text("Start workout"), "play.fill", { onStartWorkout(block) })
        }
        if block.kind == "food", !BroCardActions.foodEntries(from: block).isEmpty, let onLogFood {
            return (L10n.text("Log foods"), "plus", { onLogFood(block) })
        }
        return nil
    }

    private var fallbackTitle: String {
        switch block.kind {
        case "workout": L10n.text("Workout")
        case "exercise": L10n.text("How to do it")
        case "food": L10n.text("Meal")
        case "table": L10n.text("Compare")
        case "stats": L10n.text("This week")
        case "steps": L10n.text("Steps")
        default: L10n.text("Notes")
        }
    }

    private var rowsBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(block.rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    Divider()
                }
                HStack(alignment: .firstTextBaseline, spacing: GymBroSpacing.sm) {
                    Text(row.label)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(row.value)
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                }
                .padding(.vertical, 8)
                if !row.note.isEmpty {
                    Text(row.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 6)
                }
            }
        }
    }

    private var stepsBody: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            ForEach(Array(block.rows.enumerated()), id: \.element.id) { index, row in
                HStack(alignment: .firstTextBaseline, spacing: GymBroSpacing.sm) {
                    Text("\(index + 1)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.gymBroAccent)
                        .frame(width: 18, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.label)
                            .font(.subheadline.weight(.semibold))
                        if !row.value.isEmpty {
                            Text(row.value)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var statsBody: some View {
        let rows: [TrainerChatFact] = block.rows
        let peak = rows.map { BroReplyMeasure.number(in: $0.value) ?? 0 }.max() ?? 0
        return VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            ForEach(rows, id: \.id) { row in
                BroReplyStatRow(row: row, peak: peak)
            }
        }
    }
}

private struct BroReplyStatRow: View {
    let row: TrainerChatFact
    let peak: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(row.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(row.value)
                    .font(.headline.monospacedDigit())
            }
            if peak > 0, let amount = BroReplyMeasure.number(in: row.value) {
                Capsule()
                    .fill(.gymBroAccent(opacity: 0.85))
                    .frame(width: barWidth(for: amount), height: 6)
            }
            if !row.note.isEmpty {
                Text(row.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func barWidth(for amount: Double) -> CGFloat {
        CGFloat(max(8.0, 180.0 * amount / peak))
    }
}

enum BroCardActions {
    static func workoutPreset(from block: TrainerChatBlock) -> WorkoutPreset? {
        guard block.kind == "workout" else { return nil }
        let exercises = block.rows.compactMap { row -> WorkoutPresetExercise? in
            let cleaned = row.label.trimmingCharacters(in: .whitespacesAndNewlines)
            guard cleaned.count >= 2 else { return nil }
            let match = catalogMatch(for: cleaned)
            let name = match?.name ?? cleaned
            let parsed = setsAndReps(in: row.value)
            var note = row.note.trimmingCharacters(in: .whitespacesAndNewlines)
            if let sets = parsed.sets, let reps = parsed.reps {
                let plan = "\(sets)×\(reps)"
                note = note.isEmpty ? plan : "\(plan) · \(note)"
            }
            return WorkoutPresetExercise(
                name: name,
                muscleGroupRawValues: (match?.muscles ?? []).map(\.rawValue),
                targetReps: parsed.reps,
                note: note.isEmpty ? nil : note
            )
        }
        guard !exercises.isEmpty else { return nil }
        let title = block.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return WorkoutPreset(name: title.isEmpty ? L10n.text("Bro session") : title, exercises: exercises)
    }

    static func foodEntries(from block: TrainerChatBlock, now: Date = .now) -> [FoodLogEntry] {
        guard block.kind == "food" else { return [] }
        let meal = mealSlot(for: now)
        return block.rows.compactMap { row in
            guard let staple = FoodStaples.match(row.label) else { return nil }
            let grams = portionGrams(value: row.value, staple: staple)
            guard grams > 0 else { return nil }
            let scaled = staple.per100.scaled(toGrams: grams)
            return FoodLogEntry(
                productCode: "staple:\(staple.id)",
                name: staple.name,
                grams: grams,
                meal: meal,
                calories: scaled.calories,
                proteinG: scaled.protein,
                carbsG: scaled.carbs,
                fatG: scaled.fat,
                fiberG: scaled.fiber
            )
        }
    }

    static func setsAndReps(in text: String) -> (sets: Int?, reps: Int?) {
        let pattern = #"(\d+)\s*[x×]\s*(\d+)"#
        guard let match = text.range(of: pattern, options: .regularExpression) else {
            return (nil, nil)
        }
        let chunk = String(text[match])
        let numbers = chunk.split { !$0.isNumber }.compactMap { Int($0) }
        guard numbers.count >= 2 else { return (nil, nil) }
        let sets = min(max(numbers[0], 1), 12)
        let reps = min(max(numbers[1], 1), 50)
        return (sets, reps)
    }

    private static func portionGrams(value: String, staple: FoodStaple) -> Double {
        if let measured = measuredGrams(in: value) {
            return measured
        }
        if let piece = staple.pieceGrams, let count = leadingCount(in: value), (1...12).contains(count) {
            return Double(count) * piece
        }
        return staple.typicalGrams
    }

    private static func measuredGrams(in text: String) -> Double? {
        let pattern = #"(\d+(?:[.,]\d+)?)\s*(kg|g|ml)\b"#
        guard let match = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else {
            return nil
        }
        let chunk = String(text[match]).lowercased()
        let number = chunk.prefix { $0.isNumber || $0 == "." || $0 == "," }
        guard let amount = Double(number.replacingOccurrences(of: ",", with: ".")) else { return nil }
        if chunk.contains("kg") { return amount * 1000 }
        return amount
    }

    private static func leadingCount(in text: String) -> Int? {
        let digits = text.drop { !$0.isNumber }.prefix { $0.isNumber }
        return Int(digits)
    }

    private static func mealSlot(for date: Date) -> MealSlot {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case ..<10: return .breakfast
        case 10..<15: return .lunch
        case 15..<21: return .dinner
        default: return .snack
        }
    }

    private static func catalogMatch(for name: String) -> ExerciseCatalogCurated.Entry? {
        let query = fold(name)
        guard query.count >= 2 else { return nil }
        let staples = ExerciseCatalogCurated.staples
        if let exact = staples.first(where: { fold($0.name) == query }) {
            return exact
        }
        let contained = staples.filter { query.contains(fold($0.name)) }
        if let best = contained.max(by: { fold($0.name).count < fold($1.name).count }) {
            return best
        }
        let broader = staples.filter { fold($0.name).contains(query) }
        return broader.min(by: { fold($0.name).count < fold($1.name).count })
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum BroReplyMeasure {
    static func number(in text: String) -> Double? {
        var digits = ""
        var sawSeparator = false
        for character in text {
            if character.isNumber {
                digits.append(character)
            } else if (character == "." || character == ",") && !digits.isEmpty && !sawSeparator {
                digits.append(".")
                sawSeparator = true
            } else if !digits.isEmpty {
                break
            }
        }
        return Double(digits)
    }
}
