import PhotosUI
import SwiftUI

struct RecipeEditorView: View {
    @Environment(RecipeStore.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Recipe
    let isNew: Bool
    @State private var photoItem: PhotosPickerItem?
    @State private var photoJPEG: Data?
    @State private var removedPhoto = false
    @State private var showIngredients = false
    @State private var showDetails = false
    @State private var page: RecipePage = .recipe
    @State private var editingIngredient: RecipeIngredient?
    @State private var editingStep: RecipeStep?

    private enum RecipePage: String, CaseIterable, Identifiable {
        case recipe = "Recipe"
        case ingredients = "Ingredients"
        case method = "Method"
        var id: String { rawValue }
    }

    init(draft: Recipe, isNew: Bool) {
        _draft = State(initialValue: draft)
        self.isNew = isNew
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Page", selection: $page) {
                ForEach(RecipePage.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)

            Form {
                switch page {
                case .recipe:
                    recipePage
                case .ingredients:
                    ingredientsSection
                case .method:
                    stepsSection
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(isNew ? "New recipe" : "Edit recipe")
        .navigationBarTitleDisplayMode(.inline)
        .gymBroKeyboardDismiss()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .sheet(isPresented: $showIngredients) {
            NavigationStack {
                IngredientPicker { ingredient in
                    draft.ingredients.append(ingredient)
                    page = .ingredients
                }
            }
        }
        .sheet(isPresented: $showDetails) {
            NavigationStack {
                RecipeDetailsSheet(draft: $draft)
            }
        }
        .sheet(item: $editingIngredient) { ingredient in
            NavigationStack {
                IngredientAmountSheet(ingredient: ingredient) { updated in
                    if let index = draft.ingredients.firstIndex(where: { $0.id == updated.id }) {
                        draft.ingredients[index] = updated
                    }
                }
            }
        }
        .sheet(item: $editingStep) { step in
            NavigationStack {
                StepEditorSheet(step: step) { updated in
                    guard let index = draft.steps.firstIndex(where: { $0.id == updated.id }) else { return }
                    if updated.hasContent {
                        draft.steps[index] = updated
                    } else {
                        draft.steps.remove(at: index)
                    }
                }
            }
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                guard let photo = try? await item.loadTransferable(type: RecipePhotoTransfer.self),
                      let jpeg = RecipeImageStore.jpeg(from: photo.data, maxPixel: 1200)
                else { return }
                photoJPEG = jpeg
                removedPhoto = false
            }
        }
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let photoJPEG, let image = UIImage(data: photoJPEG) {
                photoPreview(Image(uiImage: image))
            } else if !removedPhoto, let url = library.imageURL(fileName: draft.imageFile) {
                ThumbnailImage(url: url, maxPixel: 800)
                    .frame(maxWidth: .infinity)
                    .frame(height: 160)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label(hasPhoto ? "Change photo" : "Add photo", systemImage: "photo")
            }
            if hasPhoto {
                Button("Remove photo", role: .destructive) {
                    photoJPEG = nil
                    photoItem = nil
                    removedPhoto = true
                }
            }
        }
    }

    private func photoPreview(_ image: Image) -> some View {
        image
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity)
            .frame(height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var hasPhoto: Bool {
        photoJPEG != nil || (!removedPhoto && draft.imageFile != nil)
    }

    private var recipePage: some View {
        Group {
            Section {
                TextField("Name", text: $draft.name)
                Stepper(value: $draft.servings, in: 1 ... 48) {
                    Text(RecipeFormatting.servingCount(Double(draft.servings)))
                        .monospacedDigit()
                }
                photoSection
                Button {
                    showDetails = true
                } label: {
                    LabeledContent("Time and notes") {
                        Text(detailsSummary)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(.primary)
            } footer: {
                Text("Amounts you add are for this whole yield.")
            }
            Section("Per serving") {
                LabeledContent("Calories", value: RecipeFormatting.kcal(draft.nutrients(servings: 1).resolvedCaloriesPer100g))
                Text(RecipeFormatting.macroLine(draft.nutrients(servings: 1)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var detailsSummary: String {
        if draft.totalMinutes > 0 {
            return RecipeFormatting.minutes(draft.totalMinutes)
        }
        if draft.meal != nil || draft.difficulty != nil || !(draft.notes ?? "").isEmpty {
            return L10n.text("Filled in")
        }
        return L10n.text("Optional")
    }

    private var ingredientsSection: some View {
        Section {
            if draft.ingredients.isEmpty {
                Text("Add the foods in this recipe.")
                    .foregroundStyle(.secondary)
            }
            ForEach(draft.ingredients) { ingredient in
                Button {
                    editingIngredient = ingredient
                } label: {
                    LabeledContent {
                        Text(ingredientCaption(ingredient))
                            .foregroundStyle(.secondary)
                    } label: {
                        Text(ingredient.name)
                            .foregroundStyle(.primary)
                    }
                }
                .swipeActions {
                    Button(role: .destructive) {
                        draft.ingredients.removeAll { $0.id == ingredient.id }
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .gymBroDestructive()
                }
                .contextMenu {
                    Button("Move up") { moveIngredient(ingredient.id, by: -1) }
                    Button("Move down") { moveIngredient(ingredient.id, by: 1) }
                }
            }
            Button {
                showIngredients = true
            } label: {
                Label("Add ingredient", systemImage: "plus")
            }
        }
    }

    private var stepsSection: some View {
        Section {
            if draft.steps.isEmpty {
                Text("Add what to do, in order. A timer is optional on each step.")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(draft.steps.enumerated()), id: \.element.id) { index, step in
                Button {
                    editingStep = step
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.text.isEmpty ? "Step \(index + 1)" : "\(index + 1). \(step.text)")
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        if step.durationSeconds > 0 || step.temperatureC != nil {
                            Text(stepCaption(step))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .swipeActions {
                    Button(role: .destructive) {
                        draft.steps.removeAll { $0.id == step.id }
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .gymBroDestructive()
                }
                .contextMenu {
                    Button("Move up") { moveStep(step.id, by: -1) }
                    Button("Move down") { moveStep(step.id, by: 1) }
                }
            }
            Button {
                let step = RecipeStep()
                draft.steps.append(step)
                editingStep = step
            } label: {
                Label("Add step", systemImage: "plus")
            }
        }
    }

    private func stepCaption(_ step: RecipeStep) -> String {
        var parts: [String] = []
        if step.durationSeconds > 0 { parts.append(RecipeFormatting.duration(minutes: step.minutes, seconds: step.seconds)) }
        if let temperature = step.temperatureC { parts.append("\(temperature)°C") }
        return parts.joined(separator: " · ")
    }

    private func ingredientCaption(_ ingredient: RecipeIngredient) -> String {
        let kcal = ingredient.per100g.scaled(toGrams: ingredient.grams).resolvedCaloriesPer100g
        return "\(RecipeFormatting.grams(ingredient.grams)) · \(RecipeFormatting.kcal(kcal))"
    }

    private func moveIngredient(_ id: UUID, by direction: Int) {
        guard let index = draft.ingredients.firstIndex(where: { $0.id == id }) else { return }
        let next = index + direction
        guard draft.ingredients.indices.contains(next) else { return }
        draft.ingredients.swapAt(index, next)
    }

    private func moveStep(_ id: UUID, by direction: Int) {
        guard let index = draft.steps.firstIndex(where: { $0.id == id }) else { return }
        let next = index + direction
        guard draft.steps.indices.contains(next) else { return }
        draft.steps.swapAt(index, next)
    }

    private func save() {
        var recipe = draft
        recipe.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        recipe.summary = trimmedOptional(draft.summary)
        recipe.notes = trimmedOptional(draft.notes)
        recipe.ingredients = draft.ingredients.compactMap { ingredient in
            var ingredient = ingredient
            ingredient.name = ingredient.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ingredient.name.isEmpty, ingredient.grams > 0 else { return nil }
            ingredient.quantityLabel = trimmedOptional(ingredient.quantityLabel)
            ingredient.note = trimmedOptional(ingredient.note)
            return ingredient
        }
        recipe.steps = draft.steps.compactMap { step in
            var step = step
            step.text = step.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard step.hasContent else { return nil }
            step.minutes = max(0, step.minutes)
            step.seconds = min(max(0, step.seconds), 59)
            if let temperature = step.temperatureC {
                step.temperatureC = min(max(temperature, 20), 300)
            }
            return step
        }
        if removedPhoto, photoJPEG == nil {
            library.deleteImage(fileName: recipe.imageFile)
            recipe.imageFile = nil
        }
        if let photoJPEG, let name = library.storeImage(photoJPEG) {
            let previous = recipe.imageFile
            recipe.imageFile = name
            if previous != name { library.deleteImage(fileName: previous) }
        }
        library.save(recipe)
        GymBroHaptics.success()
        dismiss()
    }

    private func trimmedOptional(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}

struct CustomFoodListView: View {
    @Environment(RecipeStore.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var draft: CustomFood?
    @State private var isNew = true

    var body: some View {
        List {
            if library.foods.isEmpty {
                Section {
                    Text("Create a food with your own numbers, then use it in recipes or log it like anything else.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ForEach(library.foods) { food in
                        Button {
                            draft = food
                            isNew = false
                        } label: {
                            FoodProductRow(product: food.asProduct(localImage: library.imageURL(fileName: food.imageFile)))
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button(role: .destructive) {
                                library.deleteFood(id: food.id)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .gymBroDestructive()
                        }
                    }
                }
            }
        }
        .navigationTitle("My foods")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    draft = CustomFood.draft()
                    isNew = true
                } label: {
                    Label("New food", systemImage: "plus")
                }
            }
        }
        .sheet(item: $draft) { food in
            NavigationStack {
                CustomFoodEditor(draft: food, isNew: isNew)
            }
        }
    }
}

private struct RecipeDetailsSheet: View {
    @Binding var draft: Recipe
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("Summary") {
                TextField("One line about this recipe", text: optional(\.summary), axis: .vertical)
                    .lineLimit(2 ... 4)
            }
            Section {
                stepper(L10n.text("Prep"), value: $draft.prepMinutes, range: 0 ... 240)
                stepper(L10n.text("Cooking"), value: $draft.cookMinutes, range: 0 ... 240)
                stepper(L10n.text("Rest"), value: $draft.restMinutes, range: 0 ... 720)
            } footer: {
                Text(RecipeFormatting.timeSummary(prep: draft.prepMinutes, cook: draft.cookMinutes, rest: draft.restMinutes))
            }
            Section {
                Picker("Difficulty", selection: $draft.difficulty) {
                    Text("Not set").tag(RecipeDifficulty?.none)
                    ForEach(RecipeDifficulty.allCases) { level in
                        Text(level.title).tag(RecipeDifficulty?.some(level))
                    }
                }
                Picker("Meal", selection: $draft.meal) {
                    Text("Any").tag(MealSlot?.none)
                    ForEach(MealSlot.allCases) { slot in
                        Text(slot.title).tag(MealSlot?.some(slot))
                    }
                }
            }
            Section("Notes") {
                TextField("Anything else worth remembering", text: optional(\.notes), axis: .vertical)
                    .lineLimit(3 ... 6)
            }
        }
        .navigationTitle("Time and notes")
        .navigationBarTitleDisplayMode(.inline)
        .gymBroKeyboardDismiss()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }

    private func stepper(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        Stepper(value: value, in: range) {
            Text("\(title) \(RecipeFormatting.minutes(value.wrappedValue))")
                .monospacedDigit()
        }
    }

    private func optional(_ keyPath: WritableKeyPath<Recipe, String?>) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath] ?? "" },
            set: { draft[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }
}

private struct IngredientAmountSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var ingredient: RecipeIngredient
    @State private var didFinish = false
    var onSave: (RecipeIngredient) -> Void

    init(ingredient: RecipeIngredient, onSave: @escaping (RecipeIngredient) -> Void) {
        _ingredient = State(initialValue: ingredient)
        self.onSave = onSave
    }

    var body: some View {
        Form {
            Section {
                Text(ingredient.name).font(.headline)
                GramsField(grams: $ingredient.grams)
                TextField("Label, such as 2 breasts", text: optional(\.quantityLabel))
                TextField("Note, such as diced", text: optional(\.note))
            } footer: {
                let kcal = ingredient.per100g.scaled(toGrams: ingredient.grams).resolvedCaloriesPer100g
                Text(RecipeFormatting.kcal(kcal))
            }
        }
        .navigationTitle("Ingredient")
        .navigationBarTitleDisplayMode(.inline)
        .gymBroKeyboardDismiss()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    commit()
                    dismiss()
                }
            }
        }
        .onDisappear { commit() }
    }

    private func commit() {
        guard !didFinish else { return }
        didFinish = true
        onSave(ingredient)
    }

    private func optional(_ keyPath: WritableKeyPath<RecipeIngredient, String?>) -> Binding<String> {
        Binding(
            get: { ingredient[keyPath: keyPath] ?? "" },
            set: { ingredient[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }
}

private struct StepEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var step: RecipeStep
    @State private var didFinish = false
    var onSave: (RecipeStep) -> Void

    init(step: RecipeStep, onSave: @escaping (RecipeStep) -> Void) {
        _step = State(initialValue: step)
        self.onSave = onSave
    }

    var body: some View {
        Form {
            Section {
                TextField("What happens in this step", text: $step.text, axis: .vertical)
                    .lineLimit(3 ... 12)
            }
            Section {
                Stepper(value: $step.minutes, in: 0 ... 240) {
                    Text(step.minutes == 0 ? "0 min" : RecipeFormatting.minutes(step.minutes))
                        .monospacedDigit()
                }
                Stepper(value: $step.seconds, in: 0 ... 55, step: 5) {
                    Text("\(step.seconds) s")
                        .monospacedDigit()
                }
                Text(RecipeFormatting.duration(minutes: step.minutes, seconds: step.seconds))
                    .foregroundStyle(.secondary)
                Toggle("Temperature", isOn: temperatureOn)
                if step.temperatureC != nil {
                    TextField("°C", value: temperature, format: .number)
                        .keyboardType(.numberPad)
                    Stepper(value: temperature, in: 20 ... 300, step: 5) {
                        Text("\(step.temperatureC ?? 80)°C").monospacedDigit()
                    }
                }
            } footer: {
                Text("The timer shows up while you cook. Leave it at zero if this step has no wait.")
            }
        }
        .navigationTitle("Step")
        .navigationBarTitleDisplayMode(.inline)
        .gymBroKeyboardDismiss()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    commit()
                    dismiss()
                }
            }
        }
        .onDisappear { commit() }
    }

    private func commit() {
        guard !didFinish else { return }
        didFinish = true
        onSave(step)
    }

    private var temperatureOn: Binding<Bool> {
        Binding(
            get: { step.temperatureC != nil },
            set: { isOn in
                step.temperatureC = isOn ? (step.temperatureC ?? 80) : nil
            }
        )
    }

    private var temperature: Binding<Int> {
        Binding(
            get: { step.temperatureC ?? 80 },
            set: { step.temperatureC = $0 }
        )
    }
}

