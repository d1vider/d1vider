import ProtocolAcademyCore
import StoreKit
import SwiftUI

/// In-app purchase screen.
///
/// Satisfies the App Review requirements for selling non-consumables:
/// * title, description, and the App Store's own price shown before purchase;
/// * Restore Purchases always available, working with no account;
/// * Terms of Use (EULA) and Privacy Policy linked from the purchase screen;
/// * nothing described as a subscription, because none of these are.
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(AppModel.self) private var model

    @State private var confirmation: String?

    private var store: PurchaseService { model.purchases }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    header

                    if store.resolved.ownsEverything {
                        allUnlocked
                    } else {
                        VStack(spacing: 12) {
                            ForEach(store.displayProducts) { item in
                                StoreProductRow(
                                    item: item,
                                    isOwned: store.resolved.isRedundant(item.id),
                                    isPurchasing: store.purchasingProductID == item.id,
                                    isRecommended: item.id == .pro
                                ) {
                                    Task { await buy(item.id) }
                                }
                            }
                        }

                        if store.displayProducts.allSatisfy({ !$0.isPurchasable }),
                           !store.isLoadingProducts {
                            unavailable
                        }
                    }

                    footer
                }
                .padding()
            }
            .screenBackground()
            .navigationTitle("Upgrade")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
            .overlay {
                if store.isLoadingProducts && store.products.isEmpty {
                    ProgressView("Contacting the App Store…")
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .alert("Purchase", isPresented: .init(
                get: { confirmation != nil },
                set: { if !$0 { confirmation = nil } }
            )) {
                Button("OK", role: .cancel) { confirmation = nil }
            } message: {
                Text(confirmation ?? "")
            }
            .alert("Something went wrong", isPresented: .init(
                get: { store.lastFailure != nil },
                set: { if !$0 { store.lastFailure = nil } }
            )) {
                Button("OK", role: .cancel) { store.lastFailure = nil }
            } message: {
                Text(store.lastFailure?.errorDescription ?? "")
            }
        }
        .task { await store.loadProducts() }
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                .font(.system(size: 46, weight: .light))
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .background(Theme.brand, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            Text("Go deeper on 25 protocols")
                .font(.title2.bold()).multilineTextAlignment(.center)

            Text("One-time purchases. No subscription, no account, nothing recurring.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    private var allUnlocked: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill").font(.largeTitle).foregroundStyle(.green)
            Text("Everything is unlocked").font(.headline)
            Text("You own the full library and the app is ad-free. Thank you for the support.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .cardStyle(tint: .green)
    }

    private var unavailable: some View {
        VStack(spacing: 8) {
            Text("Prices couldn't be loaded").font(.subheadline.weight(.semibold))
            Text("Check your connection and try again. Nothing is charged until a price is shown and you confirm with the App Store.")
                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Retry") { Task { await store.loadProducts() } }
                .font(.subheadline.weight(.semibold)).padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .cardStyle(tint: .orange)
    }

    private var footer: some View {
        VStack(spacing: 14) {
            Button {
                Task {
                    await store.restore()
                    model.entitlementsDidChange()
                    confirmation = store.ownedProductIDs.isEmpty
                        ? "No previous purchases were found for this Apple Account."
                        : "Your purchases have been restored."
                }
            } label: {
                if store.isRestoring {
                    ProgressView()
                } else {
                    Text("Restore Purchases").font(.subheadline.weight(.semibold))
                }
            }
            .disabled(store.isRestoring)

            Text("Purchases are tied to your Apple Account and can be restored on any device you sign in to.")
                .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)

            HStack(spacing: 16) {
                Button("Terms of Use") { openURL(AppLinks.termsOfUse) }
                Button("Privacy Policy") { openURL(AppLinks.privacyPolicy) }
            }
            .font(.caption)
        }
        .padding(.top, 6)
    }

    private func buy(_ id: StoreProductID) async {
        let outcome = await store.purchase(id)
        model.entitlementsDidChange()
        switch outcome {
        case .success:
            confirmation = "Unlocked. Enjoy the rest of the library."
        case .pending:
            confirmation = "This purchase needs approval before it can complete. It will unlock automatically once approved."
        case .cancelled, .none:
            break
        }
    }
}

struct StoreProductRow: View {
    /// Carries its own copy for display, so this view never touches StoreKit. A nil
    /// price means the App Store could not be reached: the row still describes the
    /// product, but nothing can be bought without showing the price first.
    let item: DisplayProduct
    let isOwned: Bool
    let isPurchasing: Bool
    let isRecommended: Bool
    let onBuy: () -> Void

    private var title: String { item.title }
    private var detail: String { item.detail }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline)
                if isRecommended && !isOwned {
                    TagChip(text: "Best value", systemImage: "star.fill", tint: Theme.accent)
                }
                Spacer(minLength: 0)
                if let price = item.price {
                    Text(price).font(.headline.monospacedDigit())
                }
            }

            Text(detail)
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 7) {
                ForEach(item.benefits, id: \.self) {
                    BulletRow(text: $0, symbol: "checkmark", tint: Theme.accent)
                }
            }

            buyButton
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(tint: isRecommended ? Theme.accent : .clear)
    }

    @ViewBuilder
    private var buyButton: some View {
        if isOwned {
            Label("Purchased", systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.green)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            Button(action: onBuy) {
                Group {
                    if isPurchasing {
                        ProgressView().tint(.white)
                    } else {
                        Text(item.price.map { "Buy for \($0)" } ?? "Unavailable")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    item.isPurchasable ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Color(.tertiarySystemFill)),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .foregroundStyle(item.isPurchasable ? Color.white : Color.secondary)
            }
            .buttonStyle(.plain)
            .disabled(!item.isPurchasable || isPurchasing)
            .accessibilityLabel("Buy \(title)")
            .accessibilityValue(item.price ?? "Price unavailable")
        }
    }
}

/// External links shown on the purchase screen. App Review opens both.
enum AppLinks {
    static let privacyPolicy = URL(string: "https://d1vider.github.io/protocol-academy/privacy")!
    static let termsOfUse = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let support = URL(string: "https://d1vider.github.io/protocol-academy/support")!
}
