import ProtocolAcademyCore
import SwiftUI

/// Draws the advertising creative.
///
/// The app ships with `HouseAdRenderer`, which promotes the in-app purchase and needs
/// no third-party SDK — so the project builds, runs, and can be reviewed with no
/// external dependency and no tracking code. To serve a real network, implement this
/// and register it once at launch:
///
/// ```swift
/// AdRendererRegistry.shared.register(GoogleMobileAdsRenderer())
/// ```
///
/// See `Docs/ADS_INTEGRATION.md` for the walkthrough, including the privacy-manifest
/// and App Store Connect changes a network forces.
@MainActor
protocol AdRendering: AnyObject {
    func bannerView(for placement: AdPlacement, personalised: Bool) -> AnyView?
    func interstitialView(personalised: Bool, onDismiss: @escaping () -> Void) -> AnyView?
    func prepare(personalised: Bool)
}

@MainActor
final class AdRendererRegistry {
    static let shared = AdRendererRegistry()

    private(set) var renderer: AdRendering = HouseAdRenderer()

    private init() {}

    func register(_ renderer: AdRendering) { self.renderer = renderer }
}

/// Default renderer: first-party promotion of the paid upgrade.
@MainActor
final class HouseAdRenderer: AdRendering {

    struct Creative: Identifiable, Sendable {
        let id: String
        let headline: String
        let body: String
        let symbol: String
    }

    private let byPlacement: [AdPlacement: Creative] = [
        .catalogFeed: Creative(
            id: "library",
            headline: "17 more protocols waiting",
            body: "Kerberos, WireGuard, WebAuthn, SAML and more — with lessons and quizzes.",
            symbol: "lock.open.rotation"
        ),
        .protocolDetail: Creative(
            id: "pro",
            headline: "Academy Pro",
            body: "The full library plus an ad-free app, cheaper than buying both.",
            symbol: "sparkles"
        ),
        .progressDashboard: Creative(
            id: "adfree",
            headline: "Study without interruptions",
            body: "Remove every ad in the app with a single one-time purchase.",
            symbol: "rectangle.slash"
        ),
        .glossary: Creative(
            id: "tracks",
            headline: "Six guided tracks",
            body: "Work through the library in a sensible order instead of A to Z.",
            symbol: "map"
        ),
    ]

    func prepare(personalised: Bool) {}

    /// Deterministic per placement, so a redraw never swaps the creative under the user.
    func bannerView(for placement: AdPlacement, personalised: Bool) -> AnyView? {
        guard let creative = byPlacement[placement] else { return nil }
        return AnyView(HouseBannerCard(creative: creative))
    }

    func interstitialView(personalised: Bool, onDismiss: @escaping () -> Void) -> AnyView? {
        AnyView(HouseInterstitialView(onDismiss: onDismiss))
    }
}

/// Drop-in banner slot. Renders nothing at all once ads are paid off, so callers do
/// not need to guard the placement themselves.
struct AdBannerSlot: View {
    @Environment(AdModel.self) private var ads

    let placement: AdPlacement

    var body: some View {
        if ads.shouldShowBanner(at: placement),
           let creative = AdRendererRegistry.shared.renderer.bannerView(
               for: placement, personalised: ads.usesPersonalisedAds
           ) {
            creative.transition(.opacity)
        }
    }
}

struct HouseBannerCard: View {
    @Environment(\.showPaywall) private var showPaywall

    let creative: HouseAdRenderer.Creative

    var body: some View {
        Button { showPaywall() } label: {
            HStack(spacing: 12) {
                Image(systemName: creative.symbol)
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.accent.opacity(0.14)) }

                VStack(alignment: .leading, spacing: 2) {
                    Text(creative.headline)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(creative.body)
                        .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                .multilineTextAlignment(.leading)

                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold)).foregroundStyle(.tertiary)
            }
            .padding(12)
            .background { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemGroupedBackground)) }
            .overlay(alignment: .topTrailing) {
                // App Review requires advertising to be clearly distinguishable from
                // app content.
                Text("Ad")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(Color.secondary, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .padding(6)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Advertisement. \(creative.headline). \(creative.body)")
        .accessibilityHint("Opens upgrade options")
    }
}

/// Full-screen house interstitial shown between training modules.
///
/// The close control is full-size and available immediately — tiny or delayed close
/// buttons are a routine rejection.
struct HouseInterstitialView: View {
    @Environment(\.showPaywall) private var showPaywall

    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Theme.brand.ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()
                Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                    .font(.system(size: 64, weight: .light))
                    .foregroundStyle(.white)

                VStack(spacing: 10) {
                    Text("Keep the momentum going").font(.title2.bold()).foregroundStyle(.white)
                    Text("Academy Pro unlocks all 25 protocols, every track, and removes ads for good.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 32)

                Spacer()

                VStack(spacing: 12) {
                    Button {
                        onDismiss()
                        afterDismissal(showPaywall)
                    } label: {
                        Text("See upgrade options")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .foregroundStyle(Theme.gradientEnd)
                    }
                    Button("Continue studying", action: onDismiss)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.headline).foregroundStyle(.white)
                    .padding(12)
                    .background(.black.opacity(0.25), in: Circle())
            }
            .padding()
            .accessibilityLabel("Close advertisement")
        }
        .overlay(alignment: .topLeading) {
            Text("Ad")
                .font(.caption2.weight(.bold)).foregroundStyle(.white)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(.black.opacity(0.25), in: Capsule())
                .padding()
        }
    }
}
