import SwiftUI

struct NutrientDraft {
    var calories = ""
    var protein = ""
    var carbs = ""
    var fat = ""
    var saturatedFat = ""
    var sugars = ""
    var fiber = ""
    var salt = ""

    init() {}

    init(_ nutrients: FoodNutrients) {
        calories = NutrientParsing.format(nutrients.calories)
        protein = NutrientParsing.format(nutrients.protein)
        carbs = NutrientParsing.format(nutrients.carbs)
        fat = NutrientParsing.format(nutrients.fat)
        saturatedFat = NutrientParsing.format(nutrients.saturatedFat)
        sugars = NutrientParsing.format(nutrients.sugars)
        fiber = NutrientParsing.format(nutrients.fiber)
        salt = NutrientParsing.format(nutrients.salt)
    }

    func nutrients() -> FoodNutrients {
        FoodNutrients(
            calories: NutrientParsing.double(from: calories),
            protein: NutrientParsing.double(from: protein),
            carbs: NutrientParsing.double(from: carbs),
            fat: NutrientParsing.double(from: fat),
            saturatedFat: NutrientParsing.double(from: saturatedFat),
            sugars: NutrientParsing.double(from: sugars),
            fiber: NutrientParsing.double(from: fiber),
            salt: NutrientParsing.double(from: salt)
        )
    }
}

struct NutrientFields: View {
    @Binding var draft: NutrientDraft
    var basis: NutrientBasis

    var body: some View {
        let suffix = basis == .per100g ? " / 100 g" : ""
        field("Calories\(suffix)", text: $draft.calories)
        field("Protein g\(suffix)", text: $draft.protein)
        field("Carbs g\(suffix)", text: $draft.carbs)
        field("Fat g\(suffix)", text: $draft.fat)
        DisclosureGroup("More nutrients") {
            field("Saturated fat g\(suffix)", text: $draft.saturatedFat)
            field("Sugars g\(suffix)", text: $draft.sugars)
            field("Fiber g\(suffix)", text: $draft.fiber)
            field("Salt g\(suffix)", text: $draft.salt)
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .keyboardType(.decimalPad)
    }
}

struct GramsField: View {
    @Binding var grams: Double
    @State private var text = ""

    var body: some View {
        TextField("Grams", text: $text)
            .keyboardType(.decimalPad)
            .onAppear { text = NutrientParsing.format(grams) }
            .onChange(of: text) { _, newValue in
                guard let value = NutrientParsing.double(from: newValue) else { return }
                let clamped = min(max(value, 0), 5_000)
                if abs(clamped - grams) > 0.001 { grams = clamped }
            }
        Stepper(value: $grams, in: 0.5 ... 2_000, step: 0.5) {
            Text(RecipeFormatting.grams(grams)).monospacedDigit()
        }
        .onChange(of: grams) { _, newValue in
            let formatted = NutrientParsing.format(newValue)
            if NutrientParsing.double(from: text).map({ abs($0 - newValue) > 0.001 }) ?? true {
                text = formatted
            }
        }
    }
}

enum NutrientParsing {
    static func double(from text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = .decimal
        if let number = formatter.number(from: trimmed) {
            return number.doubleValue
        }
        return Double(trimmed.replacingOccurrences(of: ",", with: "."))
    }

    static func format(_ value: Double?) -> String {
        guard let value else { return "" }
        return value.formatted(.number.precision(.fractionLength(0...1)))
    }
}

extension String {
    var nilIfBlank: String? { isEmpty ? nil : self }
}
