import ProtocolAcademyCore
import SwiftUI

struct ProtocolDetailView: View {
    @Environment(AppModel.self) private var model

    let entry: SecurityProtocol
    let catalog: Catalog

    @State private var isTrainingPresented = false

    private var tint: Color { Theme.tint(entry.category) }
    private var isLocked: Bool { !model.purchases.resolved.canAccess(entry) }
    private var record: ProtocolRecord { model.progress.state[entry.id] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Metrics.section) {
                header

                if isLocked {
                    LockedProtocolView(entry: entry)
                } else {
                    overview
                    trainingCallout
                    misconception
                    howItWorks
                    keyConcepts
                    threatModel
                    realWorld
                    reference
                    relatedSection
                    AdBannerSlot(placement: .protocolDetail)
                }
            }
            .padding()
        }
        .screenBackground()
        .navigationTitle(entry.acronym)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if !isLocked { model.progress.apply(.openedProtocol(entry.id, at: .now)) }
        }
        .fullScreenCover(isPresented: $isTrainingPresented) {
            TrainingFlowView(entry: entry)
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: entry.category.symbolName)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name)
                        .font(.title3.bold())
                        .fixedSize(horizontal: false, vertical: true)
                    if let year = entry.yearIntroduced {
                        Text("Introduced \(String(year))").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            Text(entry.tagline)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                TagChip(text: entry.category.title, systemImage: entry.category.symbolName, tint: tint)
                TagChip(text: entry.difficulty.title, tint: Theme.tint(entry.difficulty))
                TagChip(text: "\(entry.readingMinutes) min", systemImage: "clock", tint: .secondary)
            }
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Overview", systemImage: "text.alignleft")
            Text(entry.overview).font(.body).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var trainingCallout: some View {
        Button {
            isTrainingPresented = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: record.isPassed ? "arrow.clockwise.circle.fill" : "graduationcap.fill")
                    .font(.title2).foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 3) {
                    Text(trainingTitle).font(.headline).foregroundStyle(.white)
                    Text("\(entry.training.lessons.count) lessons · \(entry.training.quiz.count) questions")
                        .font(.caption).foregroundStyle(.white.opacity(0.9))
                }
                Spacer(minLength: 0)
                if record.quizTotal > 0 {
                    Text("\(Int((record.bestScore * 100).rounded()))%")
                        .font(.headline.monospacedDigit()).foregroundStyle(.white)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Theme.brand, in: RoundedRectangle(cornerRadius: Theme.Metrics.card, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var trainingTitle: String {
        if record.isDue(on: .now) { return "Review training" }
        return record.isPassed ? "Retake training" : "Start training"
    }

    /// New in this version: naming the thing people get wrong is usually more useful
    /// than another correct statement they will nod along to.
    private var misconception: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Commonly misunderstood", systemImage: "exclamationmark.bubble")
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("What people think", systemImage: "quote.opening")
                        .font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    Text(entry.misconception.claim)
                        .font(.subheadline.italic())
                        .fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Label("What's actually true", systemImage: "checkmark.circle")
                        .font(.caption.weight(.semibold)).foregroundStyle(.green)
                    Text(entry.misconception.reality)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(tint: .orange)
        }
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "How it works", systemImage: "list.number",
                           detail: "\(entry.howItWorks.count) steps")
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(entry.howItWorks.enumerated()), id: \.element.id) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(tint)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(tint.opacity(0.14)))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.title).font(.subheadline.weight(.semibold))
                            Text(step.detail)
                                .font(.subheadline).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .cardStyle(tint: tint)
        }
    }

    private var keyConcepts: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Key concepts", systemImage: "key")
            VStack(alignment: .leading, spacing: 14) {
                ForEach(entry.keyConcepts) { concept in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(concept.term).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
                        Text(concept.definition)
                            .font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .cardStyle(tint: tint)
        }
    }

    private var threatModel: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Threat model", systemImage: "shield.lefthalf.filled")
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Protects against")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.green)
                    ForEach(entry.protects, id: \.self) {
                        BulletRow(text: $0, symbol: "checkmark.shield", tint: .green)
                    }
                }
                Divider()
                VStack(alignment: .leading, spacing: 9) {
                    Text("Does not protect against")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
                    ForEach(entry.weaknesses, id: \.self) {
                        BulletRow(text: $0, symbol: "exclamationmark.triangle", tint: .orange)
                    }
                }
            }
            .cardStyle()
        }
    }

    private var realWorld: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Where you'll meet it", systemImage: "building.2")
            VStack(alignment: .leading, spacing: 9) {
                ForEach(entry.realWorldUse, id: \.self) {
                    BulletRow(text: $0, symbol: "circle.fill", tint: tint)
                }
            }
            .cardStyle(tint: tint)
        }
    }

    private var reference: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Reference", systemImage: "doc.text")
            VStack(alignment: .leading, spacing: 12) {
                referenceRow("Standards", entry.standards)
                Divider()
                referenceRow("Ports", entry.ports)
            }
            .cardStyle()
        }
    }

    private func referenceRow(_ title: String, _ values: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(values.isEmpty ? "—" : values.joined(separator: " · "))
                .font(.subheadline.monospaced())
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// New in this version: protocols make far more sense next to the ones they
    /// compete or compose with.
    @ViewBuilder
    private var relatedSection: some View {
        let related = catalog.related(to: entry)
        if !related.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: "Read next", systemImage: "arrow.triangle.branch")
                VStack(spacing: 0) {
                    ForEach(related) { other in
                        NavigationLink(value: ProtocolRoute(id: other.id)) {
                            HStack(spacing: 12) {
                                Image(systemName: other.category.symbolName)
                                    .font(.footnote)
                                    .foregroundStyle(Theme.tint(other.category))
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(other.acronym).font(.subheadline.weight(.medium))
                                    Text(other.tagline)
                                        .font(.caption).foregroundStyle(.secondary)
                                        .lineLimit(2).multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold)).foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if other.id != related.last?.id { Divider() }
                    }
                }
                .cardStyle()
            }
        }
    }
}

