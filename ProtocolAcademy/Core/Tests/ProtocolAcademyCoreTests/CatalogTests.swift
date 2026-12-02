import Foundation
import Testing
@testable import ProtocolAcademyCore

/// Content integrity.
///
/// `Catalog.load` already rejects duplicates and dangling references, so these tests
/// mostly assert the things a structural check cannot see: that entries are actually
/// written, not stubbed, and that the free tier is a usable app on its own.
@Suite("Catalog")
struct CatalogTests {

    static let catalog: Catalog = {
        do { return try Catalog.load(from: BundleContentProvider.package) }
        catch { fatalError("content failed to load: \(error)") }
    }()

    var catalog: Catalog { Self.catalog }

    @Test("Loads every content file")
    func loads() throws {
        #expect(catalog.protocols.count == 25)
        #expect(catalog.tracks.count == 6)
        #expect(catalog.glossary.count == 24)
    }

    @Test("Free tier is a usable app on its own")
    func freeTier() {
        let free = catalog.freeProtocols
        #expect(free.count == 8)
        let ids = Set(free.map(\.id))
        // Someone who never pays should still leave understanding the basics.
        #expect(ids.isSuperset(of: ["tls13", "https", "ssh"]))
        #expect(free.allSatisfy { $0.training.lessons.count >= 3 })
    }

    @Test("Free protocols sort ahead of premium ones")
    func ordering() throws {
        let lastFree = try #require(catalog.protocols.lastIndex { $0.tier == .free })
        let firstPremium = try #require(catalog.protocols.firstIndex { $0.tier == .premium })
        #expect(lastFree < firstPremium)
    }

    @Test("Every category has content", arguments: SecurityProtocol.Category.allCases)
    func categoriesPopulated(category: SecurityProtocol.Category) {
        #expect(!catalog.protocols(in: category).isEmpty)
    }

    @Test("Every protocol is substantially written")
    func contentDepth() {
        for entry in catalog.protocols {
            #expect(!entry.name.isEmpty, "\(entry.id): name")
            #expect(entry.overview.count > 120, "\(entry.id): overview too thin")
            #expect(entry.howItWorks.count >= 4, "\(entry.id): needs 4+ steps")
            #expect(entry.keyConcepts.count >= 4, "\(entry.id): needs 4+ concepts")
            #expect(!entry.protects.isEmpty, "\(entry.id): protects")
            #expect(!entry.weaknesses.isEmpty, "\(entry.id): weaknesses")
            #expect(!entry.realWorldUse.isEmpty, "\(entry.id): realWorldUse")
            #expect(!entry.standards.isEmpty, "\(entry.id): standards")
            #expect(entry.readingMinutes > 0, "\(entry.id): readingMinutes")
            #expect(!entry.aka.isEmpty, "\(entry.id): no search aliases")
            #expect(!entry.related.isEmpty, "\(entry.id): no cross-links")
            #expect(entry.misconception.claim.count > 20, "\(entry.id): misconception claim")
            #expect(entry.misconception.reality.count > 40, "\(entry.id): misconception reality")
        }
    }

