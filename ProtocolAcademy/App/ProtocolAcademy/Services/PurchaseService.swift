import Foundation
import Observation
import ProtocolAcademyCore
import StoreKit

/// Everything that touches the App Store.
///
/// Its whole job is to turn verified StoreKit transactions into an `EntitlementSet`
/// from the core. The rules about what a purchase unlocks live in the core and are
/// unit-tested there; nothing in this file decides policy.
@MainActor
@Observable
final class PurchaseService {

    enum Outcome: Equatable {
        case success
        /// Ask to Buy or bank authentication — the transaction arrives later.
        case pending
        case cancelled
    }

    enum Failure: LocalizedError {
        case productUnavailable
        case failedVerification
        case other(String)

        var errorDescription: String? {
            switch self {
            case .productUnavailable:
                "That item isn't available from the App Store right now. Please try again in a moment."
            case .failedVerification:
                "The App Store could not verify this purchase. Nothing was unlocked and you have not been charged."
            case .other(let message):
                message
            }
        }
    }

    private(set) var products: [Product] = []
    /// Nil until the first entitlement check completes. `AdPolicy` treats nil as
    /// "assume paid" so a banner never flashes past a paying customer at launch.
    private(set) var entitlements: EntitlementSet?
    private(set) var ownedProductIDs: Set<StoreProductID> = []
    private(set) var isLoadingProducts = false
    private(set) var isRestoring = false
    private(set) var purchasingProductID: StoreProductID?

    var lastFailure: Failure?

    private var updatesTask: Task<Void, Never>?

    /// Resolved entitlements, treating "not yet known" as "owns nothing" for display.
    var resolved: EntitlementSet { entitlements ?? .empty }

    init() {
        // Listening starts before any purchase can happen, so a transaction approved
        // outside the app — Ask to Buy, a redemption, a family share — is never missed.
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                await self.ingest(update)
            }
        }
    }

    // No deinit: a nonisolated deinit cannot touch a @MainActor property, and it is
    // not needed. The listener holds only a weak reference, so if this object is ever
    // released the loop sees nil and returns on the next transaction. In practice it
    // lives for the lifetime of the app.

    func start() async {
        await refreshEntitlements()
        await loadProducts()
    }

    // MARK: - Products

    func loadProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }

        do {
            let fetched = try await Product.products(for: StoreProductID.allCases.map(\.rawValue))
            let order = StoreProductID.displayOrder.map(\.rawValue)
            products = fetched.sorted {
                (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max)
            }
        } catch {
            // Deliberately not an alert: the paywall still describes the products and
            // offers a retry, with the buy buttons disabled because there is no price.
            products = []
        }
    }

    func product(for id: StoreProductID) -> Product? {
        products.first { $0.id == id.rawValue }
    }

    /// Rows for the paywall, in display order, whether or not the App Store answered.
    var displayProducts: [DisplayProduct] {
        #if DEBUG
        if Self.isStorePreviewEnabled { return Self.previewProducts }
        #endif
        return StoreProductID.displayOrder.map { id in
            let storeKitProduct = product(for: id)
            return DisplayProduct(
                id: id,
                title: storeKitProduct?.displayName,
                detail: storeKitProduct?.description,
                price: storeKitProduct?.displayPrice
            )
        }
    }

    #if DEBUG
    /// `xcodebuild test` does not propagate the scheme's StoreKit configuration to
    /// the app under test, so every CI screenshot of the paywall would otherwise show
    /// the no-price fallback. This supplies representative prices when the UI tests
    /// ask for it. Compiled out of release builds entirely.
    static var isStorePreviewEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("-store-preview")
    }

    private static let previewProducts: [DisplayProduct] = [
        DisplayProduct(id: .removeAds, price: "$1.99"),
        DisplayProduct(id: .fullLibrary, price: "$4.99"),
        DisplayProduct(id: .pro, price: "$5.99"),
    ]
    #endif

    // MARK: - Buying

    @discardableResult
    func purchase(_ id: StoreProductID) async -> Outcome? {
        guard let product = product(for: id) else {
            lastFailure = .productUnavailable
            return nil
        }
        guard purchasingProductID == nil else { return nil }

        purchasingProductID = id
        defer { purchasingProductID = nil }

        do {
            switch try await product.purchase() {
            case .success(let verification):
                await ingest(verification)
                return .success
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return nil
            }
        } catch {
            lastFailure = .other(error.localizedDescription)
            return nil
        }
    }

    /// Required by App Review for non-consumables, and must work with no account.
    func restore() async {
        guard !isRestoring else { return }
        isRestoring = true
        defer { isRestoring = false }

        do {
            try await AppStore.sync()
        } catch {
            lastFailure = .other(error.localizedDescription)
        }
        await refreshEntitlements()
    }

    // MARK: - Entitlements

    func refreshEntitlements() async {
        var owned: Set<StoreProductID> = []

        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard transaction.revocationDate == nil else { continue }
            guard let id = StoreProductID(rawValue: transaction.productID) else { continue }
            owned.insert(id)
        }

        ownedProductIDs = owned
        entitlements = EntitlementSet(owning: owned)
    }

    private func ingest(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else {
            lastFailure = .failedVerification
            return
        }
        await refreshEntitlements()
        // Without finishing, the App Store replays this transaction on every launch.
        await transaction.finish()
    }
}