/// Shown instead of the write-up for premium protocols.
///
/// Deliberately shows real value — the opening of the overview, the misconception
/// claim, and what is inside — so the upgrade decision is informed rather than blind.
struct LockedProtocolView: View {
    @Environment(\.showPaywall) private var showPaywall

    let entry: SecurityProtocol

    private var teaser: String {
        let sentences = entry.overview.split(separator: ".", omittingEmptySubsequences: true)
        return sentences.prefix(2).joined(separator: ".").trimmingCharacters(in: .whitespaces) + "…"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.section) {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeading(title: "Overview", systemImage: "text.alignleft")
                Text(teaser).font(.body).fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("Commonly misunderstood", systemImage: "exclamationmark.bubble")
                    .font(.caption.weight(.semibold)).foregroundStyle(.orange)
                Text(entry.misconception.claim)
                    .font(.subheadline.italic())
                    .fixedSize(horizontal: false, vertical: true)
                Text("The full explanation is part of the library.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(tint: .orange)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "lock.fill").font(.title3).foregroundStyle(Theme.accent)
                    Text("Included with the full library").font(.headline)
                }

                VStack(alignment: .leading, spacing: 9) {
                    included("The complete \(entry.howItWorks.count)-step walkthrough")
                    included("\(entry.keyConcepts.count) key concepts explained")
                    included("What it protects against — and what it doesn't")
                    included("\(entry.training.lessons.count) guided lessons")
                    included("\(entry.training.quiz.count) quiz questions with explained answers")
                }

                PrimaryButton(title: "Unlock all 25 protocols") { showPaywall() }
                    .padding(.top, 4)
            }
            .cardStyle(tint: Theme.accent)

            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: "Concepts covered", systemImage: "key")
                FlowLayout(spacing: 8) {
                    ForEach(entry.keyConcepts) { concept in
                        TagChip(text: concept.term, tint: .secondary)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: "Reference", systemImage: "doc.text")
                Text(entry.standards.joined(separator: " · "))
                    .font(.subheadline.monospaced())
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
            }
        }
    }

    private func included(_ text: String) -> some View {
        BulletRow(text: text, symbol: "checkmark.circle.fill", tint: Theme.accent)
    }
}
