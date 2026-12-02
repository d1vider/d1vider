# Wiring up a real ad network

## What ships here

Ad **surfaces, policy, and pacing** — but no third-party ad SDK. `HouseAdRenderer`
fills every placement with a first-party promotion of the in-app purchase, so the
project builds and runs with zero external dependencies and no tracking code, and the
ad layout can be reviewed without a network account.

That is deliberate. Linking an ad SDK changes the privacy manifest, the App Store
privacy answers, and the dependency graph — decisions to make against a specific
network, not guesses baked into a template.

## The integration point

One protocol, in `App/ProtocolAcademy/Features/AdViews.swift`:

```swift
@MainActor
protocol AdRendering: AnyObject {
    func bannerView(for placement: AdPlacement, personalised: Bool) -> AnyView?
    func interstitialView(personalised: Bool, onDismiss: @escaping () -> Void) -> AnyView?
    func prepare(personalised: Bool)
}
```

Implement it and register once, in `AppModel.start()`:

```swift
AdRendererRegistry.shared.register(GoogleMobileAdsRenderer())
```

Nothing else changes. `AdPolicy` in the core still decides *whether* an ad may show;
the renderer only decides *what is drawn*.

## Google AdMob

1. **Add the SDK.** *File ▸ Add Package Dependencies* →
   `https://github.com/googleads/swift-package-manager-google-mobile-ads`, added to
   the `ProtocolAcademy` target.

2. **App ID in `Config/Info.plist`:**

   ```xml
   <key>GADApplicationIdentifier</key>
   <string>ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY</string>
   ```

3. **`SKAdNetworkItems`.** Copy the current list from Google's documentation, not from
   a blog post — it changes, and a stale list silently costs you attribution.

4. **Write the renderer.** A banner needs a `UIViewRepresentable` around the SDK's
   banner view; an interstitial needs a `UIViewController` to present from. Check the
   class names for the version you installed — the Swift API dropped the `GAD` prefix
   in version 12, so older samples will not compile.

5. **Pass the personalisation flag through.** `AdPolicy.usesPersonalisedAds` is
   already computed from the in-app opt-in *and* the ATT status. Map it to the
   network's non-personalised request extra — for AdMob, `npa = "1"` when
   `personalised` is false.

6. **Use test unit IDs while developing.** Google bans accounts that generate
   impressions on live units in testing.

## What changes for App Review

Each of these is a rejection if missed:

- **`PrivacyInfo.xcprivacy`** — set `NSPrivacyTracking` to `true`, list the network's
  domains in `NSPrivacyTrackingDomains`, and declare the data types it collects (for
  AdMob: Device ID, Advertising Data, Product Interaction, and Coarse Location if you
  leave location signals on).
- **App Store Connect ▸ App Privacy** — no longer *Data Not Collected*. Declare the
  SDK's collection and mark it as *Used for Tracking*.
- **ATT** — required before any tracking identifier is read. The app already gates
  this behind an explicit opt-in. Do not "helpfully" move the prompt to launch.
- **Age rating** — some networks require declaring that the app shows ads.

## Don't break the policy

The rules in `Core/Sources/ProtocolAcademyCore/AdPolicy.swift` are what keep the app
reviewable, and `Core/Tests/ProtocolAcademyCoreTests/PolicyTests.swift` covers every
one with a controlled clock. If you change them, change the tests deliberately rather
than deleting them.
