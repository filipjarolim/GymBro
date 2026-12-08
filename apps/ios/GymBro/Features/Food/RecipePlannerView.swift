import SwiftUI

struct RecipeListView: View {
    @Environment(RecipeStore.self) private var library
    @State private var query = ""
    @State private var draft: Recipe?
    @State private var showFoods = false

    private var visible: [Recipe] {
        library.recipes(matching: query)
    }

    var body: some View {
        List {
            if library.recipes.isEmpty {
                Section {
                    Text("Build a meal from foods you search, foods you saved, or something you type in yourself. Set the time, the steps, and how many it serves.")
                        .foregroundStyle(.secondary)
                    Button {
                        draft = Recipe.draft()
                    } label: {
                        Label("New recipe", systemImage: "plus")
                    }
                }
            } else if visible.isEmpty {
                Section {
                    Text("No recipes match that search.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ForEach(visible) { recipe in
                        NavigationLink(value: RecipeRoute.detail(recipe.id)) {
                            RecipeRow(recipe: recipe, coverURL: recipe.coverURL { library.imageURL(fileName: $0) })
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                library.deleteRecipe(id: recipe.id)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .gymBroDestructive()
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search recipes")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    showFoods = true
                } label: {
                    Label("My foods", systemImage: "carrot")
                }
                Button {
                    draft = Recipe.draft()
                } label: {
                    Label("New recipe", systemImage: "plus")
                }
            }
        }
        .sheet(item: $draft) { recipe in
            NavigationStack {
                RecipeEditorView(draft: recipe, isNew: library.recipe(id: recipe.id) == nil)
            }
        }
        .sheet(isPresented: $showFoods) {
            NavigationStack {
                CustomFoodListView()
            }
        }
    }
}

struct RecipeRow: View {
    let recipe: Recipe
    var coverURL: URL?

    var body: some View {
        HStack(spacing: 12) {
            cover
            VStack(alignment: .leading, spacing: 4) {
                Text(recipe.name).font(.body.weight(.medium))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(RecipeFormatting.kcal(recipe.nutrients(servings: 1).resolvedCaloriesPer100g))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                Text("per serving")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var subtitle: String {
        var parts = [RecipeFormatting.servingCount(Double(recipe.servings))]
        if recipe.totalMinutes > 0 {
            parts.append(RecipeFormatting.minutes(recipe.totalMinutes))
        }
        if let meal = recipe.meal {
            parts.append(meal.title)
        }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var cover: some View {
        if let coverURL {
            ThumbnailImage(url: coverURL, maxPixel: 160)
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .frame(width: 52, height: 52)
                .overlay {
                    Image(systemName: "frying.pan")
                        .foregroundStyle(.secondary)
                }
        }
    }
}

struct CookModeView: View {
    @Environment(RecipeStore.self) private var library
    @Environment(\.dismiss) private var dismiss

    let recipeID: UUID
    @State private var index = 0
    @State private var remaining: TimeInterval = 0
    @State private var endsAt: Date?
    @State private var running = false

    private var steps: [RecipeStep] {
        library.recipe(id: recipeID)?.timedSteps ?? []
    }

    var body: some View {
        Group {
            if steps.isEmpty {
                ContentUnavailableView("No steps", systemImage: "list.number", description: Text("Add steps in the recipe to cook from them."))
            } else {
                cookBody
            }
        }
        .navigationTitle("Cook")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { resetTimer() }
        .onChange(of: index) { _, _ in resetTimer() }
        .task(id: running) {
            guard running else { return }
            while !Task.isCancelled && running {
                try? await Task.sleep(for: .milliseconds(200))
                guard let endsAt else { continue }
                let left = endsAt.timeIntervalSinceNow
                if left <= 0 {
                    remaining = 0
                    running = false
                    self.endsAt = nil
                    GymBroHaptics.success()
                } else {
                    remaining = left
                }
            }
        }
    }

    private var cookBody: some View {
        let step = steps[min(index, steps.count - 1)]
        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(L10n.text("Step \(min(index, steps.count - 1) + 1) of \(steps.count)"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(step.text)
                    .font(.title3.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let temperature = step.temperatureC {
                    Label("\(temperature)°C", systemImage: "thermometer.medium")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }

                if step.durationSeconds > 0 {
                    Text(RecipeFormatting.clock(remaining))
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                        .contentTransition(.numericText())
                    Button(running ? "Pause" : (remaining <= 0 ? "Restart timer" : "Start timer")) {
                        toggleTimer(step)
                    }
                    .buttonStyle(.gymBroGlass)
                } else {
                    Text("No timer on this step.")
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    Button("Back") {
                        index = max(0, index - 1)
                    }
                    .buttonStyle(.gymBro)
                    .disabled(index == 0)
                    if index >= steps.count - 1 {
                        Button("Done") { dismiss() }
                            .buttonStyle(.gymBroGlass)
                    } else {
                        Button("Next") {
                            index = min(steps.count - 1, index + 1)
                        }
                        .buttonStyle(.gymBroGlass)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.systemGroupedBackground))
    }

    private func toggleTimer(_ step: RecipeStep) {
        if running {
            if let endsAt {
                remaining = max(0, endsAt.timeIntervalSinceNow)
            }
            running = false
            self.endsAt = nil
            return
        }
        if remaining <= 0 {
            remaining = TimeInterval(step.durationSeconds)
        }
        endsAt = Date().addingTimeInterval(remaining)
        running = true
        GymBroHaptics.selection()
    }

    private func resetTimer() {
        running = false
        endsAt = nil
        let step = steps.indices.contains(index) ? steps[index] : nil
        remaining = TimeInterval(step?.durationSeconds ?? 0)
    }
}
