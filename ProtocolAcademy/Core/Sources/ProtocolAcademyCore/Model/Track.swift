import Foundation

/// A curated, ordered path through several protocols.
///
/// New in this version: a flat A–Z list tells a learner nothing about where to start
/// or what builds on what. A track states an order and a reason for it.
public struct Track: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let title: String
    /// One line on who this track is for.
    public let summary: String
    /// What a learner should be able to do at the end.
    public let outcome: String
    public let symbolName: String
    /// Protocol identifiers, in teaching order.
    public let protocolIDs: [String]

    public var count: Int { protocolIDs.count }
}

/// A cross-cutting term that shows up across many protocols.
///
/// Also new: concepts like forward secrecy or replay resistance are the actual
/// transferable knowledge, and in a per-protocol layout they get re-explained in
/// isolation instead of being recognised as the same idea each time.
public struct GlossaryTerm: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let term: String
    public let definition: String
    /// Why it matters, in plain language.
    public let whyItMatters: String
    /// Protocols that demonstrate this term well.
    public let seenIn: [String]
}
