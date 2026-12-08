import Foundation
import StoreKit

enum StoreKitServiceError: LocalizedError, Sendable {
    case notConfigured
    case productUnavailable
    case purchaseFailed(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            L10n.text("Subscriptions aren’t available yet.")
        case .productUnavailable:
            L10n.text("That plan isn’t available right now.")
        case .purchaseFailed(let message):
            message
        }
    }
}

/// StoreKit 2 wrapper. Purchases stay disabled until App Store products go live.
@MainActor
final class StoreKitService {
    static let shared = StoreKitService()

    private(set) var products: [Product] = []
    private(set) var lastError: String?

    var isConfigured: Bool { false }

    func loadProducts() async throws -> [Product] {
        guard isConfigured else { throw StoreKitServiceError.notConfigured }
        let loaded = try await Product.products(for: GymBroManifest.Product.all)
        products = loaded.sorted { $0.price < $1.price }
        return products
    }

    func purchase(_ product: Product) async throws -> Transaction {
        guard isConfigured else { throw StoreKitServiceError.notConfigured }
        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            await transaction.finish()
            return transaction
        case .userCancelled:
            throw StoreKitServiceError.purchaseFailed(L10n.text("Purchase canceled."))
        case .pending:
            throw StoreKitServiceError.purchaseFailed(L10n.text("Purchase is pending approval."))
        @unknown default:
            throw StoreKitServiceError.purchaseFailed(L10n.text("Purchase failed."))
        }
    }

    func restore() async throws {
        guard isConfigured else { throw StoreKitServiceError.notConfigured }
        try await AppStore.sync()
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreKitServiceError.purchaseFailed(L10n.text("Couldn’t verify the purchase."))
        case .verified(let safe):
            return safe
        }
    }
}
