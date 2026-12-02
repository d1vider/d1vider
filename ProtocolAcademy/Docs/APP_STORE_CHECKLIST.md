# App Store submission checklist

Items marked **[code]** are handled in this repository. Items marked **[you]** happen
in App Store Connect, the Developer portal, or on a web host, and cannot be done from
source.

## 1. Account and identifiers

- **[you]** Enrol in the Apple Developer Program ($99/year). In-app purchases do not
  exist without it.
- **[you]** Complete **Agreements, Tax, and Banking**. This is the single most common
  cause of "my products return an empty list": until the *Paid Applications*
  agreement is active, `Product.products(for:)` returns nothing, the paywall shows
  "Prices couldn't be loaded", and review rejects the build as non-functional.
- **[you]** Register App ID `com.d1vider.protocolacademy` with the **In-App Purchase**
  capability.
- **[code]** The bundle identifier is set in both build configurations. If you change
  the prefix, change it in `Core/Sources/ProtocolAcademyCore/Entitlements.swift` and
  `Products.storekit` too — a test fails if those two drift apart.

## 2. The products

Three **Non-Consumable** products, with exactly these identifiers:

| Product ID | Reference name | Suggested tier |
|---|---|---|
| `com.d1vider.protocolacademy.removeads` | Remove Ads | $1.99 |
| `com.d1vider.protocolacademy.fulllibrary` | Full Protocol Library | $4.99 |
| `com.d1vider.protocolacademy.pro` | Academy Pro Bundle | $5.99 |

- **[you]** Each needs a display name, description, and a **review screenshot** of the
  paywall. Products without a screenshot are rejected.
- **[you]** Submit the products **with the first build**. Products left in "Ready to
  Submit" are not reviewed on their own, and the app is then rejected for selling
  something that does not exist.
- **[code]** `Products.storekit` mirrors all three for local testing.

## 3. Guideline 3.1.1 — purchase rules

- **[code]** Three non-consumables through StoreKit 2. No external payment path, no
  link out to buy, no alternative currency.
- **[code]** **Restore Purchases** on the paywall and in Settings, working with no
  account. Required for non-consumables.
- **[code]** Prices come from `Product.displayPrice`, so they are right for every
  storefront and currency. Buy buttons stay disabled until a price exists, so nobody
  can tap Buy on an unknown amount.
- **[code]** Nothing is called a subscription, because none of these are.

## 4. Guideline 3.1.2 and 1.2 — legal links

- **[code]** The paywall links Terms of Use (EULA) and Privacy Policy.
- **[you]** Host both at real, reachable URLs and update `AppLinks` in
  `App/ProtocolAcademy/Features/PaywallView.swift`. Review opens them.
  `Docs/PRIVACY_POLICY.md` is a draft matching what the app actually does. The Terms
  link currently points at Apple's standard EULA, which is acceptable.
- **[you]** Put the same Privacy Policy URL in App Store Connect.

## 5. Privacy

- **[code]** `App/ProtocolAcademy/Resources/PrivacyInfo.xcprivacy` declares no
  tracking, no collected data, and one required-reason API (`UserDefaults`, `CA92.1`).
- **[code]** No analytics, no accounts, no network calls beyond StoreKit's.
- **[you]** Answer **App Privacy** as *Data Not Collected* — true only while no ad SDK
  is linked. Linking one changes this; see `ADS_INTEGRATION.md`.
- **[code]** `NSUserTrackingUsageDescription` is present and ATT is only requested if
  the user enables personalised ads in Settings. Do not move it to launch — prompting
  without context is a routine 5.1.2 rejection.

## 6. Guideline 4.2 — minimum functionality

- **[code]** Eight complete protocols, 24 lessons, 24 quiz questions, the full
  glossary, and a free entry point into all six tracks, before any purchase. A core
  test enforces the free entry points.
- **[code]** Fully offline. Only the store needs a network.

## 7. Advertising

- **[code]** Every ad surface is labelled "Ad".
- **[code]** Interstitials never interrupt a lesson or quiz; they are queued only
  after the training screen closes.
- **[code]** No interstitial on the first two completed modules; at most one per three
  minutes. Both covered by tests with a controlled clock.
- **[code]** The interstitial close button is full-size and available immediately.
- **[you]** If you link an ad SDK, add its `SKAdNetworkItems` to `Config/Info.plist`
  and redo the App Privacy answers.

## 8. Rating and metadata

- **[you]** Suggested rating **12+**. The content is educational and describes attack
  techniques conceptually — no exploit code, no tooling. Answer *Unrestricted Web
  Access*: **No**.
- **[you]** Avoid "hack", "hacking tool", or "penetration testing" in the title or
  subtitle. Apple reviews security-adjacent apps carefully; framing it as educational
  reference avoids an unnecessary round trip.
- **[you]** Screenshots for 6.9" and 6.5" iPhone. iPad screenshots are required
  because `TARGETED_DEVICE_FAMILY` is `1,2` — supply them or change it to `1`.
- **[you]** Review notes: "No account required. All content is reachable without
  login. Use Restore Purchases or the sandbox account to test the paid tiers."

## 9. Export compliance

- **[code]** `ITSAppUsesNonExemptEncryption` is `false`. The app implements no
  cryptography of its own and only uses Apple's TLS through StoreKit, which qualifies
  for the exemption. This stops TestFlight asking on every upload.

## 10. Before you archive

- **[you]** Set `DEVELOPMENT_TEAM` — intentionally blank so the project is not tied to
  one account.
- **[you]** Replace `App/ProtocolAcademy/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png`
  if you want different artwork. The generated placeholder is a valid 1024×1024 PNG
  with no alpha channel, which is what validation requires.
- **[code]** Run `cd Core && swift test` — content integrity, entitlements, scoring,
  review scheduling, and ad pacing.
- **[you]** Run the UI tests on a simulator, and test a real sandbox purchase on a
  device. The StoreKit configuration file exercises the code paths but not Apple's
  servers.
