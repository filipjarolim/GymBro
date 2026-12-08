import Foundation

struct OFFSearchResponse: Decodable {
    let hits: [Lossy<OFFProduct>]?
    let products: [Lossy<OFFProduct>]?

    var items: [OFFProduct] {
        (hits ?? products ?? []).compactMap(\.value)
    }
}

struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        value = try? container.decode(Value.self)
    }
}

struct OFFProductWrapper: Decodable {
    let product: OFFProduct?
}

struct OFFProduct: Decodable {
    let code: String
    let productName: String?
    let productNameEn: String?
    let productNameCs: String?
    let brands: String?
    let imageFrontSmallURL: String?
    let imageFrontURL: String?
    let imageURL: String?
    let nutriScore: String?
    let nutritionDataPer: String?
    let servingSize: String?
    let servingQuantity: Double?
    let nutriments: LooseNutriments?

    enum CodingKeys: String, CodingKey {
        case code
        case productName = "product_name"
        case productNameEn = "product_name_en"
        case productNameCs = "product_name_cs"
        case brands
        case imageFrontSmallURL = "image_front_small_url"
        case imageFrontURL = "image_front_url"
        case imageURL = "image_url"
        case nutriScore = "nutriscore_grade"
        case nutritionDataPer = "nutrition_data_per"
        case servingSize = "serving_size"
        case servingQuantity = "serving_quantity"
        case nutriments
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let stringCode = try? container.decode(String.self, forKey: .code) {
            code = stringCode
        } else if let numberCode = try? container.decode(Int.self, forKey: .code) {
            code = String(numberCode)
        } else {
            throw DecodingError.dataCorruptedError(forKey: .code, in: container, debugDescription: "Missing code")
        }
        productName = try? container.decode(String.self, forKey: .productName)
        productNameEn = try? container.decode(String.self, forKey: .productNameEn)
        productNameCs = try? container.decode(String.self, forKey: .productNameCs)
        if let brand = try? container.decode(String.self, forKey: .brands) {
            brands = brand
        } else if let list = try? container.decode([String].self, forKey: .brands) {
            brands = list.joined(separator: ", ")
        } else {
            brands = nil
        }
        imageFrontSmallURL = try? container.decode(String.self, forKey: .imageFrontSmallURL)
        imageFrontURL = try? container.decode(String.self, forKey: .imageFrontURL)
        imageURL = try? container.decode(String.self, forKey: .imageURL)
        nutriScore = try? container.decode(String.self, forKey: .nutriScore)
        nutritionDataPer = try? container.decode(String.self, forKey: .nutritionDataPer)
        servingSize = try? container.decode(String.self, forKey: .servingSize)
        servingQuantity = Self.flexibleDouble(in: container, for: .servingQuantity)
        nutriments = try? container.decode(LooseNutriments.self, forKey: .nutriments)
    }

    func asProduct() -> FoodProduct? {
        let chosen = FoodCatalogLogic.preferredName(
            localized: productNameCs,
            english: productNameEn,
            generic: productName,
            languageCode: AppLanguageController.resolvedCode
        )
        let name = chosen.name
        guard name.count >= 2, name.contains(where: \.isLetter) else { return nil }
        let brand = brands?.trimmingCharacters(in: .whitespacesAndNewlines)
        let serving = parsedServing()
        return FoodProduct(
            source: .openFoodFacts,
            code: code,
            name: name,
            brand: brand?.isEmpty == false ? brand : nil,
            imageURL: FoodImageURL.preferLargest(
                FoodImageURL.best(from: [
                    Self.httpURL(from: [imageFrontURL]),
                    Self.httpURL(from: [imageURL]),
                    Self.httpURL(from: [imageFrontSmallURL]),
                ])
            ),
            nutriScore: nutriScore?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty?.uppercased(),
            per100g: nutriments?.nutrients(dataPer: nutritionDataPer) ?? FoodNutrients(),
            servingGrams: serving.grams,
            servingLabel: serving.label,
            searchNames: chosen.searchNames
        )
    }

    private func parsedServing() -> (grams: Double?, label: String?) {
        let label = servingSize?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        var grams = servingQuantity
        if grams == nil, let label {
            grams = Self.grams(in: label)
        }
        if let grams, grams < 1 || grams > 1500 { return (nil, label) }
        return (grams, label)
    }

