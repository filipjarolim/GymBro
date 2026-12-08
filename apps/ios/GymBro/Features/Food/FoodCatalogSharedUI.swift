import SwiftUI

enum FoodServingTitle {
    static func make(product: FoodProduct, grams: Double) -> String {
        if let label = product.servingLabel, !label.isEmpty {
            return L10n.text("Use serving · \(label)")
        }
        return L10n.text("Use serving · \(RecipeFormatting.grams(grams))")
    }
}

/// Always-visible food search — `.searchable` is hidden by the custom root title bar.
struct FoodSearchField: View {
    @Binding var text: String
    var prompt: LocalizedStringKey = "Search food or brand"
    var onSubmit: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: GymBroSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit { onSubmit?() }
            if !text.isEmpty {
                Button {
                    text = ""
                    GymBroHaptics.selection()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, GymBroSpacing.md)
        .padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.panel, style: .continuous)
                .fill(.ultraThinMaterial)
        }
        .overlay {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.panel, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
    }
}

struct FoodNutrientHero: View {
    let nutrients: FoodNutrients
    var caption: String? = nil
    var showEstimated = true
    var nutriScore: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(nutrients.resolvedCaloriesPer100g.map { String(Int($0.rounded())) } ?? "—")
                    .font(.system(.largeTitle, design: .rounded).bold())
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("kcal")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            Text(RecipeFormatting.macroLine(nutrients))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let caption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            if showEstimated, nutrients.caloriesAreEstimated {
                Text("Estimated from protein, carbs, and fat")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            if let nutriScore {
                Text("Nutri-Score \(nutriScore)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct FoodMoreNutrientsDisclosure: View {
    let nutrients: FoodNutrients

    var body: some View {
        DisclosureGroup("More nutrients") {
            VStack(alignment: .leading, spacing: 8) {
                nutrient("Saturated fat", nutrients.saturatedFat)
                nutrient("Sugars", nutrients.sugars)
                nutrient("Fiber", nutrients.fiber)
                nutrient("Salt", nutrients.salt)
            }
            .padding(.top, 8)
        }
        .font(.subheadline)
    }

    @ViewBuilder
    private func nutrient(_ title: String, _ value: Double?) -> some View {
        if let value {
            LabeledContent(title, value: String(format: "%.1f g", value))
        }
    }
}

/// Catalog-only list states (loading / error / empty / foods). Callers add their own “My foods” etc.
struct FoodCatalogResultsSection<Row: View>: View {
    let results: [FoodProduct]
    let isSearching: Bool
    let searchError: String?
    let queryActive: Bool
    /// When true, skip empty/loading/error sections (other sections already show content).
    var hasOtherContent = false
    @ViewBuilder var row: (FoodSearchRow) -> Row

    var body: some View {
        if isSearching && results.isEmpty && !hasOtherContent {
            Section {
                GymBroLoadingRow()
            }
        } else if let searchError, results.isEmpty, !hasOtherContent {
            Section {
                Text(searchError).foregroundStyle(.secondary)
            }
        } else if queryActive && results.isEmpty && !isSearching && !hasOtherContent {
            Section {
                Text("No foods found.").foregroundStyle(.secondary)
            }
        } else if !results.isEmpty {
            Section("Foods") {
                ForEach(FoodCatalogLogic.rows(from: results)) { item in
                    row(item)
                }
            }
        }
    }
}
