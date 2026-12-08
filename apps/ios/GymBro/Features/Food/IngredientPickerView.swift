import SwiftUI

struct IngredientPicker: View {
    @Environment(RecipeStore.self) private var library
    @Environment(\.dismiss) private var dismiss

    var onAdd: (RecipeIngredient) -> Void

    @State private var query = ""
    @State private var catalogSearch = FoodCatalogSearchController()
    @State private var selected: FoodProduct?
    @State private var grams = 100.0
    @State private var quantityLabel = ""
    @State private var note = ""
    @State private var originalName = ""
    @State private var originalBrand = ""
    @State private var originalGrams = 100.0
    @State private var originalLabel = ""
    @State private var basis: NutrientBasis = .perPortion
    @State private var nutrients = NutrientDraft()
    @State private var saveForReuse = true
    @State private var showOriginal = false
    @State private var flavorRow: FoodSearchRow?

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        Form {
            if trimmedQuery.count < 2 {
                Section {
                    Button {
                        showOriginal = true
                    } label: {
                        Label("Original food", systemImage: "plus")
                    }
                    if library.foods.isEmpty {
                        Text("Search for a food, or enter your own numbers.")
                            .foregroundStyle(.secondary)
                    }
                }
                if !library.foods.isEmpty {
                    savedFoods(library.foods, title: "My foods")
                }
            } else {
                let mine = library.foods(matching: query)
                if !mine.isEmpty {
                    savedFoods(mine, title: "My foods")
                }
                databaseSection
            }
        }
        .navigationTitle("Add ingredient")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Food or brand")
        .gymBroKeyboardDismiss()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
        }
        .onChange(of: query) { _, newValue in
            catalogSearch.schedule(newValue)
        }
        .sheet(item: $selected) { product in
            NavigationStack {
                Form {
                    confirmSection(product)
                }
                .navigationTitle("Amount")
                .navigationBarTitleDisplayMode(.inline)
                .gymBroKeyboardDismiss()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { selected = nil }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $flavorRow) { row in
            FlavorPickerSheet(row: row) { product in
                choose(product)
            }
        }
        .sheet(isPresented: $showOriginal) {
            NavigationStack {
                Form { originalSection }
                    .navigationTitle("Original food")
                    .navigationBarTitleDisplayMode(.inline)
                    .gymBroKeyboardDismiss()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { showOriginal = false }
                        }
                    }
            }
        }
    }

    private func savedFoods(_ foods: [CustomFood], title: String) -> some View {
        Section(title) {
            ForEach(foods) { food in
                Button {
                    choose(food.asProduct(localImage: library.imageURL(fileName: food.imageFile)))
                } label: {
                    FoodProductRow(product: food.asProduct(localImage: library.imageURL(fileName: food.imageFile)))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var databaseSection: some View {
        let mine = library.foods(matching: query)
        FoodCatalogResultsSection(
            results: catalogSearch.results,
            isSearching: catalogSearch.isSearching,
            searchError: catalogSearch.searchError,
            queryActive: trimmedQuery.count >= 2,
            hasOtherContent: !mine.isEmpty
        ) { row in
            Button {
                if row.flavors.count > 1 {
                    flavorRow = row
                } else {
                    choose(row.product)
                }
            } label: {
                FoodProductRow(
                    product: row.product,
                    title: row.flavors.count > 1 ? row.title : nil,
                    flavorCount: row.flavors.count
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var originalSection: some View {
        Section {
            TextField("Name", text: $originalName)
            TextField("Brand, optional", text: $originalBrand)
            TextField("Label, such as 1 banana", text: $originalLabel)
            GramsField(grams: $originalGrams)
            Picker("Macros", selection: $basis) {
                ForEach(NutrientBasis.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            NutrientFields(draft: $nutrients, basis: basis)
            Toggle("Save for reuse", isOn: $saveForReuse)
            Button("Add to recipe") { addOriginal() }
                .disabled(originalName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        } footer: {
            Text("Use this for a food that is not in the database, or when you already know the numbers for the amount you are adding.")
        }
    }

    private func confirmSection(_ product: FoodProduct) -> some View {
        Section {
            Text(product.name).font(.headline)
            if let brand = product.brand, !brand.isEmpty {
                Text(brand).foregroundStyle(.secondary)
            }
            GramsField(grams: $grams)
            if let serving = product.servingGrams {
                Button(FoodServingTitle.make(product: product, grams: serving)) { self.grams = serving }
            }
            TextField("Label, optional", text: $quantityLabel)
            TextField("Note, optional", text: $note)
            Button("Add") {
                let ingredient = RecipeIngredient(
                    product: product,
                    grams: grams,
                    quantityLabel: quantityLabel,
                    note: note
                )
                onAdd(ingredient)
                GymBroHaptics.success()
                dismiss()
            }
        }
    }

    private func choose(_ product: FoodProduct) {
        selected = product
        grams = product.servingGrams ?? 100
        quantityLabel = ""
        note = ""
        GymBroHaptics.selection()
    }

    private func addOriginal() {
        let name = originalName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, originalGrams > 0 else { return }
        let entered = nutrients.nutrients()
        let per100g = basis == .per100g ? entered : entered.multiplied(by: 100 / originalGrams)
        let brand = originalBrand.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = originalLabel.trimmingCharacters(in: .whitespacesAndNewlines).nilIfBlank
        var customID: UUID?
        if saveForReuse {
            var food = CustomFood.draft()
            food.name = name
            food.brand = brand.isEmpty ? nil : brand
            food.per100g = per100g
            if basis == .perPortion {
                food.servingGrams = originalGrams
                food.servingLabel = label
            }
            library.save(food)
            customID = food.id
        }
        onAdd(
            RecipeIngredient(
                name: name,
                brand: brand.isEmpty ? nil : brand,
                grams: originalGrams,
                quantityLabel: label,
                per100g: per100g,
                customFoodID: customID
            )
        )
        GymBroHaptics.success()
        dismiss()
    }
}