    private static func flexibleDouble(in container: KeyedDecodingContainer<CodingKeys>, for key: CodingKeys) -> Double? {
        if let value = try? container.decode(Double.self, forKey: key) { return value }
        if let value = try? container.decode(String.self, forKey: key) {
            return Double(value.replacingOccurrences(of: ",", with: "."))
        }
        return nil
    }

    private static func httpURL(from candidates: [String?]) -> URL? {
        for candidate in candidates {
            let trimmed = candidate?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !trimmed.isEmpty else { continue }
            let absolute: String
            if trimmed.hasPrefix("//") {
                absolute = "https:" + trimmed
            } else if trimmed.hasPrefix("/") {
                absolute = "https://images.openfoodfacts.org" + trimmed
            } else {
                absolute = trimmed
            }
            let encoded = absolute.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? absolute
            guard let url = URL(string: absolute) ?? URL(string: encoded),
                  url.scheme == "https" || url.scheme == "http"
            else { continue }
            return url
        }
        return nil
    }

    private static func grams(in text: String) -> Double? {
        guard let regex = try? NSRegularExpression(
            pattern: #"(\d+(?:[.,]\d+)?)\s*(kg|mg|ml|cl|oz|lbs|lb|g|l)\b"#,
            options: [.caseInsensitive]
        ) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let numberRange = Range(match.range(at: 1), in: text),
              let unitRange = Range(match.range(at: 2), in: text),
              var number = Double(text[numberRange].replacingOccurrences(of: ",", with: "."))
        else { return nil }
        switch text[unitRange].lowercased() {
        case "kg": number *= 1000
        case "mg": number /= 1000
        case "l": number *= 1000
        case "cl": number *= 10
        case "oz": number *= 28.3495
        case "lb", "lbs": number *= 453.592
        default: break
        }
        return number
    }
}

struct LooseNutriments: Decodable {
    var per100g = FoodNutrients()
    var plain = FoodNutrients()

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: FlexKey.self)
        per100g = FoodNutrients(
            calories: container.number("energy-kcal_100g")
                ?? container.kilojoulesAsKcal("energy-kj_100g")
                ?? container.kilojoulesAsKcal("energy_100g"),
            protein: container.number("proteins_100g"),
            carbs: container.number("carbohydrates_100g"),
            fat: container.number("fat_100g"),
            saturatedFat: container.number("saturated-fat_100g"),
            sugars: container.number("sugars_100g"),
            fiber: container.number("fiber_100g"),
            salt: container.number("salt_100g") ?? container.sodiumAsSalt("sodium_100g")
        )
        plain = FoodNutrients(
            calories: container.number("energy-kcal")
                ?? container.number("energy-kcal_value")
                ?? container.kilojoulesAsKcal("energy-kj")
                ?? container.kilojoulesAsKcal("energy"),
            protein: container.number("proteins"),
            carbs: container.number("carbohydrates"),
            fat: container.number("fat"),
            saturatedFat: container.number("saturated-fat"),
            sugars: container.number("sugars"),
            fiber: container.number("fiber"),
            salt: container.number("salt") ?? container.sodiumAsSalt("sodium")
        )
    }

    func nutrients(dataPer: String?) -> FoodNutrients {
        let basis = dataPer?.lowercased() ?? ""
        if basis.contains("serving"), !basis.contains("100") {
            return per100g
        }
        return per100g.fillingGaps(from: plain)
    }
}

struct FlexKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

extension KeyedDecodingContainer where Key == FlexKey {
    func number(_ name: String) -> Double? {
        guard let key = FlexKey(stringValue: name), contains(key) else { return nil }
        if let value = try? decode(Double.self, forKey: key) { return value }
        if let value = try? decode(String.self, forKey: key) { return Double(value) }
        return nil
    }

    func kilojoulesAsKcal(_ name: String) -> Double? {
        guard let kj = number(name) else { return nil }
        return kj / 4.184
    }

    func sodiumAsSalt(_ name: String) -> Double? {
        guard let sodium = number(name) else { return nil }
        return (sodium * 2.5) / 1000
    }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
