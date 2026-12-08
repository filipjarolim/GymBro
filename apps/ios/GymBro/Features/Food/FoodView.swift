import SwiftUI

enum FoodSection: String, CaseIterable, Identifiable {
    case diary = "Diary"
    case recipes = "Recipes"
    case supplements = "Supplements"

    var id: String { rawValue }
}

struct FoodView: View {
    @Environment(FoodDiaryStore.self) private var store
    @Environment(RecipeStore.self) private var library
    @Environment(AthletePulse.self) private var pulse
    @Environment(SupplementStore.self) private var supplements
    @Environment(WorkoutStore.self) private var workouts
    @Environment(GymBroTheme.self) private var theme
    @Environment(AppTourController.self) private var tour
    @State private var section: FoodSection = .diary
    @State private var query = ""
    @State private var catalogSearch = FoodCatalogSearchController()
    @State private var showScanner = false
    @State private var showSmartLog = false
    @State private var showShare = false
    @State private var showGoal = false
    @State private var goalDraft = 2000.0
    @State private var proteinDraft = 160.0
    @State private var scannedProduct: FoodProduct?
    @State private var flavorRow: FoodSearchRow?
    @State private var mealIdeas: [SuggestedFood] = []
    @State private var mealNote = ""
    @State private var mealIdeasWorking = false

