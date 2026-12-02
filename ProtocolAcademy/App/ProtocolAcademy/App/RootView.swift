import Observation
import ProtocolAcademyCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(AdModel.self) private var ads

    @State private var tab: Tab = .today
    @State private var isPaywallPresented = false
    @State private var route = Router()

    enum Tab: Hashable { case today, library, tracks, settings }

    var body: some View {
        Group {
            if let catalog = model.catalog {
                TabView(selection: $tab) {
                    TodayView(catalog: catalog)
                        .tabItem { Label("Today", systemImage: "sparkles") }
                        .tag(Tab.today)

                    LibraryView(catalog: catalog)
                        .tabItem { Label("Library", systemImage: "books.vertical") }
                        .tag(Tab.library)

                    TracksView(catalog: catalog)
                        .tabItem { Label("Tracks", systemImage: "map") }
                        .tag(Tab.tracks)

                    SettingsView(catalog: catalog)
                        .tabItem { Label("Settings", systemImage: "gearshape") }
                        .tag(Tab.settings)
                }
            } else {
                ContentUnavailableView {
                    Label("Content unavailable", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(model.loadFailure ?? "The protocol library could not be loaded.")
                } actions: {
                    Text("Reinstalling the app should resolve this.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .environment(route)
        .environment(\.showPaywall) { isPaywallPresented = true }
        .sheet(isPresented: $isPaywallPresented) {
            PaywallView()
        }
        .fullScreenCover(item: interstitial) { _ in
            if let view = AdRendererRegistry.shared.renderer.interstitialView(
                personalised: ads.usesPersonalisedAds,
                onDismiss: { ads.dismissInterstitial() }
            ) {
                view
            } else {
                Color.clear.onAppear { ads.dismissInterstitial() }
            }
        }
    }

    private var interstitial: Binding<AdModel.Interstitial?> {
        Binding(get: { ads.pendingInterstitial }, set: { if $0 == nil { ads.dismissInterstitial() } })
    }
}

/// Shared navigation destinations, so a card on Today can push the same detail screen
/// the Library pushes.
@MainActor
@Observable
final class Router {
    var libraryPath = NavigationPath()
    var todayPath = NavigationPath()
    var tracksPath = NavigationPath()
}

/// Value pushed onto a navigation path to open a protocol.
struct ProtocolRoute: Hashable { let id: String }
/// Value pushed to open a track.
struct TrackRoute: Hashable { let id: String }

// MARK: - Paywall presentation

struct ShowPaywallKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var showPaywall: () -> Void {
        get { self[ShowPaywallKey.self] }
        set { self[ShowPaywallKey.self] = newValue }
    }
}

/// Presenting a sheet in the same run loop as dismissing a full-screen cover gets
/// dropped by SwiftUI, so anything opening the paywall from inside a cover waits for
/// the dismissal to land first.
@MainActor
func afterDismissal(_ action: @escaping () -> Void) {
    Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(400))
        action()
    }
}
