import ProtocolAcademyCore
import SwiftUI

/// Browse everything: protocols, or the cross-cutting glossary.
struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router

    let catalog: Catalog

    @State private var query = ""
    @State private var scope: Scope = .protocols
    @State private var category: SecurityProtocol.Category?

    enum Scope: String, CaseIterable, Identifiable {
        case protocols = "Protocols"
        case glossary = "Glossary"
        var id: String { rawValue }
    }

    private var results: [SecurityProtocol] {
        let searched = catalog.search(query)
        guard let category else { return searched }
        return searched.filter { $0.category == category }
    }

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.libraryPath) {
            ScrollView {
                LazyVStack(spacing: 14) {
                    Picker("View", selection: $scope) {
                        ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    switch scope {
                    case .protocols: protocolList
                    case .glossary: glossaryList
                    }
                }
                .padding(.vertical, 12)
            }
            .screenBackground()
            .navigationTitle("Library")
            .searchable(text: $query, prompt: searchPrompt)
            .protocolDestinations(catalog: catalog)
        }
    }

    private var searchPrompt: String {
        scope == .protocols ? "Protocols, RFCs, aliases" : "Search concepts"
    }

    // MARK: - Protocols

    @ViewBuilder
    private var protocolList: some View {
        CategoryFilterBar(selection: $category)

        if results.isEmpty {
            ContentUnavailableView.search(text: query).padding(.top, 40)
        } else {
            let entitlements = model.purchases.resolved
            ForEach(Array(results.enumerated()), id: \.element.id) { index, entry in
                NavigationLink(value: ProtocolRoute(id: entry.id)) {
                    ProtocolCard(
                        entry: entry,
                        record: model.progress.state[entry.id],
                        isLocked: !entitlements.canAccess(entry)
                    )
                }
                .buttonStyle(.plain)
                .padding(.horizontal)

                // A single in-feed placement, far enough down that content is always
                // the first thing on screen.
                if index == 3 { AdBannerSlot(placement: .catalogFeed).padding(.horizontal) }
            }
        }
    }

    // MARK: - Glossary

    @ViewBuilder
    private var glossaryList: some View {
        let terms = catalog.searchGlossary(query)
        if terms.isEmpty {
            ContentUnavailableView.search(text: query).padding(.top, 40)
        } else {
            ForEach(terms) { term in
                GlossaryCard(term: term, catalog: catalog)
                    .padding(.horizontal)
            }
            AdBannerSlot(placement: .glossary).padding(.horizontal)
        }
    }
}

struct CategoryFilterBar: View {
    @Binding var selection: SecurityProtocol.Category?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip("All", "square.grid.2x2", .secondary, selection == nil) { selection = nil }
                ForEach(SecurityProtocol.Category.allCases) { category in
                    chip(category.title, category.symbolName, Theme.tint(category), selection == category) {
                        selection = selection == category ? nil : category
                    }
                }
            }
            .padding(.horizontal)
        }
        .scrollIndicators(.hidden)
    }

    private func chip(
        _ title: String, _ symbol: String, _ tint: Color,
        _ isSelected: Bool, _ action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSelected ? Color.white : tint)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background { Capsule().fill(isSelected ? tint : tint.opacity(0.12)) }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

struct ProtocolCard: View {
    let entry: SecurityProtocol
    let record: ProtocolRecord
    let isLocked: Bool

    private var tint: Color { Theme.tint(entry.category) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: entry.category.symbolName)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(width: 40, height: 40)
                    .background { RoundedRectangle(cornerRadius: 11, style: .continuous).fill(tint.opacity(0.14)) }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.acronym).font(.headline)
                    Text(entry.name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }

                Spacer(minLength: 0)
                statusBadge
            }

            Text(entry.tagline)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                TagChip(text: entry.category.title, tint: tint)
                TagChip(text: entry.difficulty.title, tint: Theme.tint(entry.difficulty))
                if isLocked { TagChip(text: "Locked", systemImage: "lock.fill", tint: .secondary) }
                Spacer(minLength: 0)
                Text("\(entry.readingMinutes) min").font(.caption).foregroundStyle(.tertiary)
            }

            if !isLocked, record.quizTotal > 0 {
                VStack(alignment: .leading, spacing: 5) {
                    ProgressBar(value: record.bestScore, tint: tint)
                    Text("Best quiz score \(Int((record.bestScore * 100).rounded()))%")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .cardStyle(tint: tint)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder
    private var statusBadge: some View {
        if isLocked {
            Image(systemName: "lock.fill").font(.footnote).foregroundStyle(.secondary)
        } else if record.isMastered {
            Image(systemName: "checkmark.seal.fill").font(.footnote).foregroundStyle(.green)
        } else if record.isPassed {
            Image(systemName: "checkmark.circle.fill").font(.footnote).foregroundStyle(tint)
        }
    }

    private var label: String {
        var parts = ["\(entry.acronym), \(entry.name)", entry.tagline, entry.difficulty.title]
        if isLocked {
            parts.append("Locked. Requires the full library.")
        } else if record.isPassed {
            parts.append("Passed with \(Int((record.bestScore * 100).rounded())) percent")
        }
        return parts.joined(separator: ". ")
    }
}

struct GlossaryCard: View {
    let term: GlossaryTerm
    let catalog: Catalog

    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy) { isExpanded.toggle() }
            } label: {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(term.term).font(.headline).foregroundStyle(.primary)
                        Text(term.definition)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold)).foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    Label {
                        Text(term.whyItMatters)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "lightbulb.fill").foregroundStyle(Theme.accent)
                    }

                    if !term.seenIn.isEmpty {
                        Text("Seen in")
                            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        FlowLayout(spacing: 8) {
                            ForEach(term.seenIn, id: \.self) { id in
                                if let entry = catalog[id] {
                                    NavigationLink(value: ProtocolRoute(id: id)) {
                                        TagChip(text: entry.acronym, tint: Theme.tint(entry.category))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cardStyle()
    }
}
