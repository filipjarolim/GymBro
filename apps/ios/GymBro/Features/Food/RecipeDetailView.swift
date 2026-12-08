import SwiftUI

struct RecipeDetailView: View {
    @Environment(RecipeStore.self) private var library
    @Environment(FoodDiaryStore.self) private var diary
    @Environment(\.dismiss) private var dismiss

    let recipeID: UUID
    @State private var amount = 1.0
    @State private var meal: MealSlot = MealSlot.suggested()
    @State private var didApplyMeal = false
    @State private var draft: Recipe?
    @State private var confirmDelete = false

    private var recipe: Recipe? { library.recipe(id: recipeID) }

    var body: some View {
        Group {
            if let recipe {
                detail(recipe)
            } else {
                ContentUnavailableView("Recipe removed", systemImage: "frying.pan", description: Text("This recipe is no longer on this iPhone."))
            }
        }
        .onChange(of: library.recipes.map(\.id)) { _, ids in
            if !ids.contains(recipeID) { dismiss() }
        }
    }

    private func detail(_ recipe: Recipe) -> some View {
        let portion = recipe.nutrients(servings: amount)
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let url = recipe.coverURL(localFile: { library.imageURL(fileName: $0) }) {
                    FoodFocusPhoto(url: url, height: 300)
                        .padding(.bottom, 8)
                }

                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(recipe.name).font(.title2.bold())
                        if let summary = recipe.summary, !summary.isEmpty {
                            Text(summary).foregroundStyle(.secondary)
                        }
                        Text(RecipeFormatting.timeSummary(prep: recipe.prepMinutes, cook: recipe.cookMinutes, rest: recipe.restMinutes))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            if let difficulty = recipe.difficulty {
                                Text(difficulty.title)
                            }
                            Text("\(L10n.text("Makes")) \(RecipeFormatting.servingCount(Double(recipe.servings)))")
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    }

                    FoodNutrientHero(
                        nutrients: portion,
                        caption: "\(L10n.text("For")) \(RecipeFormatting.servingCount(amount)) · \(RecipeFormatting.kcal(recipe.nutrients(servings: 1).resolvedCaloriesPer100g)) \(L10n.text("per serving"))",
                        showEstimated: false
                    )
                    .animation(GymBroMotion.muscleHeat, value: amount)

                    FoodMoreNutrientsDisclosure(nutrients: portion)

                    Picker("Meal", selection: $meal) {
                        ForEach(MealSlot.allCases) { slot in
                            Text(slot.title).tag(slot)
                        }
                    }
                    .pickerStyle(.segmented)

                    Stepper(value: $amount, in: 0.5 ... 24, step: 0.5) {
                        Text(RecipeFormatting.servingCount(amount))
                            .monospacedDigit()
                    }

                    if recipe.ingredients.isEmpty {
                        Text("Add ingredients to calculate nutrition and log this recipe.")
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Ingredients")
                                .font(.headline)
                            ForEach(recipe.ingredients) { ingredient in
                                ingredientRow(ingredient, in: recipe)
                            }
                        }
                    }

                    if !recipe.timedSteps.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Steps")
                                .font(.headline)
                            ForEach(Array(recipe.timedSteps.enumerated()), id: \.element.id) { index, step in
                                stepRow(number: index + 1, step: step)
                            }
                        }
                    }

                    if let notes = recipe.notes, !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Notes").font(.headline)
                            Text(notes).foregroundStyle(.secondary)
                        }
                    }
                }
                .gymBroScreenPadding()
                .padding(.bottom, GymBroSpacing.Screen.bottomScrollClearance)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.clear)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !recipe.timedSteps.isEmpty {
                    NavigationLink(value: RecipeRoute.cook(recipe.id)) {
                        Image(systemName: "timer")
                    }
                    .accessibilityLabel("Cook")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { draft = recipe }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Duplicate") {
                        library.duplicate(recipe)
                        GymBroHaptics.success()
                    }
                    Button("Delete", role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("More")
            }
        }
        .safeAreaInset(edge: .bottom) {
            GymBroPrimaryButton(
                title: "\(L10n.text("Log")) \(RecipeFormatting.servingCount(amount))",
                systemImage: "plus"
            ) {
                diary.log(FoodLogBuilder.entry(from: recipe, servings: amount, meal: meal))
                dismiss()
            }
            .disabled(recipe.ingredients.isEmpty)
            .gymBroScreenPadding()
            .padding(.vertical, GymBroSpacing.md)
            .background(.ultraThinMaterial)
        }
        .sheet(item: $draft) { recipe in
            NavigationStack {
                RecipeEditorView(draft: recipe, isNew: false)
            }
        }
        .confirmationDialog("Delete this recipe?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete recipe", role: .destructive) {
                library.deleteRecipe(id: recipe.id)
            }
            Button("Cancel", role: .cancel) {}
        }
        .onAppear {
            guard !didApplyMeal else { return }
            didApplyMeal = true
            if let meal = recipe.meal { self.meal = meal }
        }
    }

    private func ingredientRow(_ ingredient: RecipeIngredient, in recipe: Recipe) -> some View {
        let grams = recipe.scaledGrams(ingredient.grams, toServings: amount)
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(ingredient.name)
                if let detail = ingredientDetail(ingredient) {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(RecipeFormatting.grams(grams))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func ingredientDetail(_ ingredient: RecipeIngredient) -> String? {
        var parts: [String] = []
        if let label = ingredient.quantityLabel, !label.isEmpty { parts.append(label) }
        if let note = ingredient.note, !note.isEmpty { parts.append(note) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func stepRow(number: Int, step: RecipeStep) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(number). \(step.text)")
            HStack(spacing: 8) {
                if step.durationSeconds > 0 {
                    Label(RecipeFormatting.duration(minutes: step.minutes, seconds: step.seconds), systemImage: "timer")
                }
                if let temperature = step.temperatureC {
                    Label("\(temperature)°C", systemImage: "thermometer.medium")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

}
