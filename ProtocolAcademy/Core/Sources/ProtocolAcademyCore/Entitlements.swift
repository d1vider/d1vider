import Foundation

/// A capability the learner has unlocked.
///
/// Kept separate from products so a future bundle, promotion, or free-weekend can
/// grant the same capability without touching any call site that checks for it.
public enum Entitlement: String, Codable, Hashable, CaseIterable, Sendable {
    case adFree
    case fullLibrary
}

/// Products as configured in App Store Connect.
///
/// No StoreKit import here on purpose: what a product *grants* is a business rule and
/// should be testable on any platform. The StoreKit plumbing lives in the app target
/// and does nothing but turn verified transactions into these identifiers.
public enum StoreProductID: String, CaseIterable, Sendable {
    case removeAds = "com.d1vider.protocolacademy.removeads"
    case fullLibrary = "com.d1vider.protocolacademy.fulllibrary"
    case pro = "com.d1vider.protocolacademy.pro"

    /// Paywall order; the bundle is last because it is the recommended option.
    public static var displayOrder: [StoreProductID] { [.removeAds, .fullLibrary, .pro] }

    public var grants: Set<Entitlement> {
        switch self {
        case .removeAds: [.adFree]
        case .fullLibrary: [.fullLibrary]
        case .pro: [.adFree, .fullLibrary]
        }
    }

    /// Used when App Store metadata cannot be fetched.
    public var fallbackTitle: String {
        switch self {
        case .removeAds: "Remove Ads"
        case .fullLibrary: "Full Protocol Library"
        case .pro: "Academy Pro"
        }
    }

    public var marketingDescription: String {
        switch self {
        case .removeAds:
            "Hide every banner and promo card. Your progress and unlocked content stay exactly as they are."
        case .fullLibrary:
            "Unlock all 25 protocols — full breakdowns, guided lessons, quizzes, and every learning track."
        case .pro:
            "Everything in one purchase: the complete library, all training, all tracks, and no ads."
        }
    }

    public var benefits: [String] {
        switch self {
        case .removeAds:
            ["No banner ads anywhere in the app",
             "No promotional cards between protocols",
             "One-time purchase, restorable"]
        case .fullLibrary:
            ["All 25 protocols unlocked",
             "75 guided lessons and 75 explained quiz questions",
             "All 6 learning tracks",
             "One-time purchase, restorable"]
        case .pro:
            ["Everything in the full library",
             "Completely ad-free",
             "Cheaper than buying both separately",
             "One-time purchase, restorable"]
        }
    }
}

/// One purchasable row, ready to render.
///
/// The paywall takes these rather than StoreKit `Product` values so the view layer
/// does not depend on StoreKit at all: it makes the screen previewable, keeps the
/// copy testable here in the core, and means a missing price is an explicit `nil`
/// rather than an accident.
public struct DisplayProduct: Identifiable, Hashable, Sendable {
    public let id: StoreProductID
    public let title: String
    public let detail: String
    /// Localised price from the App Store, or nil when it could not be fetched.
    public let price: String?

    public init(id: StoreProductID, title: String? = nil, detail: String? = nil, price: String?) {
        self.id = id
        self.title = title ?? id.fallbackTitle
        self.detail = detail ?? id.marketingDescription
        self.price = price
    }

    public var benefits: [String] { id.benefits }
    /// Nothing can be bought without a price to show the user first.
    public var isPurchasable: Bool { price != nil }
}

/// What the learner currently owns.
public struct EntitlementSet: Hashable, Sendable {
    public private(set) var values: Set<Entitlement>

    public static let empty = EntitlementSet([])
    public static let everything = EntitlementSet(Set(Entitlement.allCases))

    public init(_ values: Set<Entitlement> = []) { self.values = values }

    /// Derives entitlements from the set of products the App Store says are owned.
    public init(owning products: Set<StoreProductID>) {
        self.values = products.reduce(into: Set<Entitlement>()) { $0.formUnion($1.grants) }
    }

    public var hasAdFree: Bool { values.contains(.adFree) }
    public var hasFullLibrary: Bool { values.contains(.fullLibrary) }
    public var ownsEverything: Bool { hasAdFree && hasFullLibrary }

    public func canAccess(_ entry: SecurityProtocol) -> Bool {
        entry.tier == .free || hasFullLibrary
    }

    /// True when the learner already holds everything this product would grant, so
    /// the paywall shows it as owned rather than offering a redundant purchase.
    public func isRedundant(_ product: StoreProductID) -> Bool {
        product.grants.isSubset(of: values)
    }
}
