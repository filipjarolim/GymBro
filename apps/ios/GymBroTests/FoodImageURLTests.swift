import Foundation
import Testing
@testable import GymBro

struct FoodImageURLTests {
    @Test func prefersFullOverSmallOpenFoodFactsDerivatives() {
        let small = URL(string: "https://images.openfoodfacts.org/images/products/1/front_en.4.200.jpg")!
        let mid = URL(string: "https://images.openfoodfacts.org/images/products/1/front_en.4.400.jpg")!
        let full = URL(string: "https://images.openfoodfacts.org/images/products/1/front_en.4.full.jpg")!
        #expect(FoodImageURL.quality(of: full) > FoodImageURL.quality(of: mid))
        #expect(FoodImageURL.best(from: [small, mid, full]) == full)
    }

    @Test func thumbCandidatesPrefer200Then400ThenOriginal() {
        let mid = URL(string: "https://images.openfoodfacts.org/images/products/1/front.400.jpg")!
        let thumbs = FoodImageURL.loadCandidates(for: mid, kind: .thumb)
        #expect(thumbs.count >= 2)
        #expect(thumbs[0].absoluteString.contains(".200.") == true)
        #expect(thumbs.contains(where: { $0.absoluteString.contains(".400.") }))
    }

    @Test func heroCandidatesPrefer400WithFallbacks() {
        let mid = URL(string: "https://images.openfoodfacts.org/images/products/1/front.200.jpg")!
        let heroes = FoodImageURL.loadCandidates(for: mid, kind: .hero)
        #expect(heroes.count >= 2)
        #expect(heroes[0].absoluteString.contains(".400.") == true)
        #expect(heroes.contains(where: { $0.absoluteString.contains(".200.") }))
    }

    @Test func nonOpenFoodFactsURLsStayIntactAsFallback() {
        let gym = URL(string: "https://cdn.gymbeam.com/media/catalog/product/w/h/whey.jpg")!
        let thumbs = FoodImageURL.loadCandidates(for: gym, kind: .thumb)
        #expect(thumbs.contains(gym))
    }
}