    @Test("Training modules are well formed")
    func training() throws {
        var lessonTotal = 0
        var questionTotal = 0

        for entry in catalog.protocols {
            let module = entry.training
            #expect(module.lessons.count >= 3, "\(entry.id): fewer than 3 lessons")
            #expect(module.quiz.count >= 3, "\(entry.id): fewer than 3 questions")
            #expect(module.stepCount == module.lessons.count + module.quiz.count)
            lessonTotal += module.lessons.count
            questionTotal += module.quiz.count

            for lesson in module.lessons {
                #expect(lesson.body.count > 200, "\(lesson.id): body too short to teach anything")
                #expect(!lesson.takeaway.isEmpty, "\(lesson.id): takeaway")
            }

            for question in module.quiz {
                #expect(question.options.count == 4, "\(question.id): expected 4 options")
                #expect(question.options.indices.contains(question.answerIndex),
                        "\(question.id): answerIndex out of range")
                #expect(Set(question.options).count == 4, "\(question.id): duplicate options")
                #expect(!question.explanation.isEmpty, "\(question.id): explanation")
                #expect(question.isCorrect(question.answerIndex))
                let wrong = try #require(question.options.indices.first { $0 != question.answerIndex })
                #expect(!question.isCorrect(wrong))
            }

            #expect(Set(module.lessons.map(\.id)).count == module.lessons.count,
                    "\(entry.id): duplicate lesson id")
            #expect(Set(module.quiz.map(\.id)).count == module.quiz.count,
                    "\(entry.id): duplicate question id")
        }

        #expect(lessonTotal == 75)
        #expect(questionTotal == 75)
    }

    @Test("Cross-links are symmetric-ish and never self-referential")
    func crossLinks() {
        for entry in catalog.protocols {
            #expect(!entry.related.contains(entry.id), "\(entry.id) links to itself")
            #expect(catalog.related(to: entry).count == entry.related.count,
                    "\(entry.id) has an unresolvable link")
        }
    }

    @Test("Tracks cover the whole library in a sensible order")
    func tracks() {
        let covered = Set(catalog.tracks.flatMap(\.protocolIDs))
        #expect(covered.count == catalog.protocols.count)

        for track in catalog.tracks {
            let entries = catalog.protocols(in: track)
            #expect(entries.count == track.protocolIDs.count, "\(track.id): unresolvable entry")
            #expect(entries.count >= 3, "\(track.id): too short to be a track")
            #expect(!track.outcome.isEmpty, "\(track.id): no stated outcome")
            // A track a free user cannot start is just an advert.
            #expect(entries.contains { $0.tier == .free }, "\(track.id): no free entry point")
        }
    }

    @Test("Glossary terms point at protocols that demonstrate them")
    func glossary() {
        for term in catalog.glossary {
            #expect(!term.seenIn.isEmpty, "\(term.id): no examples")
            #expect(term.definition.count > 40, "\(term.id): definition too thin")
            #expect(term.whyItMatters.count > 40, "\(term.id): no reason given")
            for id in term.seenIn {
                #expect(catalog[id] != nil, "\(term.id) references unknown \(id)")
            }
        }
    }

    @Test("Search finds protocols by name, acronym, alias, and standard")
    func search() {
        #expect(catalog.search("kerberos").contains { $0.id == "kerberos" })
        #expect(catalog.search("WPA3").contains { $0.id == "wpa3" })
        #expect(catalog.search("rfc 8446").contains { $0.id == "tls13" })
        #expect(catalog.search("passkey").contains { $0.id == "fido2" })
        // Aliases are the new part: nobody searches for "IEEE 802.1X and EAP".
        #expect(catalog.search("NAC").contains { $0.id == "dot1x" })
        #expect(catalog.search("gpg").contains { $0.id == "openpgp" })
        #expect(catalog.search("golden ticket").contains { $0.id == "kerberos" })
        #expect(catalog.search("   ").count == catalog.protocols.count)
        #expect(catalog.search("zzzznotaprotocol").isEmpty)
    }

    @Test("Glossary search matches term and definition text")
    func glossarySearch() {
        #expect(catalog.searchGlossary("forward").contains { $0.id == "forward-secrecy" })
        #expect(catalog.searchGlossary("replay").isEmpty == false)
        #expect(catalog.searchGlossary("").count == catalog.glossary.count)
    }

    @Test("Lookup by id")
    func lookup() {
        #expect(catalog["wireguard"]?.acronym == "WireGuard")
        #expect(catalog["nope"] == nil)
        #expect(catalog.track("identity")?.title == "Identity & Single Sign-On")
    }
}

/// The validator itself — these are the failures it is supposed to catch.
@Suite("Catalog validation")
struct CatalogValidationTests {

    private func sample(id: String, tier: AccessTier = .free, related: [String] = []) -> SecurityProtocol {
        SecurityProtocol(
            id: id, name: id, acronym: id, category: .transport, tier: tier,
            difficulty: .core, readingMinutes: 1, yearIntroduced: nil, ports: [],
            standards: ["x"], aka: [], related: related, tagline: "t", overview: "o",
            howItWorks: [], keyConcepts: [], protects: [], weaknesses: [], realWorldUse: [],
            misconception: .init(claim: "c", reality: "r"),
            training: TrainingModule(lessons: [], quiz: [])
        )
    }

    private func track(_ id: String, _ ids: [String]) -> Track {
        Track(id: id, title: id, summary: "s", outcome: "o", symbolName: "x", protocolIDs: ids)
    }

    @Test("Rejects duplicate protocol ids")
    func duplicates() {
        #expect(throws: Catalog.ValidationError.duplicateProtocolID("a")) {
            try Catalog(protocols: [sample(id: "a"), sample(id: "a")],
                        tracks: [track("t", ["a"])], glossary: [])
        }
    }

    @Test("Rejects a track pointing at a protocol that does not exist")
    func danglingTrack() {
        #expect(throws: Catalog.ValidationError.trackReferencesUnknownProtocol(track: "t", protocolID: "ghost")) {
            try Catalog(protocols: [sample(id: "a")],
                        tracks: [track("t", ["a", "ghost"])], glossary: [])
        }
    }

    @Test("Rejects a protocol that no track includes")
    func orphanProtocol() {
        #expect(throws: Catalog.ValidationError.protocolInNoTrack("b")) {
            try Catalog(protocols: [sample(id: "a"), sample(id: "b")],
                        tracks: [track("t", ["a"])], glossary: [])
        }
    }

    @Test("Rejects a broken cross-link")
    func danglingRelated() {
        #expect(throws: Catalog.ValidationError.relatedReferencesUnknownProtocol(from: "a", to: "ghost")) {
            try Catalog(protocols: [sample(id: "a", related: ["ghost"])],
                        tracks: [track("t", ["a"])], glossary: [])
        }
    }

    @Test("Accepts a minimal valid catalog")
    func minimal() throws {
        let catalog = try Catalog(protocols: [sample(id: "a")], tracks: [track("t", ["a"])], glossary: [])
        #expect(catalog.protocols.count == 1)
    }
}
