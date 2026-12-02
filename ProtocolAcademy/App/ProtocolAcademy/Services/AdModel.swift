import Foundation
import Observation
import ProtocolAcademyCore
#if canImport(AppTrackingTransparency)
import AppTrackingTransparency
#endif

/// Observable wrapper around the pure `AdPolicy` value from the core.
///
/// The policy itself — warm-up, rate limiting, personalisation gating — is tested in
/// `PolicyTests` with a controlled clock. This type only holds the current value,
/// feeds it the real clock and the real ATT status, and publishes changes.
@MainActor
@Observable
final class AdModel {
    private static let personalisationKey = "ads.personalisationOptIn"

    private let defaults: UserDefaults
    private(set) var policy: AdPolicy

    /// Set when an interstitial should be presented; the root view observes it.
    var pendingInterstitial: Interstitial?

    struct Interstitial: Identifiable, Equatable {
        let id = UUID()
        let afterProtocolID: String
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.policy = AdPolicy(
            personalisationOptIn: defaults.bool(forKey: Self.personalisationKey),
            trackingAuthorised: TrackingAuthorization.current.allowsPersonalisedAds
        )
    }

    // MARK: - Inputs

    func entitlementsChanged(to entitlements: EntitlementSet?) {
        policy.entitlements = entitlements
        if entitlements?.hasAdFree == true { pendingInterstitial = nil }
    }

    func refreshTrackingStatus() {
        policy.trackingAuthorised = TrackingAuthorization.current.allowsPersonalisedAds
    }

    // MARK: - Queries

    var isAdvertisingEnabled: Bool { policy.isAdvertisingEnabled }
    var usesPersonalisedAds: Bool { policy.usesPersonalisedAds }
    var personalisationOptIn: Bool { policy.personalisationOptIn }

    func shouldShowBanner(at placement: AdPlacement) -> Bool {
        policy.shouldShowBanner(at: placement)
    }

    // MARK: - Events

    /// Called once a training module is finished and its screen has closed.
    func trainingModuleCompleted(protocolID: String, now: Date = .now) {
        if policy.moduleCompleted(at: now) {
            pendingInterstitial = Interstitial(afterProtocolID: protocolID)
        }
    }

    func dismissInterstitial() { pendingInterstitial = nil }

    // MARK: - Personalisation

    /// Turns personalisation on, asking for ATT first if the prompt is unanswered.
    func enablePersonalisation() async {
        var status = TrackingAuthorization.current
        if status == .notDetermined {
            status = await TrackingAuthorization.request()
        }
        policy.trackingAuthorised = status.allowsPersonalisedAds
        setOptIn(status.allowsPersonalisedAds)
    }

    func disablePersonalisation() { setOptIn(false) }

    private func setOptIn(_ value: Bool) {
        policy.personalisationOptIn = value
        defaults.set(value, forKey: Self.personalisationKey)
    }
}

/// Thin wrapper over App Tracking Transparency.
///
/// The app defaults to non-personalised advertising, which needs no IDFA and no
/// prompt. ATT is requested only if the user turns personalisation on in Settings —
/// prompting at launch, before the user has any context, is a routine 5.1.2 rejection.
@MainActor
enum TrackingAuthorization {

    enum Status: String, Sendable {
        case notDetermined, restricted, denied, authorized, unavailable

        var allowsPersonalisedAds: Bool { self == .authorized }
    }

    static var current: Status {
        #if canImport(AppTrackingTransparency)
        switch ATTrackingManager.trackingAuthorizationStatus {
        case .notDetermined: .notDetermined
        case .restricted: .restricted
        case .denied: .denied
        case .authorized: .authorized
        @unknown default: .unavailable
        }
        #else
        .unavailable
        #endif
    }

    @discardableResult
    static func request() async -> Status {
        #if canImport(AppTrackingTransparency)
        _ = await ATTrackingManager.requestTrackingAuthorization()
        return current
        #else
        return .unavailable
        #endif
    }
}
