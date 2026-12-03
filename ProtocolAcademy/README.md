# Protocol Academy

An iOS app that teaches the security protocols the internet actually runs on — how
each one works, what it protects against, where it fails, and what people commonly
get wrong about it.

SwiftUI, StoreKit 2, iOS 17+, no third-party dependencies.

## Architecture

The app is split in two, and the split is the point:

```
ProtocolAcademy/
├── Core/              ← Swift package: all domain logic + content. No Apple UI frameworks.
│   ├── Sources/ProtocolAcademyCore/
│   └── Tests/         ← 59 tests, run on Linux, no simulator needed
├── App/               ← iOS target: SwiftUI views + StoreKit adapters only
│   ├── ProtocolAcademy/
│   └── ProtocolAcademyUITests/
├── Config/Info.plist
├── Products.storekit
└── ProtocolAcademy.xcodeproj
```

`Core` contains the catalog, the progress reducer, review scheduling, entitlement
rules, and the ad-pacing policy — all pure value types with the clock injected. It
imports Foundation and nothing else, so `swift test` runs it anywhere, including CI.

`App` holds only what genuinely needs Apple frameworks. `PurchaseService` turns
verified StoreKit transactions into a core `EntitlementSet` and makes no policy
decisions of its own; `AdModel` wraps the pure `AdPolicy` and feeds it the real clock
and ATT status.

That boundary is why the rules that matter are tested rather than inspected.

## What's in the library

**25 protocols**, each with an overview, a numbered walkthrough, key concepts, an
explicit threat model (what it protects *and* what it does not), real-world
deployments, standards, and a **common misconception** — the thing people reliably
get wrong, stated and corrected.

| Category | Protocols |
|---|---|
| Transport & Web | TLS 1.3, HTTPS, mTLS, DTLS |
| Network & VPN | SSH, IPsec, WireGuard, OpenVPN, SFTP |
| Identity & Access | OAuth 2.0, OpenID Connect, SAML 2.0, Kerberos, FIDO2/WebAuthn, RADIUS, TACACS+ |
| Wireless & Ports | WPA3, 802.1X/EAP |
| Messaging & Email | SPF·DKIM·DMARC, Signal Protocol, S/MIME, OpenPGP, SRTP |
| Infrastructure | DNSSEC, SNMPv3 |

**6 learning tracks** — curated, ordered paths with a stated outcome, because an A–Z
list tells a learner nothing about where to start. **24 glossary terms** for the
cross-cutting ideas (forward secrecy, replay, proof of possession, fail-closed) that
are the actually transferable knowledge. **75 lessons and 75 explained quiz
questions**, three of each per protocol.

**Spaced review**: passing a quiz schedules it to come back on an expanding ladder
(1, 3, 7, 21, 60 days). Failing resets the ladder but keeps your best score. The
Today screen leads with whatever is due, because reviewing the third protocol beats
unlocking the thirteenth.

**8 protocols are free** — TLS 1.3, HTTPS, DNSSEC, SSH, IPsec, WPA3, OAuth 2.0, and
the Signal Protocol. The set is chosen so every track has a free entry point; a test
enforces that, and it caught the problem when it didn't.

## In-app purchases

Three **non-consumables**. No subscriptions.

| Product | Unlocks |
|---|---|
| Remove Ads — $1.99 | No advertising anywhere in the app |
| Full Protocol Library — $4.99 | All 25 protocols, all tracks, all training |
| Academy Pro — $5.99 | Both, cheaper than buying separately |

Entitlements derive from `Transaction.currentEntitlements` — Apple's record, not a
local flag — so reinstalls and new devices restore correctly. Restore Purchases is on
the paywall and in Settings; prices always come from `Product.displayPrice`.

## Advertising

Ad **surfaces and policy** ship here; an ad **network SDK** does not. `HouseAdRenderer`
fills every placement with a first-party upgrade promo, so the project builds and runs
with no external dependency and no tracking code. Implement `AdRendering` for your
network and register it at launch — one call site. `Docs/ADS_INTEGRATION.md` covers
AdMob and the privacy-manifest changes it forces.

