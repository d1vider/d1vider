import Foundation
import Testing
@testable import ProtocolAcademyCore

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private func day(_ n: Double) -> Date { t0.addingTimeInterval(n * 86_400) }

@Suite("Progression")
struct ProgressionTests {

    private var catalog: Catalog { CatalogTests.catalog }

    private func progression(
        _ state: LearningState = LearningState(),
        owning products: Set<StoreProductID> = []
    ) -> Progression {
        Progression(catalog: catalog, state: state, entitlements: EntitlementSet(owning: products))
    }

    private func passing(_ ids: [String], at date: Date = t0) -> LearningState {
        var state = LearningState()
        for id in ids {
            state.apply(.finishedQuiz(QuizResult(protocolID: id, correct: 3, total: 3), at: date))
        }
        return state
    }

    @Test("A free user's totals are scoped to what they can open")
    func scoping() {
        let free = progression()
        #expect(free.accessible.count == catalog.freeProtocols.count)

        let paid = progression(owning: [.fullLibrary])
        #expect(paid.accessible.count == catalog.protocols.count)
    }

    @Test("Passing everything free reads as 100% for a free user")
    func overall() {
        let state = passing(catalog.freeProtocols.map(\.id))
        #expect(progression(state).overallProgress == 1.0)
        // The same progress against the full library is partial.
        #expect(progression(state, owning: [.fullLibrary]).overallProgress < 1.0)
    }

    @Test("Only passing scores count toward completion")
    func counting() {
        var state = LearningState()
        state.apply(.finishedQuiz(QuizResult(protocolID: "tls13", correct: 3, total: 3), at: t0))
        state.apply(.finishedQuiz(QuizResult(protocolID: "https", correct: 2, total: 3), at: t0))
        state.apply(.readLesson(id: "ssh-l1", protocolID: "ssh", at: t0))

        let p = progression(state)
        #expect(p.passedCount == 1)
        #expect(p.masteredCount == 1)
        #expect(p.lessonsRead == 1)
    }

    @Test("Nothing is due before anything has been studied")
    func noReviewsYet() {
        #expect(progression().dueForReview(on: day(365)).isEmpty)
        #expect(progression().dueCount(on: day(365)) == 0)
    }

    @Test("Reviews come due and sort soonest-first")
    func reviewQueue() {
        var state = LearningState()
        state.apply(.finishedQuiz(QuizResult(protocolID: "tls13", correct: 3, total: 3), at: t0))
        // Two passes pushes ssh out to day 4, so tls13 (day 1) is due first.
        state.apply(.finishedQuiz(QuizResult(protocolID: "ssh", correct: 3, total: 3), at: t0))
        state.apply(.finishedQuiz(QuizResult(protocolID: "ssh", correct: 3, total: 3), at: day(1)))

        #expect(progression(state).dueForReview(on: day(0.5)).isEmpty)

        let dueOnDay1 = progression(state).dueForReview(on: day(1))
        #expect(dueOnDay1.map(\.id) == ["tls13"])

        let dueOnDay5 = progression(state).dueForReview(on: day(5)).map(\.id)
        #expect(dueOnDay5 == ["tls13", "ssh"], "earliest due date first")
    }

    @Test("A locked protocol is never suggested or counted")
    func lockedNeverSurfaces() throws {
        // Pretend the learner somehow has progress on a premium protocol but no
        // entitlement — a stale record after a refund, for instance.
        let paid = try #require(catalog.premiumProtocols.first)
        let state = passing([paid.id])

        let free = progression(state)
        #expect(!free.accessible.contains { $0.id == paid.id })
        #expect(free.dueForReview(on: day(400)).allSatisfy { $0.tier == .free })
        #expect(free.suggestedNext(on: day(400))?.entry.tier == .free)
    }

    @Test("Review beats new material")
    func reviewWins() throws {
        let state = passing(["tls13"])
        let suggestion = try #require(progression(state).suggestedNext(on: day(2)))
        #expect(suggestion.entry.id == "tls13")
        #expect(suggestion.reason == .reviewDue)
        #expect(suggestion.headline == "Due for review")
    }

    @Test("With nothing due, a started track is continued")
    func continuesTrack() throws {
        // https and tls13 are the first two of web-foundations; pass them, then ask
        // on a day when neither is due yet.
        let state = passing(["https", "tls13"], at: t0)
        let suggestion = try #require(progression(state).suggestedNext(on: day(0.5)))

        guard case .continueTrack(let track) = suggestion.reason else {
            Issue.record("expected a track continuation, got \(suggestion.reason)")
            return
        }
        #expect(track.id == "web-foundations")
        #expect(suggestion.entry.id == "dnssec", "the next unpassed, unlocked entry in track order")
    }

    @Test("A brand new learner is pointed at something foundational")
    func startHere() throws {
        let suggestion = try #require(progression().suggestedNext(on: t0))
        #expect(suggestion.reason == .startHere)
        #expect(suggestion.entry.tier == .free)
        #expect(suggestion.entry.difficulty == .foundational)
    }

    @Test("Nothing left to suggest once everything is passed and not yet due")
    func allDone() {
        let state = passing(catalog.protocols.map(\.id))
        let p = progression(state, owning: [.pro])
        #expect(p.suggestedNext(on: day(0.5)) == nil)
        #expect(p.overallProgress == 1.0)
    }

    @Test("Track progress reports locking honestly")
    func trackProgress() throws {
        let identity = try #require(catalog.track("identity"))

        let free = progression().progress(for: identity)
        #expect(free.total == 5)
        #expect(free.unlocked == 1, "only OAuth 2.0 is free in this track")
        #expect(free.isLockedBeyond)
        #expect(free.nextUp?.id == "oauth2")
        #expect(free.fraction == 0)

        let paid = progression(owning: [.fullLibrary]).progress(for: identity)
        #expect(paid.unlocked == 5)
        #expect(!paid.isLockedBeyond)
    }

    @Test("A completed track reports complete")
    func completedTrack() throws {
        let track = try #require(catalog.track("web-foundations"))
        let state = passing(track.protocolIDs)
        let progress = progression(state, owning: [.fullLibrary]).progress(for: track)
        #expect(progress.isComplete)
        #expect(progress.nextUp == nil)
        #expect(progress.fraction == 1.0)
    }

    @Test("Category breakdown only lists categories the learner can see")
    func categories() {
        let free = progression().categoryProgress
        #expect(!free.isEmpty)
        #expect(free.allSatisfy { $0.total > 0 })

        let paid = progression(owning: [.fullLibrary]).categoryProgress
        #expect(paid.count == SecurityProtocol.Category.allCases.count)
    }

    @Test("Recently studied is newest-first and bounded")
    func recent() {
        var state = LearningState()
        state.apply(.openedProtocol("tls13", at: t0))
        state.apply(.openedProtocol("ssh", at: day(2)))
        state.apply(.openedProtocol("https", at: day(1)))

        let recent = progression(state).recentlyStudied(limit: 2)
        #expect(recent.map(\.id) == ["ssh", "https"])
    }
}
