import SwiftUI

struct FoodDiaryBoard: View {
    var totals: FoodDayTotals
    var proteinEaten: Double
    var calorieGoal: Double?
    var proteinTarget: Double?

    private var budget: FoodMacroBudget {
        FoodMacroBudget.make(calorieGoal: calorieGoal, proteinTarget: proteinTarget)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            calorieHeader

            if budget.protein != nil || budget.carbs != nil {
                VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
                    if let goal = budget.protein {
                        bar(title: L10n.text("Protein"), eaten: proteinEaten, goal: goal)
                    }
                    if let goal = budget.carbs {
                        bar(title: L10n.text("Carbs"), eaten: totals.carbs, goal: goal)
                    }
                    if let goal = budget.fat {
                        bar(title: L10n.text("Fat"), eaten: totals.fat, goal: goal)
                    }
                }
                Text(L10n.text("Protein uses your target. Carbs and fat split the rest of the calorie goal."))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text(RecipeFormatting.macroLine(FoodNutrients(
                    calories: totals.calories,
                    protein: totals.protein,
                    carbs: totals.carbs,
                    fat: totals.fat
                )))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                if let target = proteinTarget {
                    Text(L10n.text("Protein \(Int(proteinEaten.rounded())) / \(Int(target.rounded())) g (food + stack)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if totals.fiber >= 1 {
                Text(L10n.text("Fiber \(format(totals.fiber)) g"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var calorieHeader: some View {
        let amount = HStack(alignment: .firstTextBaseline, spacing: GymBroSpacing.xs) {
            Text(format(totals.calories))
                .font(.largeTitle.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text("kcal")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: GymBroSpacing.sm) {
                amount
                Spacer(minLength: GymBroSpacing.sm)
                remainingText
            }
            VStack(alignment: .leading, spacing: GymBroSpacing.xxs) {
                amount
                remainingText
            }
        }
    }

    @ViewBuilder
    private var remainingText: some View {
        if let goal = budget.calories {
            Text(remainingLabel(eaten: totals.calories, goal: goal))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(totals.calories > goal ? .orange : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private func bar(title: String, eaten: Double, goal: Double) -> some View {
        let progress = goal > 0 ? eaten / goal : 0
        let numbers = "\(format(eaten)) / \(format(goal)) g"
        return VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: GymBroSpacing.sm) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Spacer(minLength: GymBroSpacing.sm)
                    Text(numbers)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text(numbers)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            ProgressView(value: min(max(progress, 0), 1))
                .tint(progress > 1 ? AnyShapeStyle(.orange) : AnyShapeStyle(.gymBroAccent))
        }
        .accessibilityElement(children: .combine)
    }

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)).locale(AppLanguageController.resolvedLocale))
    }

    private func remainingLabel(eaten: Double, goal: Double) -> String {
        let delta = goal - eaten
        if delta >= 0 {
            return L10n.text("\(format(delta)) kcal left")
        }
        return L10n.text("\(format(-delta)) kcal over")
    }
}

struct FoodQuickRepeatRow: View {
    var entries: [FoodLogEntry]
    var onRepeat: (FoodLogEntry) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.xs) {
            Text(L10n.text("Again"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: GymBroSpacing.xs) {
                    ForEach(entries) { entry in
                        Button {
                            onRepeat(entry)
                        } label: {
                            Text("\(entry.name) · \(Int(entry.grams.rounded())) g")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.gymBroAccent(opacity: 0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.text("Log \(entry.name) again"))
                    }
                }
            }
        }
    }
}

struct FoodIdeasSection: View {
    @Environment(FoodDiaryStore.self) private var store
    @Environment(WorkoutStore.self) private var workouts

    @Binding var ideas: [SuggestedFood]
    @Binding var note: String
    @Binding var working: Bool
    var proteinEaten: Double
    var proteinTarget: Double?

    @State private var generation = 0

    var body: some View {
        Section {
            if working {
                ProgressView(L10n.text("Thinking on this iPhone…"))
            } else if ideas.isEmpty {
                Button {
                    Task { await load() }
                } label: {
                    Label(L10n.text("What fits what's left"), systemImage: "sparkles")
                }
            } else {
                ForEach(ideas) { idea in
                    Button {
                        workouts.logSmartFood([idea.logItem], into: store)
                    } label: {
                        HStack(alignment: .center, spacing: GymBroSpacing.md) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(idea.name)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.85)
                                Text(detail(idea))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                if !idea.why.isEmpty {
                                    Text(idea.why)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.gymBroAccent)
                        }
                        .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.text("Log \(idea.name)"))
                }
                Button(L10n.text("Another idea")) {
                    Task { await load() }
                }
            }
        } header: {
            Text(L10n.text("Fits what's left"))
        } footer: {
            Text(footer)
        }
    }

    private var footer: String {
        if !note.isEmpty { return note }
        if GymBroIntelligence.isAvailable {
            return L10n.text("\(GymBroIntelligence.modelName) suggests the meal. Foods it knows use the local table, so those macros are measured, not guessed.")
        }
        return L10n.text("The local food table can still fill what's left while Apple Intelligence is off.")
    }

    private func detail(_ idea: SuggestedFood) -> String {
        let kcal = Int((idea.nutrients.calories ?? 0).rounded())
        let protein = Int((idea.nutrients.protein ?? 0).rounded())
        let carbs = Int((idea.nutrients.carbs ?? 0).rounded())
        let fat = Int((idea.nutrients.fat ?? 0).rounded())
        return "\(Int(idea.grams.rounded())) g · \(kcal) kcal · P \(protein) · C \(carbs) · F \(fat)"
    }

    private func load() async {
        generation += 1
        let token = generation
        working = true
        let stamp = store.todayEntries.count
        let totals = store.todayTotals
        let budget = FoodMacroBudget.make(calorieGoal: store.calorieGoal, proteinTarget: proteinTarget)
        let eaten = store.todayEntries.prefix(8).map { "\($0.name) \(Int($0.grams.rounded())) g" }.joined(separator: ", ")
        let plan = await GymBroIntelligence.mealIdeas(
            remainingCalories: budget.calories.map { $0 - totals.calories },
            remainingProtein: budget.protein.map { $0 - proteinEaten },
            eaten: eaten,
            meal: MealSlot.suggested().rawValue
        )
        guard token == generation else { return }
        guard store.todayEntries.count == stamp else {
            working = false
            ideas = []
            note = ""
            return
        }
        ideas = plan.foods
        note = plan.note
        working = false
        GymBroHaptics.selection()
    }
}
