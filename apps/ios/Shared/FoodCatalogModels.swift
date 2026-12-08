import Foundation

enum FoodCatalogSource: String, Codable, Sendable, Hashable {
    case openFoodFacts
    case usda
    case custom
    case gymbeam
}

struct FoodProduct: Identifiable, Sendable, Hashable {
    var id: String { "\(source.rawValue):\(code)" }
    let source: FoodCatalogSource
    let code: String
    let name: String
    let brand: String?
    let imageURL: URL?
    let nutriScore: String?
    let per100g: FoodNutrients
    var servingGrams: Double? = nil
    var servingLabel: String? = nil
    var dataType: String? = nil
    /// Same product line, used to group flavours that the name alone does not reveal.
    var lineID: String? = nil
    var flavorName: String? = nil
    /// Names in the other languages, so an English query still matches a Czech label and the other way around.
    var searchNames: String = ""

    var sourceTitle: String {
        switch source {
        case .openFoodFacts: L10n.text("Open Food Facts")
        case .usda: L10n.text("USDA FoodData Central")
        case .custom: L10n.text("Your food")
        case .gymbeam: L10n.text("GymBeam")
        }
    }

    func withPreferredImage(_ url: URL?) -> FoodProduct {
        guard url != imageURL else { return self }
        return FoodProduct(
            source: source,
            code: code,
            name: name,
            brand: brand,
            imageURL: url,
            nutriScore: nutriScore,
            per100g: per100g,
            servingGrams: servingGrams,
            servingLabel: servingLabel,
            dataType: dataType,
            lineID: lineID,
            flavorName: flavorName,
            searchNames: searchNames
        )
    }

    /// Keeps this food’s identity and measured nutrients, and fills a photo or blank nutrient from `other`.
    func borrowingDetails(from other: FoodProduct) -> FoodProduct {
        FoodProduct(
            source: source,
            code: code,
            name: name,
            brand: brand,
            imageURL: FoodImageURL.preferLargest(FoodImageURL.prefer(imageURL, over: other.imageURL)),
            nutriScore: nutriScore ?? other.nutriScore,
            per100g: per100g.fillingGaps(from: other.per100g),
            servingGrams: servingGrams ?? other.servingGrams,
            servingLabel: servingLabel ?? other.servingLabel,
            dataType: dataType ?? other.dataType,
            lineID: lineID ?? other.lineID,
            flavorName: flavorName ?? other.flavorName,
            searchNames: searchNames.isEmpty ? other.searchNames : searchNames
        )
    }
}

struct FoodSearchPage: Sendable {
    var foods: [FoodProduct]
    var packaged: [FoodProduct]
    var generic: [FoodProduct]

    init(foods: [FoodProduct] = [], packaged: [FoodProduct] = [], generic: [FoodProduct] = []) {
        self.packaged = packaged
        self.generic = generic
        self.foods = foods.isEmpty ? packaged + generic : foods
    }
}