    private var isSearchingQuery: Bool {
        section == .diary && query.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    private var pulseSnapshot: AthletePulseSnapshot {
        pulse.snapshot(food: store, supplements: supplements, workouts: workouts, sex: theme.sex)
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Section", selection: $section) {
                ForEach(FoodSection.allCases) { item in
                    Text(L10n.text(key: item.rawValue)).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .gymBroScreenPadding()
            .padding(.bottom, GymBroSpacing.sm)

            switch section {
            case .recipes:
                RecipeListView()
            case .supplements:
                SupplementsTodayView()
            case .diary:
                diaryList
            }
        }
        .gymBroRootNavigationTitle("Food") {
            if section == .diary {
                HStack(spacing: GymBroSpacing.xs) {
                    if !store.todayEntries.isEmpty {
                        gymBroNavIconButton("square.and.arrow.up", label: "Share today’s food") {
                            showShare = true
                        }
                    }
                    gymBroNavIconButton("sparkles", label: "Log food from a sentence") {
                        showSmartLog = true
                    }
                    gymBroNavIconButton("camera.fill", label: "Scan food") {
                        showScanner = true
                    }
                }
            }
        }
        .navigationDestination(for: FoodProduct.self) { product in
            FoodProductDetailView(product: product)
        }
        .navigationDestination(for: RecipeRoute.self) { route in
            switch route {
            case .detail(let id):
                RecipeDetailView(recipeID: id)
            case .cook(let id):
                CookModeView(recipeID: id)
            }
        }
        .sheet(item: $flavorRow) { row in
            FlavorPickerSheet(row: row)
        }
        .sheet(item: $scannedProduct) { product in
            NavigationStack {
                FoodProductDetailView(product: product)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { scannedProduct = nil }
                        }
                    }
            }
        }
        .sheet(isPresented: $showScanner) {
            FoodCameraSheet()
                .presentationBackground(.black)
        }
        .sheet(isPresented: $showSmartLog) {
            SmartLogSheet(mode: .food)
        }
        .sheet(isPresented: $showGoal) {
            FoodGoalSheet(
                calorieDraft: $goalDraft,
                proteinDraft: $proteinDraft,
                calorieGoal: store.calorieGoal,
                proteinGoal: GymBroUserPreferences.proteinTargetOverrideGrams ?? pulseSnapshot.proteinTarget
            ) { calories, protein in
                store.calorieGoal = calories
                GymBroUserPreferences.proteinTargetOverrideGrams = protein
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: GymBroNotifications.openSupplements)) { _ in
            section = .supplements
            tour.foodSection = .supplements
        }
        .onChange(of: tour.foodSection) { _, next in
            guard tour.isActive else { return }
            section = next
        }
        .onChange(of: section) { _, next in
            tour.foodSection = next
        }
        .onAppear {
            if tour.isActive {
                section = tour.foodSection
            }
        }
        .sheet(isPresented: $showShare) {
            let share = FoodLogBuilder.shareText(entries: store.todayEntries, goal: store.calorieGoal, on: .now)
            ShareActivitySheet(
                navigationTitle: "Share food",
                signInDetail: "The summary goes only to your trainer or athletes.",
                localActivityId: FoodLogBuilder.dayKey(for: .now),
                kind: "food",
                title: share.title,
                summary: share.summary,
                performedAt: .now
            )
        }
        .gymBroKeyboardDismiss()
        .sensoryFeedback(.success, trigger: store.entries.count)
        .sensoryFeedback(.selection, trigger: section)
        .onChange(of: section) { _, newSection in
            GymBroHaptics.selection()
            if newSection == .diary {
                catalogSearch.schedule(query)
            }
        }
        .onChange(of: query) { _, newValue in
            guard section == .diary else { return }
            catalogSearch.schedule(newValue)
        }
        .onChange(of: catalogSearch.results) { _, results in
            let urls = results.prefix(24).compactMap(\.imageURL)
            ThumbnailPrefetch.urls(urls, maxPixel: 96)
        }
        .onChange(of: store.todayEntries.count) { _, _ in
            mealIdeas = []
            mealNote = ""
            mealIdeasWorking = false
        }
    }

    private var diaryList: some View {
        VStack(spacing: 0) {
            FoodSearchField(text: $query, prompt: "Search food or brand")
                .gymBroScreenPadding()
                .padding(.bottom, GymBroSpacing.sm)

            List {
                if isSearchingQuery {
                    searchResultsSection
                } else {
                    todaySummarySection
                    FoodIdeasSection(
                        ideas: $mealIdeas,
                        note: $mealNote,
                        working: $mealIdeasWorking,
                        proteinEaten: pulseSnapshot.proteinEaten,
                        proteinTarget: pulseSnapshot.proteinTarget
                    )
                    diarySection
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
    }

    private var todaySummarySection: some View {
        Section {
            let totals = store.todayTotals
            let pulse = pulseSnapshot
            FoodDiaryBoard(
                totals: totals,
                proteinEaten: pulse.proteinEaten,
                calorieGoal: store.calorieGoal,
                proteinTarget: pulse.proteinTarget
            )
            if !quickRepeats.isEmpty {
                FoodQuickRepeatRow(entries: quickRepeats) { entry in
                    store.repeatEntry(entry)
                }
            }

            Button {
                goalDraft = store.calorieGoal ?? 2000
                proteinDraft = GymBroUserPreferences.proteinTargetOverrideGrams
                    ?? pulse.proteinTarget
                    ?? 160
                showGoal = true
            } label: {
                LabeledContent("Daily goals") {
                    Text(goalSummaryLabel)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.primary)
        }
    }

    private var goalSummaryLabel: String {
        var parts: [String] = []
        if let kcal = store.calorieGoal {
            parts.append("\(Int(kcal)) kcal")
        }
        if let protein = GymBroUserPreferences.proteinTargetOverrideGrams ?? pulseSnapshot.proteinTarget {
            parts.append(L10n.text("\(Int(protein.rounded())) g protein"))
        }
        return parts.isEmpty ? L10n.text("Set") : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var diarySection: some View {
        let today = store.todayEntries
        if today.isEmpty {
            Section("Today") {
                Text("Search, scan a package, or ask what fits what's left.")
                    .foregroundStyle(.secondary)
            }
        } else {
            ForEach(MealSlot.allCases) { meal in
                let items = today.filter { $0.meal == meal }
                if !items.isEmpty {
                    Section(meal.title) {
                        ForEach(items) { entry in
                            FoodLogRow(entry: entry)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var searchResultsSection: some View {
        let recipeHits = library.recipes(matching: query)
        let yourFoods = library.products(matching: query)
        let hasOther = !recipeHits.isEmpty || !yourFoods.isEmpty
        if !recipeHits.isEmpty {
            Section("Recipes") {
                ForEach(recipeHits) { recipe in
                    NavigationLink(value: RecipeRoute.detail(recipe.id)) {
                        RecipeRow(recipe: recipe, coverURL: recipe.coverURL { library.imageURL(fileName: $0) })
                    }
                }
            }
        }
        if !yourFoods.isEmpty {
            Section("Your foods") {
                ForEach(yourFoods) { product in
                    NavigationLink(value: product) {
                        FoodProductRow(product: product)
                    }
                }
            }
        }
        FoodCatalogResultsSection(
            results: catalogSearch.results,
            isSearching: catalogSearch.isSearching,
            searchError: catalogSearch.searchError,
            queryActive: isSearchingQuery,
            hasOtherContent: hasOther
        ) { row in
            if row.flavors.count > 1 {
                Button {
                    flavorRow = row
                } label: {
                    FoodProductRow(product: row.product, title: row.title, flavorCount: row.flavors.count)
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink(value: row.product) {
                    FoodProductRow(product: row.product)
                }
            }
        }
    }

    private var quickRepeats: [FoodLogEntry] {
        var seen = Set<String>()
        var rows: [FoodLogEntry] = []
        for entry in store.entries {
            let key = FoodStaples.fold(entry.name)
            guard key.count >= 2, seen.insert(key).inserted else { continue }
            rows.append(entry)
            if rows.count == 8 { break }
        }
        return rows
    }
}

private struct FoodGoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var calorieDraft: Double
    @Binding var proteinDraft: Double
    let calorieGoal: Double?
    let proteinGoal: Double?
    var onSave: (Double?, Double?) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Calories") {
                    Stepper(value: $calorieDraft, in: 800 ... 6000, step: 50) {
                        Text("\(Int(calorieDraft)) kcal")
                            .monospacedDigit()
                    }
                }
                Section {
                    Stepper(value: $proteinDraft, in: 40 ... 400, step: 5) {
                        Text(L10n.text("\(Int(proteinDraft)) g protein"))
                            .monospacedDigit()
                    }
                } footer: {
                    Text("Protein target is a training suggestion from your weight and weekly sets when Health is connected. Override it here anytime.")
                }
                Button("Save goals") {
                    onSave(calorieDraft, proteinDraft)
                    dismiss()
                }
                if calorieGoal != nil || proteinGoal != nil {
                    Button("Clear goals", role: .destructive) {
                        onSave(nil, nil)
                        dismiss()
                    }
                }
            }
            .navigationTitle("Daily goals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct FoodProductRow: View {
    let product: FoodProduct
    var title: String?
    var flavorCount = 0

    var body: some View {
        HStack(spacing: 12) {
            if let url = product.imageURL {
                ThumbnailImage(url: url, maxPixel: 96, kind: .thumb)
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title ?? product.name)
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                if let kcal = product.per100g.resolvedCaloriesPer100g {
                    Text("\(Int(kcal.rounded()))")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                    Text(product.per100g.caloriesAreEstimated ? L10n.text("kcal est. / 100g") : L10n.text("kcal / 100g"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else if product.per100g.protein != nil || product.per100g.carbs != nil {
                    Text("—")
                        .font(.subheadline.monospacedDigit())
                    Text("per 100g")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .layoutPriority(1)
        }
        .padding(.vertical, 4)
    }

    private var subtitle: String {
        var parts: [String] = []
        if let brand = product.brand, !brand.isEmpty {
            parts.append(brand)
        } else {
            switch product.source {
            case .usda: parts.append(L10n.text("Generic"))
            case .custom: parts.append(L10n.text("Your food"))
            case .openFoodFacts, .gymbeam: parts.append(L10n.text("Packaged"))
            }
        }
        if let label = product.servingLabel, !label.isEmpty {
            parts.append(label)
        } else if let grams = product.servingGrams {
            parts.append(L10n.text("\(Int(grams.rounded())) g serving"))
        }
        if let protein = product.per100g.protein, protein >= 10 {
            parts.append(L10n.text("\(Int(protein.rounded())) g protein"))
        }
        if flavorCount > 1 {
            parts.insert(L10n.text("\(flavorCount) flavours"), at: 0)
        }
        return parts.joined(separator: " · ")
    }
}

struct FlavorPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let row: FoodSearchRow
    var onSelect: ((FoodProduct) -> Void)? = nil

    var body: some View {
        NavigationStack {
            List {
                ForEach(row.flavors) { flavor in
                    if let onSelect {
                        Button {
                            onSelect(flavor.product)
                            dismiss()
                        } label: {
                            flavorLabel(flavor)
                        }
                        .buttonStyle(.plain)
                    } else {
                        NavigationLink(value: flavor.product) {
                            flavorLabel(flavor)
                        }
                    }
                }
            }
            .navigationTitle(row.title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: FoodProduct.self) { product in
                FoodProductDetailView(product: product)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func flavorLabel(_ flavor: FoodFlavorOption) -> some View {
        HStack(spacing: 12) {
            if let url = flavor.product.imageURL {
                ThumbnailImage(url: url, maxPixel: 96, kind: .thumb)
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(FoodCatalogLogic.localizedFlavor(flavor.name))
                    .font(.body.weight(.medium))
                Text(detail(flavor.product))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func detail(_ product: FoodProduct) -> String {
        var parts: [String] = []
        if let kcal = product.per100g.resolvedCaloriesPer100g {
            parts.append("\(Int(kcal.rounded())) kcal")
        }
        if let protein = product.per100g.protein {
            parts.append(L10n.text("\(Int(protein.rounded())) g protein"))
        }
        parts.append(L10n.text("per 100 g"))
        return parts.joined(separator: " · ")
    }
}

struct FoodLogRow: View {
    @Environment(FoodDiaryStore.self) private var store
    @Environment(\.gymBroAccent) private var accent
    let entry: FoodLogEntry

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: GymBroSpacing.sm) {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.name)
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text(entry.brands == "Recipe"
                    ? "\(RecipeFormatting.grams(entry.grams)) · \(L10n.text("recipe")) · \(WorkoutFormatting.clock(entry.loggedAt))"
                    : "\(RecipeFormatting.grams(entry.grams)) · \(entry.meal.title) · \(WorkoutFormatting.clock(entry.loggedAt))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: GymBroSpacing.sm)
            VStack(alignment: .trailing, spacing: 2) {
                if let cal = entry.calories {
                    Text("\(Int(cal.rounded())) kcal")
                        .font(.subheadline.monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                if !macroBits.isEmpty {
                    Text(macroBits)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .layoutPriority(1)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                store.remove(id: entry.id)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .gymBroDestructive()
            Button {
                store.repeatEntry(entry)
            } label: {
                Label("Repeat", systemImage: "arrow.clockwise")
            }
            .tint(accent)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                store.move(entry.id, to: entry.meal.next)
            } label: {
                Label(entry.meal.next.title, systemImage: "arrow.left.arrow.right")
            }
            .tint(.orange)
        }
    }

    private var macroBits: String {
        var parts: [String] = []
        if let protein = entry.proteinG { parts.append("P \(Int(protein.rounded()))") }
        if let carbs = entry.carbsG { parts.append("C \(Int(carbs.rounded()))") }
        if let fat = entry.fatG { parts.append("F \(Int(fat.rounded()))") }
        return parts.joined(separator: " ")
    }
}

struct FoodProductDetailView: View {
    @Environment(FoodDiaryStore.self) private var store
    @Environment(RecipeStore.self) private var library
    @Environment(\.dismiss) private var dismiss

    let product: FoodProduct
    @State private var displayed: FoodProduct?
    @State private var grams: Double = 100
    @State private var meal: MealSlot = MealSlot.suggested()
    @State private var savedFood = false

    private var food: FoodProduct { displayed ?? product }

    private var serving: FoodNutrients {
        food.per100g.scaled(toGrams: grams)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GymBroSpacing.lg) {
                if let url = food.imageURL {
                    FoodFocusPhoto(url: url, height: 300)
                } else {
                    foodPhotoPlaceholder
                }

                VStack(alignment: .leading, spacing: GymBroSpacing.md) {
                    Text(food.name)
                        .font(.title2.bold())
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: GymBroSpacing.sm) {
                        if let brand = food.brand, !brand.isEmpty {
                            Text(brand)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        Text(food.sourceTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                        if let score = food.nutriScore {
                            Text("Nutri-Score \(score)")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.primary.opacity(0.08)))
                        }
                    }
                }
                .gymBroScreenPadding()

                FoodMacroStrip(nutrients: serving)
                    .gymBroScreenPadding()

                FoodMoreNutrientsDisclosure(nutrients: serving)
                    .gymBroScreenPadding()

                VStack(alignment: .leading, spacing: GymBroSpacing.md) {
                    Text("Portion")
                        .font(.headline)

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(Int(grams.rounded()))")
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("g")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int((serving.resolvedCaloriesPer100g ?? 0).rounded())) kcal")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    if let servingGrams = food.servingGrams {
                        Button {
                            withAnimation(GymBroMotion.phase) { grams = servingGrams }
                            GymBroHaptics.selection()
                        } label: {
                            Text(FoodServingTitle.make(product: food, grams: servingGrams))
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background {
                                    RoundedRectangle(cornerRadius: GymBroSpacing.Radius.control, style: .continuous)
                                        .fill(Color.primary.opacity(0.06))
                                }
                        }
                        .buttonStyle(.plain)
                    }

                    Stepper(value: $grams, in: 1 ... 2000, step: 5) {
                        Text(L10n.text("Adjust grams"))
                            .font(.subheadline)
                    }

                    Picker("Meal", selection: $meal) {
                        ForEach(MealSlot.allCases) { slot in
                            Text(slot.title).tag(slot)
                        }
                    }
                    .pickerStyle(.segmented)

                    if food.source != .custom {
                        if savedFood || library.containsFood(name: food.name, brand: food.brand) {
                            Label("Saved in my foods", systemImage: "checkmark.circle.fill")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                        } else {
                            Button {
                                savedFood = library.saveFromCatalog(food)
                                if savedFood { GymBroHaptics.success() }
                            } label: {
                                Label("Save to my foods", systemImage: "bookmark")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .gymBroScreenPadding()
                .padding(.bottom, GymBroSpacing.Screen.bottomScrollClearance)
            }
            .padding(.top, GymBroSpacing.sm)
        }
        .scrollContentBackground(.hidden)
        .background(Color.clear)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            GymBroPrimaryButton(title: logTitle(meal), systemImage: "plus") {
                store.log(FoodLogBuilder.entry(from: food, grams: grams, meal: meal))
                dismiss()
            }
            .frame(maxWidth: .infinity)
            .gymBroScreenPadding()
            .padding(.vertical, GymBroSpacing.md)
            .background(.ultraThinMaterial)
        }
        .task(id: product.id) {
            if let url = product.imageURL {
                ThumbnailPrefetch.urls([url], maxPixel: 96)
            }
            if grams == 100, let serving = product.servingGrams {
                grams = serving
            }
            let filled = await OpenFoodFactsAPI.shared.enriched(product)
            guard !Task.isCancelled else { return }
            if filled != product {
                displayed = filled
            }
        }
    }

    private var foodPhotoPlaceholder: some View {
        RoundedRectangle(cornerRadius: GymBroSpacing.Radius.homeCard, style: .continuous)
            .fill(Color.primary.opacity(0.05))
            .frame(maxWidth: .infinity)
            .frame(height: 160)
            .overlay {
                Image(systemName: "fork.knife")
                    .font(.largeTitle)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, GymBroSpacing.Screen.horizontal)
    }

    private func logTitle(_ meal: MealSlot) -> String {
        switch meal {
        case .breakfast: L10n.text("Log breakfast")
        case .lunch: L10n.text("Log lunch")
        case .dinner: L10n.text("Log dinner")
        case .snack: L10n.text("Log snack")
        }
    }
}

private struct FoodMacroStrip: View {
    let nutrients: FoodNutrients

    var body: some View {
        HStack(spacing: GymBroSpacing.sm) {
            macroCell(
                title: "kcal",
                value: nutrients.resolvedCaloriesPer100g.map { "\(Int($0.rounded()))" } ?? "—"
            )
            macroCell(title: L10n.text("Protein"), value: grams(nutrients.protein))
            macroCell(title: L10n.text("Carbs"), value: grams(nutrients.carbs))
            macroCell(title: L10n.text("Fat"), value: grams(nutrients.fat))
        }
    }

    private func grams(_ value: Double?) -> String {
        guard let value else { return "—" }
        return "\(Int(value.rounded())) g"
    }

    private func macroCell(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.control, style: .continuous)
                .fill(.ultraThinMaterial)
        }
    }
}
