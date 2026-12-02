import ProtocolAcademyCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Environment(\.showPaywall) private var showPaywall

    let catalog: Catalog

    @State private var isResetConfirmed = false
    @State private var restoreMessage: String?

    private var entitlements: EntitlementSet { model.purchases.resolved }

    var body: some View {
        NavigationStack {
            Form {
                purchases
                if model.ads.isAdvertisingEnabled { advertising }
                learning
                about
            }
            .navigationTitle("Settings")
            .alert("Reset progress?", isPresented: $isResetConfirmed) {
                Button("Reset", role: .destructive) { model.progress.reset() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears every quiz score, lesson, and review schedule on this device. Purchases are not affected.")
            }
            .alert("Restore Purchases", isPresented: .init(
                get: { restoreMessage != nil },
                set: { if !$0 { restoreMessage = nil } }
            )) {
                Button("OK", role: .cancel) { restoreMessage = nil }
            } message: {
                Text(restoreMessage ?? "")
            }
        }
    }

    private var purchases: some View {
        Section {
            LabeledContent("Full library") {
                Text(entitlements.hasFullLibrary ? "Unlocked" : "Locked")
                    .foregroundStyle(entitlements.hasFullLibrary ? .green : .secondary)
            }
            LabeledContent("Advertising") {
                Text(entitlements.hasAdFree ? "Removed" : "On")
                    .foregroundStyle(entitlements.hasAdFree ? .green : .secondary)
            }

            if !entitlements.ownsEverything {
                Button("View upgrade options") { showPaywall() }
            }

            Button {
                Task {
                    await model.purchases.restore()
                    model.entitlementsDidChange()
                    restoreMessage = model.purchases.ownedProductIDs.isEmpty
                        ? "No previous purchases were found for this Apple Account."
                        : "Your purchases have been restored."
                }
            } label: {
                if model.purchases.isRestoring {
                    HStack { Text("Restoring…"); Spacer(); ProgressView() }
                } else {
                    Text("Restore Purchases")
                }
            }
            .disabled(model.purchases.isRestoring)
        } header: {
            Text("Purchases")
        } footer: {
            Text("All purchases are one-time and tied to your Apple Account. Restoring works on any device signed in with the same account.")
        }
    }

    private var advertising: some View {
        Section {
            Toggle("Personalised ads", isOn: .init(
                get: { model.ads.usesPersonalisedAds },
                set: { newValue in
                    Task {
                        if newValue {
                            await model.ads.enablePersonalisation()
                        } else {
                            model.ads.disablePersonalisation()
                        }
                    }
                }
            ))

            if model.ads.personalisationOptIn && !TrackingAuthorization.current.allowsPersonalisedAds {
                Text("Tracking is turned off for this app in iOS Settings, so ads stay non-personalised.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            Button("Remove ads permanently") { showPaywall() }
        } header: {
            Text("Advertising")
        } footer: {
            Text("Ads are non-personalised by default and no tracking identifier is used. Turning this on asks iOS for permission first, and you can change your mind at any time.")
        }
    }

    private var learning: some View {
        Section {
            if let progression = model.progression() {
                LabeledContent("Protocols passed",
                               value: "\(progression.passedCount) of \(progression.accessible.count)")
                LabeledContent("Lessons read",
                               value: "\(progression.lessonsRead) of \(progression.totalLessonsAvailable)")
                LabeledContent("Due for review", value: "\(progression.dueCount(on: .now))")
            }
            Button("Reset progress", role: .destructive) { isResetConfirmed = true }
        } header: {
            Text("Learning")
        } footer: {
            Text("Progress and review schedules are stored only on this device. Nothing is uploaded and no account is required.")
        }
    }

    private var about: some View {
        Section {
            LabeledContent("Version", value: Bundle.main.shortVersionString)
            LabeledContent("Library", value: "\(catalog.protocols.count) protocols · \(catalog.tracks.count) tracks")
            Button("Privacy Policy") { openURL(AppLinks.privacyPolicy) }
            Button("Terms of Use") { openURL(AppLinks.termsOfUse) }
            Button("Support") { openURL(AppLinks.support) }
        } header: {
            Text("About")
        } footer: {
            Text("Protocol Academy is an educational reference. It explains how security protocols work and where they fail — it is not a substitute for professional security advice or a formal certification course.")
        }
    }
}

extension Bundle {
    var shortVersionString: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
