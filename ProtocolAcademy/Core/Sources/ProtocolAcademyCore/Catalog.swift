import Foundation

/// The whole content library, indexed and validated.
public struct Catalog: Sendable {
    public let protocols: [SecurityProtocol]
    public let tracks: [Track]
    public let glossary: [GlossaryTerm]

    private let protocolsByID: [String: SecurityProtocol]
    private let tracksByID: [String: Track]

    public static let protocolFiles = [
        "protocols-transport",
        "protocols-network",
        "protocols-identity",
        "protocols-wireless",
        "protocols-messaging",
        "protocols-infrastructure",
    ]

    private struct ProtocolFile: Decodable {
        let category: SecurityProtocol.Category
        let protocols: [SecurityProtocol]
    }

    private struct TracksFile: Decodable { let tracks: [Track] }
    private struct GlossaryFile: Decodable { let terms: [GlossaryTerm] }

    /// Anything structurally wrong with the content.
    ///
    /// Content is data, and data rots quietly — a typo in a protocol id would
    /// otherwise show up as a silently missing row rather than a failure.
    public enum ValidationError: LocalizedError, Equatable {
        case duplicateProtocolID(String)
        case duplicateTrackID(String)
        case duplicateGlossaryID(String)
        case trackReferencesUnknownProtocol(track: String, protocolID: String)
        case glossaryReferencesUnknownProtocol(term: String, protocolID: String)
        case relatedReferencesUnknownProtocol(from: String, to: String)
        case protocolInNoTrack(String)
        case categoryMismatch(protocolID: String, declared: String, file: String)

        public var errorDescription: String? {
            switch self {
            case .duplicateProtocolID(let id):
                "Two protocols share the id '\(id)'."
            case .duplicateTrackID(let id):
                "Two tracks share the id '\(id)'."
            case .duplicateGlossaryID(let id):
                "Two glossary terms share the id '\(id)'."
            case .trackReferencesUnknownProtocol(let track, let protocolID):
                "Track '\(track)' lists unknown protocol '\(protocolID)'."
            case .glossaryReferencesUnknownProtocol(let term, let protocolID):
                "Glossary term '\(term)' lists unknown protocol '\(protocolID)'."
            case .relatedReferencesUnknownProtocol(let from, let to):
                "Protocol '\(from)' links to unknown protocol '\(to)'."
            case .protocolInNoTrack(let id):
                "Protocol '\(id)' does not appear in any track, so it is unreachable from the Tracks tab."
            case .categoryMismatch(let protocolID, let declared, let file):
                "Protocol '\(protocolID)' declares category '\(declared)' but lives in \(file)."
            }
        }
    }

    public init(protocols: [SecurityProtocol], tracks: [Track], glossary: [GlossaryTerm]) throws {
        var problems: [ValidationError] = []

        var protocolIndex: [String: SecurityProtocol] = [:]
        for entry in protocols {
            if protocolIndex[entry.id] != nil { problems.append(.duplicateProtocolID(entry.id)) }
            protocolIndex[entry.id] = entry
        }

        var trackIndex: [String: Track] = [:]
        for track in tracks {
            if trackIndex[track.id] != nil { problems.append(.duplicateTrackID(track.id)) }
            trackIndex[track.id] = track
            for id in track.protocolIDs where protocolIndex[id] == nil {
                problems.append(.trackReferencesUnknownProtocol(track: track.id, protocolID: id))
            }
        }

        var glossaryIDs: Set<String> = []
        for term in glossary {
            if !glossaryIDs.insert(term.id).inserted { problems.append(.duplicateGlossaryID(term.id)) }
            for id in term.seenIn where protocolIndex[id] == nil {
                problems.append(.glossaryReferencesUnknownProtocol(term: term.id, protocolID: id))
            }
        }

        for entry in protocols {
            for id in entry.related where protocolIndex[id] == nil {
                problems.append(.relatedReferencesUnknownProtocol(from: entry.id, to: id))
            }
        }

        let tracked = Set(tracks.flatMap(\.protocolIDs))
        for entry in protocols where !tracked.contains(entry.id) {
            problems.append(.protocolInNoTrack(entry.id))
        }

        if let first = problems.first { throw first }

        self.protocols = protocols.sorted(by: Catalog.defaultOrder)
        self.tracks = tracks
        self.glossary = glossary.sorted { $0.term.localizedCompare($1.term) == .orderedAscending }
        self.protocolsByID = protocolIndex
        self.tracksByID = trackIndex
    }

