import Foundation

/// Where a banner may appear. Placements are named so suppression rules live in one
/// place rather than being re-decided at each call site.
public enum AdPlacement: String, CaseIterable, Sendable {
    case catalogFeed
    case protocolDetail
    case progressDashboard
    /// Shown on the glossary list — the lightest-weight screen, so one banner is fine.
    case glossary
}

/// Decides whether advertising may be shown, and paces interstitials.
///
/// A pure value type with the clock passed in, which is the main change from the
/// previous version: pacing used `Date.now` internally, so the rate limit could only
/// be eyeballed. Every rule below is now covered by a test that controls time.
///
/// The rules exist because interstitials are the most common source of ad-related
/// App Review rejections:
///   * nothing at all once the ad-free entitlement is held;
///   * never during a lesson or quiz — only after a module ends;
///   * nothing until the learner has finished `warmupModules`;
///   * at most one interstitial per `minimumInterstitialGap`;
///   * non-personalised unless the learner opts in *and* ATT is authorised.
public struct AdPolicy: Sendable, Equatable {

    public struct Configuration: Sendable, Equatable {
        public var warmupModules: Int
        public var minimumInterstitialGap: TimeInterval

        public init(warmupModules: Int = 2, minimumInterstitialGap: TimeInterval = 180) {
            self.warmupModules = warmupModules
            self.minimumInterstitialGap = minimumInterstitialGap
        }

        public static let standard = Configuration()
    }

    public let configuration: Configuration

    /// Nil means the entitlement state is not known yet. Treated as "no ads" so a
    /// paying customer never sees one flash up during launch.
    public var entitlements: EntitlementSet?
    public var personalisationOptIn: Bool
    /// Mirrors ATTrackingManager; injected so this type stays platform-independent.
    public var trackingAuthorised: Bool

    public private(set) var completedModules: Int
    public private(set) var lastInterstitial: Date?

    public init(
        configuration: Configuration = .standard,
        entitlements: EntitlementSet? = nil,
        personalisationOptIn: Bool = false,
        trackingAuthorised: Bool = false,
        completedModules: Int = 0,
        lastInterstitial: Date? = nil
    ) {
        self.configuration = configuration
        self.entitlements = entitlements
        self.personalisationOptIn = personalisationOptIn
        self.trackingAuthorised = trackingAuthorised
        self.completedModules = completedModules
        self.lastInterstitial = lastInterstitial
    }

    /// False while entitlements are unknown, and false once ads are paid off.
    public var isAdvertisingEnabled: Bool {
        guard let entitlements else { return false }
        return !entitlements.hasAdFree
    }

    /// Both the in-app opt-in and the system permission are required.
    public var usesPersonalisedAds: Bool {
        personalisationOptIn && trackingAuthorised
    }

    public func shouldShowBanner(at placement: AdPlacement) -> Bool {
        isAdvertisingEnabled
    }

    /// Records a finished training module and reports whether an interstitial is due.
    @discardableResult
    public mutating func moduleCompleted(at date: Date) -> Bool {
        completedModules += 1

        guard isAdvertisingEnabled else { return false }
        guard completedModules > configuration.warmupModules else { return false }
        if let last = lastInterstitial,
           date.timeIntervalSince(last) < configuration.minimumInterstitialGap {
            return false
        }

        lastInterstitial = date
        return true
    }
}
