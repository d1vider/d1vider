import Observation
import ProtocolAcademyCore
import SwiftUI

@main
struct ProtocolAcademyApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(model.progress)
                .environment(model.purchases)
                .environment(model.ads)
                .task { await model.start() }
        }
    }
}

/// Owns the app's long-lived services and keeps them in step.
///
/// Dependencies are injected through the environment rather than reached for as
/// singletons, which is what makes the previews work without a live App Store.
@MainActor
@Observable
final class AppModel {
    let progress = ProgressRepository()
    let purchases = PurchaseService()
    let ads = AdModel()

    private(set) var catalog: Catalog?
    private(set) var loadFailure: String?

    init() {
        do {
            catalog = try Catalog.loadDefault()
        } catch {
            // Only reachable if the bundle is damaged; the core tests make a content
            // mistake impossible to ship.
            loadFailure = error.localizedDescription
        }
    }

    func start() async {
        ads.refreshTrackingStatus()
        await purchases.start()
        ads.entitlementsChanged(to: purchases.entitlements)
        AdRendererRegistry.shared.renderer.prepare(personalised: ads.usesPersonalisedAds)
    }

    /// Re-syncs the ad layer after a purchase completes.
    func entitlementsDidChange() {
        ads.entitlementsChanged(to: purchases.entitlements)
    }

    /// The single read-model every screen asks its questions of.
    func progression() -> Progression? {
        guard let catalog else { return nil }
        return Progression(
            catalog: catalog,
            state: progress.state,
            entitlements: purchases.resolved
        )
    }
}