    /// Free entries first, then by category, then easiest first, then by name.
    private static func defaultOrder(_ lhs: SecurityProtocol, _ rhs: SecurityProtocol) -> Bool {
        if lhs.tier != rhs.tier { return lhs.tier == .free }
        let lc = SecurityProtocol.Category.allCases.firstIndex(of: lhs.category) ?? 0
        let rc = SecurityProtocol.Category.allCases.firstIndex(of: rhs.category) ?? 0
        if lc != rc { return lc < rc }
        if lhs.difficulty.rank != rhs.difficulty.rank { return lhs.difficulty.rank < rhs.difficulty.rank }
        return lhs.name < rhs.name
    }

    public static func load(from provider: ContentProviding) throws -> Catalog {
        let decoder = JSONDecoder()
        var all: [SecurityProtocol] = []
        var problems: [ValidationError] = []

        for file in protocolFiles {
            let decoded = try decoder.decode(ProtocolFile.self, from: provider.data(named: file))
            for entry in decoded.protocols where entry.category != decoded.category {
                problems.append(.categoryMismatch(
                    protocolID: entry.id,
                    declared: entry.category.rawValue,
                    file: file
                ))
            }
            all.append(contentsOf: decoded.protocols)
        }
        if let first = problems.first { throw first }

        let tracks = try decoder.decode(TracksFile.self, from: provider.data(named: "tracks")).tracks
        let glossary = try decoder.decode(GlossaryFile.self, from: provider.data(named: "glossary")).terms
        return try Catalog(protocols: all, tracks: tracks, glossary: glossary)
    }

#if SWIFT_PACKAGE
    /// Loads from the package's own resource bundle.
    ///
    /// Xcode defines SWIFT_PACKAGE for local package targets too, so the iOS app
    /// gets the same bundle — there is exactly one copy of the content.
    public static func loadDefault() throws -> Catalog {
        try load(from: BundleContentProvider.package)
    }
#endif

    // MARK: - Lookup

    public subscript(id: String) -> SecurityProtocol? { protocolsByID[id] }

    public func track(_ id: String) -> Track? { tracksByID[id] }

    public func protocols(in track: Track) -> [SecurityProtocol] {
        track.protocolIDs.compactMap { protocolsByID[$0] }
    }

    public func protocols(in category: SecurityProtocol.Category) -> [SecurityProtocol] {
        protocols.filter { $0.category == category }
    }

    public func related(to entry: SecurityProtocol) -> [SecurityProtocol] {
        entry.related.compactMap { protocolsByID[$0] }
    }

    public var freeProtocols: [SecurityProtocol] { protocols.filter { $0.tier == .free } }
    public var premiumProtocols: [SecurityProtocol] { protocols.filter { $0.tier == .premium } }

    /// Protocols a learner can currently open.
    public func accessible(with entitlements: EntitlementSet) -> [SecurityProtocol] {
        protocols.filter { entitlements.canAccess($0) }
    }

    // MARK: - Search

    /// Matches names, acronyms, aliases, taglines, standards, and concept terms.
    public func search(_ query: String) -> [SecurityProtocol] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return protocols }
        return protocols.filter { entry in
            let haystack = [entry.name, entry.acronym, entry.tagline, entry.category.title]
                + entry.aka
                + entry.standards
                + entry.keyConcepts.map(\.term)
            return haystack.contains { $0.range(of: trimmed, options: .caseInsensitive) != nil }
        }
    }

    public func searchGlossary(_ query: String) -> [GlossaryTerm] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return glossary }
        return glossary.filter {
            $0.term.range(of: trimmed, options: .caseInsensitive) != nil
                || $0.definition.range(of: trimmed, options: .caseInsensitive) != nil
        }
    }
}
