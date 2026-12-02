import ProtocolAcademyCore
import SwiftUI

struct TracksView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router

    let catalog: Catalog

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.tracksPath) {
            ScrollView {
                if let progression = model.progression() {
                    LazyVStack(spacing: 16) {
                        Text("Curated paths through the library. Each one builds in order, so start at the top and work down.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        ForEach(progression.trackProgress, id: \.track.id) { progress in
                            NavigationLink(value: TrackRoute(id: progress.track.id)) {
                                TrackCard(progress: progress)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding()
                }
            }
            .screenBackground()
            .navigationTitle("Tracks")
            .protocolDestinations(catalog: catalog)
        }
    }
}

struct TrackCard: View {
    let progress: Progression.TrackProgress

    private var track: Track { progress.track }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: track.symbolName)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title).font(.headline)
                    Text("\(track.count) protocols").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if progress.isComplete {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                }
            }

            Text(track.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 5) {
                ProgressBar(value: progress.fraction)
                HStack {
                    Text("\(progress.passed) of \(progress.total) passed")
                    Spacer()
                    if progress.isLockedBeyond {
                        Label("\(progress.total - progress.unlocked) locked", systemImage: "lock.fill")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .cardStyle(tint: Theme.accent)
        .accessibilityElement(children: .combine)
    }
}

struct TrackDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.showPaywall) private var showPaywall

    let track: Track
    let catalog: Catalog

    var body: some View {
        ScrollView {
            if let progression = model.progression() {
                let progress = progression.progress(for: track)
                let entries = catalog.protocols(in: track)

                VStack(alignment: .leading, spacing: Theme.Metrics.section) {
                    header(progress: progress)

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeading(title: "In order", systemImage: "list.number")
                        VStack(spacing: 0) {
                            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                                TrackStepRow(
                                    index: index + 1,
                                    entry: entry,
                                    record: progression.state[entry.id],
                                    isLocked: !progression.entitlements.canAccess(entry)
                                )
                                if entry.id != entries.last?.id { Divider() }
                            }
                        }
                        .cardStyle()
                    }

                    if progress.isLockedBeyond {
                        PrimaryButton(title: "Unlock the rest of this track", systemImage: "lock.open") {
                            showPaywall()
                        }
                    }
                }
                .padding()
            }
        }
        .screenBackground()
        .navigationTitle(track.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(progress: Progression.TrackProgress) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(track.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                Label("By the end", systemImage: "target")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                Text(track.outcome)
                    .font(.subheadline.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(tint: Theme.accent)

            ProgressBar(value: progress.fraction, height: 8)
            Text("\(progress.passed) of \(progress.total) passed")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct TrackStepRow: View {
    let index: Int
    let entry: SecurityProtocol
    let record: ProtocolRecord
    let isLocked: Bool

    var body: some View {
        NavigationLink(value: ProtocolRoute(id: entry.id)) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(record.isPassed ? Color.green.opacity(0.15) : Color(.tertiarySystemFill))
                        .frame(width: 28, height: 28)
                    if record.isPassed {
                        Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.green)
                    } else {
                        Text("\(index)").font(.caption.bold().monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.acronym).font(.subheadline.weight(.medium))
                    Text(entry.tagline)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)

                if isLocked {
                    Image(systemName: "lock.fill").font(.caption).foregroundStyle(.secondary)
                } else {
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.tertiary)
                }
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
