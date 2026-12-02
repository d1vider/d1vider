import ProtocolAcademyCore
import SwiftUI

/// The new home screen.
///
/// Replaces the old A–Z-list-first layout: it opens on one recommended action and the
/// review queue, because "what should I do now" is the question a learner actually
/// arrives with.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.showPaywall) private var showPaywall

    let catalog: Catalog

    /// Re-read per render so reviews become due without needing a timer.
    private var now: Date { .now }

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.todayPath) {
            ScrollView {
                if let progression = model.progression() {
                    LazyVStack(spacing: 16) {
                        if let suggestion = progression.suggestedNext(on: now) {
                            SuggestionCard(suggestion: suggestion)
                        } else {
                            AllCaughtUpCard(progression: progression)
                        }

                        StatStrip(progression: progression, now: now)

                        let due = progression.dueForReview(on: now)
                        if !due.isEmpty {
                            ReviewQueueSection(entries: due, progression: progression)
                        }

                        AdBannerSlot(placement: .catalogFeed)

                        TrackSummarySection(progression: progression)

                        if !progression.entitlements.hasFullLibrary {
                            UpgradePromptCard(locked: catalog.premiumProtocols.count)
                        }
                    }
                    .padding()
                }
            }
            .screenBackground()
            .navigationTitle("Today")
            .protocolDestinations(catalog: catalog)
            .toolbar {
                if !model.purchases.resolved.ownsEverything {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Upgrade") { showPaywall() }
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
        }
    }
}

/// The one thing to do next.
struct SuggestionCard: View {
    let suggestion: Progression.Suggestion

    private var entry: SecurityProtocol { suggestion.entry }

    var body: some View {
        NavigationLink(value: ProtocolRoute(id: entry.id)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: symbol)
                    Text(suggestion.headline)
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.9))

                Text(entry.acronym)
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)

                Text(entry.tagline)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.92))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 14) {
                    Label("\(entry.readingMinutes) min", systemImage: "clock")
                    Label("\(entry.training.lessons.count) lessons", systemImage: "book")
                    Label("\(entry.training.quiz.count) questions", systemImage: "checkmark.circle")
                }
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(Theme.brand, in: RoundedRectangle(cornerRadius: Theme.Metrics.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(suggestion.headline). \(entry.acronym). \(entry.tagline)")
    }

    private var symbol: String {
        switch suggestion.reason {
        case .reviewDue: "arrow.clockwise"
        case .continueTrack: "map"
        case .startHere: "flag"
        }
    }
}

struct AllCaughtUpCard: View {
    let progression: Progression

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 40))
                .foregroundStyle(.green)
            Text("All caught up")
                .font(.title3.bold())
            Text(progression.entitlements.hasFullLibrary
                 ? "You've passed everything in the library and nothing is due for review yet. Come back when a review lands."
                 : "You've passed everything you've unlocked. The full library adds 17 more protocols.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .cardStyle(tint: .green)
    }
}

struct StatStrip: View {
    let progression: Progression
    let now: Date

    var body: some View {
        HStack(spacing: 0) {
            stat("\(progression.passedCount)", "Passed")
            Divider().frame(height: 34)
            stat("\(progression.dueCount(on: now))", "Due")
            Divider().frame(height: 34)
            stat("\(progression.lessonsRead)", "Lessons")
            Divider().frame(height: 34)
            stat("\(Int((progression.overallProgress * 100).rounded()))%", "Library")
        }
        .cardStyle()
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.title3.bold().monospacedDigit())
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label)")
    }
}

struct ReviewQueueSection: View {
    let entries: [SecurityProtocol]
    let progression: Progression

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(
                title: "Due for review",
                systemImage: "arrow.clockwise",
                detail: "\(entries.count) waiting"
            )
            VStack(spacing: 0) {
                ForEach(entries) { entry in
                    NavigationLink(value: ProtocolRoute(id: entry.id)) {
                        HStack(spacing: 12) {
                            Image(systemName: entry.category.symbolName)
                                .font(.footnote)
                                .foregroundStyle(Theme.tint(entry.category))
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.acronym).font(.subheadline.weight(.medium))
                                Text("Best \(Int((progression.state[entry.id].bestScore * 100).rounded()))% · streak \(progression.state[entry.id].passStreak)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold)).foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if entry.id != entries.last?.id { Divider() }
                }
            }
            .cardStyle()
        }
    }
}

struct TrackSummarySection: View {
    let progression: Progression

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Your tracks", systemImage: "map")
            VStack(spacing: 14) {
                ForEach(progression.trackProgress, id: \.track.id) { progress in
                    NavigationLink(value: TrackRoute(id: progress.track.id)) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Label(progress.track.title, systemImage: progress.track.symbolName)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text("\(progress.passed)/\(progress.total)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            ProgressBar(value: progress.fraction)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .cardStyle()
        }
    }
}

struct UpgradePromptCard: View {
    @Environment(\.showPaywall) private var showPaywall
    let locked: Int

    var body: some View {
        Button { showPaywall() } label: {
            HStack(spacing: 14) {
                Image(systemName: "lock.open")
                    .font(.title3).foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(locked) protocols still locked")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text("Unlock the full library, every track, and all training")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold)).foregroundStyle(.tertiary)
            }
            .multilineTextAlignment(.leading)
            .cardStyle(tint: Theme.accent)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shared destinations

extension View {
    /// Registers the protocol and track destinations once per navigation stack.
    func protocolDestinations(catalog: Catalog) -> some View {
        self
            .navigationDestination(for: ProtocolRoute.self) { route in
                if let entry = catalog[route.id] {
                    ProtocolDetailView(entry: entry, catalog: catalog)
                }
            }
            .navigationDestination(for: TrackRoute.self) { route in
                if let track = catalog.track(route.id) {
                    TrackDetailView(track: track, catalog: catalog)
                }
            }
    }
}
