import Foundation
import Testing
@testable import ProtocolAcademyCore

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private func day(_ n: Double) -> Date { t0.addingTimeInterval(n * 86_400) }

@Suite("Entitlements")
struct EntitlementTests {

    @Test("Each product grants what it says")
    func grants() {
        #expect(StoreProductID.removeAds.grants == [.adFree])
        #expect(StoreProductID.fullLibrary.grants == [.fullLibrary])
        #expect(StoreProductID.pro.grants == [.adFree, .fullLibrary])
    }

    @Test("The bundle supersedes both individual products")
    func bundle() {
        let pro = StoreProductID.pro.grants
        #expect(StoreProductID.removeAds.grants.isSubset(of: pro))
        #expect(StoreProductID.fullLibrary.grants.isSubset(of: pro))
    }

    @Test("Ownership maps to capabilities")
    func derivation() {
        #expect(EntitlementSet(owning: []).values.isEmpty)
        #expect(EntitlementSet(owning: [.removeAds]).hasAdFree)
        #expect(!EntitlementSet(owning: [.removeAds]).hasFullLibrary)
        #expect(EntitlementSet(owning: [.pro]).ownsEverything)
        #expect(EntitlementSet(owning: [.removeAds, .fullLibrary]).ownsEverything)
    }

    @Test("Owning the bundle makes the single products redundant")
    func redundancy() {
        let pro = EntitlementSet(owning: [.pro])
        #expect(pro.isRedundant(.removeAds))
        #expect(pro.isRedundant(.fullLibrary))
        #expect(pro.isRedundant(.pro))

        let none = EntitlementSet.empty
        #expect(!none.isRedundant(.removeAds))
        #expect(!none.isRedundant(.pro))
    }

    @Test("Access follows the library entitlement, not the ad one")
    func access() throws {
        let catalog = CatalogTests.catalog
        let free = try #require(catalog.freeProtocols.first)
        let paid = try #require(catalog.premiumProtocols.first)

        #expect(EntitlementSet.empty.canAccess(free))
        #expect(!EntitlementSet.empty.canAccess(paid))
        #expect(!EntitlementSet(owning: [.removeAds]).canAccess(paid),
                "removing ads must not unlock content")
        #expect(EntitlementSet(owning: [.fullLibrary]).canAccess(paid))
        #expect(EntitlementSet(owning: [.pro]).canAccess(paid))
    }

    @Test("A display row falls back to built-in copy when the App Store is silent")
    func displayProductFallback() {
        let offline = DisplayProduct(id: .pro, price: nil)
        #expect(offline.title == StoreProductID.pro.fallbackTitle)
        #expect(offline.detail == StoreProductID.pro.marketingDescription)
        #expect(offline.benefits == StoreProductID.pro.benefits)
        #expect(!offline.isPurchasable, "nothing may be bought without showing a price first")

        let live = DisplayProduct(id: .pro, title: "Academy Pro", detail: "Store copy", price: "£5.99")
        #expect(live.title == "Academy Pro")
        #expect(live.detail == "Store copy")
        #expect(live.isPurchasable)
    }

    @Test("Every product has complete paywall copy")
    func copy() {
        for id in StoreProductID.allCases {
            #expect(!id.fallbackTitle.isEmpty)
            #expect(id.marketingDescription.count > 40)
            #expect(id.benefits.count >= 3)
        }
        #expect(Set(StoreProductID.displayOrder) == Set(StoreProductID.allCases))
        #expect(StoreProductID.displayOrder.last == .pro)
    }
}

@Suite("Ad policy")
struct AdPolicyTests {

    private func policy(owning products: Set<StoreProductID> = []) -> AdPolicy {
        AdPolicy(entitlements: EntitlementSet(owning: products))
    }

