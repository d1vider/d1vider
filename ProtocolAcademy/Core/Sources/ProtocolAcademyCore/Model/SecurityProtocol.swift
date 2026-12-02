import Foundation

/// One security protocol and everything the app teaches about it.
///
/// Pure data: decoded from the bundled JSON, never mutated at runtime.
public struct SecurityProtocol: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let acronym: String
    public let category: Category
    public let tier: AccessTier
    public let difficulty: Difficulty
    public let readingMinutes: Int
    public let yearIntroduced: Int?
    public let ports: [String]
    public let standards: [String]
    /// Extra search aliases — what someone might type instead of the official name.
    public let aka: [String]
    /// Identifiers of protocols worth reading next to this one.
    public let related: [String]
    public let tagline: String
    public let overview: String
    public let howItWorks: [Step]
    public let keyConcepts: [KeyConcept]
    public let protects: [String]
    public let weaknesses: [String]
    public let realWorldUse: [String]
    /// The thing people routinely get wrong about this protocol.
    public let misconception: Misconception
    public let training: TrainingModule

    public struct Step: Codable, Hashable, Identifiable, Sendable {
        public let title: String
        public let detail: String
        public var id: String { title }
    }

    public struct KeyConcept: Codable, Hashable, Identifiable, Sendable {
        public let term: String
        public let definition: String
        public var id: String { term }
    }

    public struct Misconception: Codable, Hashable, Sendable {
        /// What people commonly believe.
        public let claim: String
        /// What is actually true.
        public let reality: String
    }

    public enum Category: String, Codable, CaseIterable, Identifiable, Sendable {
        case transport, network, identity, wireless, messaging, infrastructure

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .transport: "Transport & Web"
            case .network: "Network & VPN"
            case .identity: "Identity & Access"
            case .wireless: "Wireless & Ports"
            case .messaging: "Messaging & Email"
            case .infrastructure: "Infrastructure"
            }
        }

        public var symbolName: String {
            switch self {
            case .transport: "globe.americas"
            case .network: "network"
            case .identity: "person.badge.key"
            case .wireless: "wifi"
            case .messaging: "envelope.badge.shield.half.filled"
            case .infrastructure: "server.rack"
            }
        }
    }
}

public enum AccessTier: String, Codable, Sendable {
    /// Readable without any purchase.
    case free
    /// Requires the full-library entitlement.
    case premium
}

public enum Difficulty: String, Codable, CaseIterable, Sendable {
    case foundational, core, advanced

    public var title: String {
        switch self {
        case .foundational: "Foundational"
        case .core: "Core"
        case .advanced: "Advanced"
        }
    }

    /// Teaching order, easiest first.
    public var rank: Int {
        switch self {
        case .foundational: 0
        case .core: 1
        case .advanced: 2
        }
    }
}