The pacing rules live in `Core/Sources/ProtocolAcademyCore/AdPolicy.swift` and every
one of them has a test:

| Rule | Why |
|---|---|
| Nothing while entitlements are unknown | A paying customer must never see a banner flash past at launch |
| Nothing once ad-free is owned | They paid for that |
| Never during a lesson or quiz | Queued only after the module screen closes |
| None on the first two completed modules | Let people get value first |
| One interstitial per three minutes, max | The usual rejection reason |
| Non-personalised unless opted in | ATT is requested from Settings, never at launch |

## Seeing it without a Mac

Every push builds the real app on a GitHub-hosted macOS runner, runs the UI tests
on an iPhone simulator, and uploads a screenshot of each screen.

**github.com/d1vider/d1vider/actions** → newest **iOS app** run → **Artifacts** →
`screenshots` — thirteen named PNGs (`01-Today.png` … `13-Paywall-Restore-And-Legal.png`),
downloadable from any device.

The runner is `macos-latest`, which is arm64 and free with unlimited minutes on
public repositories. The Intel image (`macos-15-intel`) is billed per minute even
for public repos and is not needed for a simulator build; `macos-13` was retired in
December 2025.

Two notes on what the screenshots do and do not prove. They show the layout works on
a real device — they are not proof the purchase flow transacts, which needs sandbox
testing on hardware. And the prices shown come from a `#if DEBUG` stub enabled by the
`-store-preview` launch argument, because `xcodebuild test` does not pass the
scheme's StoreKit configuration through to the app under test. Running the app from
Xcode uses the real configuration.

## Getting started

```bash
open ProtocolAcademy/ProtocolAcademy.xcodeproj   # Xcode 16+
```

Set `DEVELOPMENT_TEAM` in Signing — it is deliberately blank so the project is not
tied to one account. Xcode resolves `Core` as a local package automatically.

The shared scheme points at `Products.storekit`, so purchases work in the simulator
with no App Store Connect setup. If prices don't appear, pick the file again under
*Product ▸ Scheme ▸ Edit Scheme ▸ Run ▸ Options ▸ StoreKit Configuration* — Xcode
stores that path relative to the scheme.

## Tests

```bash
cd ProtocolAcademy/Core && swift test     # 59 tests, ~0.01s, no simulator
```

- **Catalog** — content loads, every entry is substantially written, quizzes point at
  real options, tracks cover the library and each has a free entry point.
- **Catalog validation** — the validator rejects duplicate ids, dangling track and
  glossary references, broken cross-links, and orphaned protocols.
- **Learning state** — the reducer is deterministic and replayable, a worse retake
  never lowers a best score, state survives a Codable round trip.
- **Review scheduling** — the interval ladder, what a failure resets, when something
  becomes due.
- **Entitlements** — what each product grants; removing ads must not unlock content.
- **Ad policy** — every row of the table above, with a controlled clock.
- **Progression** — review beats new material, locked protocols never surface, track
  progress reports locking honestly.

`ProtocolAcademyUITests` adds launch smoke tests that need a simulator: the app
launches, all four tabs open, a free user reaches real content, and the paywall shows
Restore Purchases plus both legal links.

Two workflows run in CI:

- `.github/workflows/core-tests.yml` — the core suite in a Linux Swift container on
  every push to `Core/`. Fast, and proves the domain layer needs no Apple platform.
- `.github/workflows/ios.yml` — builds the app on macOS, runs the UI tests on a
  simulator, and uploads the screenshots described above.

## Before submitting

Read `Docs/APP_STORE_CHECKLIST.md`. The items that most often sink a first submission
are outside the code: the Paid Applications agreement being inactive (products then
silently fail to load), submitting the app without submitting the IAP products
alongside it, and privacy policy URLs that don't resolve — review does click them.