    @Test("Unknown entitlements mean no ads")
    func failsClosed() {
        // During launch the App Store has not answered yet. Showing a banner to
        // someone who already paid to remove them is the worse error.
        let policy = AdPolicy(entitlements: nil)
        #expect(!policy.isAdvertisingEnabled)
        #expect(!policy.shouldShowBanner(at: .catalogFeed))
    }

    @Test("Free users see banners in every placement", arguments: AdPlacement.allCases)
    func banners(placement: AdPlacement) {
        #expect(policy().shouldShowBanner(at: placement))
    }

    @Test("Paying for ad removal silences every placement", arguments: AdPlacement.allCases)
    func adFree(placement: AdPlacement) {
        #expect(!policy(owning: [.removeAds]).shouldShowBanner(at: placement))
        #expect(!policy(owning: [.pro]).shouldShowBanner(at: placement))
    }

    @Test("Buying only the library still shows ads")
    func libraryOnly() {
        #expect(policy(owning: [.fullLibrary]).shouldShowBanner(at: .catalogFeed))
    }

    @Test("No interstitial during the warm-up")
    func warmup() {
        var policy = policy()
        for i in 1...AdPolicy.Configuration.standard.warmupModules {
            let shown = policy.moduleCompleted(at: day(Double(i)))
            #expect(!shown, "module \(i) should be quiet")
        }
        #expect(policy.lastInterstitial == nil)
    }

    @Test("First interstitial lands after the warm-up")
    func firstInterstitial() {
        var policy = policy()
        let warmup = AdPolicy.Configuration.standard.warmupModules
        for i in 1...warmup { _ = policy.moduleCompleted(at: day(Double(i))) }

        let shown = policy.moduleCompleted(at: day(Double(warmup + 1)))
        #expect(shown)
        #expect(policy.lastInterstitial == day(Double(warmup + 1)))
    }

    @Test("A second interstitial inside the gap is suppressed")
    func rateLimited() {
        var policy = policy()
        let warmup = AdPolicy.Configuration.standard.warmupModules
        for i in 1...warmup { _ = policy.moduleCompleted(at: t0.addingTimeInterval(Double(i))) }

        let shownAt = t0.addingTimeInterval(Double(warmup) + 1)
        let first = policy.moduleCompleted(at: shownAt)
        #expect(first)
        // 179 seconds later: still inside the three-minute gap.
        let second = policy.moduleCompleted(at: shownAt.addingTimeInterval(179))
        #expect(!second)
        #expect(policy.lastInterstitial == shownAt, "a suppressed ad must not restart the clock")
    }

    @Test("Once the gap has elapsed another interstitial is allowed")
    func gapElapsed() {
        var policy = policy()
        let warmup = AdPolicy.Configuration.standard.warmupModules
        for i in 1...warmup { _ = policy.moduleCompleted(at: t0.addingTimeInterval(Double(i))) }

        let firstAt = t0.addingTimeInterval(Double(warmup) + 1)
        let first = policy.moduleCompleted(at: firstAt)
        #expect(first)
        let second = policy.moduleCompleted(at: firstAt.addingTimeInterval(181))
        #expect(second)
    }

    @Test("Ad-free users never get an interstitial, however many modules they finish")
    func neverForPayers() {
        var policy = policy(owning: [.pro])
        for i in 1...20 {
            let shown = policy.moduleCompleted(at: day(Double(i)))
            #expect(!shown)
        }
        #expect(policy.completedModules == 20, "completions are still counted for progress")
        #expect(policy.lastInterstitial == nil)
    }

    @Test("Personalisation needs both the opt-in and the system permission")
    func personalisation() {
        var policy = policy()
        #expect(!policy.usesPersonalisedAds)

        policy.personalisationOptIn = true
        #expect(!policy.usesPersonalisedAds, "opting in is not enough while ATT is denied")

        policy.trackingAuthorised = true
        #expect(policy.usesPersonalisedAds)

        policy.personalisationOptIn = false
        #expect(!policy.usesPersonalisedAds, "ATT alone is not consent either")
    }
}
