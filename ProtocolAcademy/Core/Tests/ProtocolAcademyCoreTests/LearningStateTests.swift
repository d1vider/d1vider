import Foundation
import Testing
@testable import ProtocolAcademyCore

/// A fixed clock. Every time-dependent rule below is exercised against explicit
/// dates rather than whatever `Date.now` happens to be — the previous version's
/// pacing logic could not be tested at all for this reason.
private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private func day(_ n: Double) -> Date { t0.addingTimeInterval(n * 86_400) }

@Suite("Learning state")
struct LearningStateTests {

    @Test("A fresh record is empty")
    func fresh() {
        let state = LearningState()
        let record = state["tls13"]
        #expect(!record.opened)
        #expect(!record.isPassed)
        #expect(record.bestScore == 0)
        #expect(record.dueDate == nil)
        #expect(state.isEmpty)
    }

    @Test("Opening is recorded once and does not bump the timestamp again")
    func opening() {
        var state = LearningState()
        state.apply(.openedProtocol("ssh", at: t0))
        state.apply(.openedProtocol("ssh", at: day(5)))
        #expect(state["ssh"].opened)
        #expect(state["ssh"].lastStudied == t0)
    }

    @Test("Lessons are deduplicated")
    func lessons() {
        var state = LearningState()
        state.apply(.readLesson(id: "ssh-l1", protocolID: "ssh", at: t0))
        state.apply(.readLesson(id: "ssh-l1", protocolID: "ssh", at: day(1)))
        state.apply(.readLesson(id: "ssh-l2", protocolID: "ssh", at: day(1)))
        #expect(state["ssh"].lessonsRead == ["ssh-l1", "ssh-l2"])
        #expect(state["ssh"].lastStudied == day(1))
    }

    @Test("A worse retake never lowers the best score")
    func bestScore() {
        var state = LearningState()
        state.apply(.finishedQuiz(QuizResult(protocolID: "https", correct: 3, total: 3), at: t0))
        state.apply(.finishedQuiz(QuizResult(protocolID: "https", correct: 1, total: 3), at: day(1)))

        let record = state["https"]
        #expect(record.bestCorrect == 3)
        #expect(record.attempts == 2)
        #expect(record.isMastered)
    }

    @Test("Pass threshold is 70%")
    func threshold() {
        #expect(!QuizResult(protocolID: "x", correct: 2, total: 3).passed)   // 66%
        #expect(QuizResult(protocolID: "x", correct: 3, total: 3).passed)
        #expect(QuizResult(protocolID: "x", correct: 7, total: 10).passed)
        #expect(QuizResult(protocolID: "x", correct: 1, total: 4).percentText == "25%")
        #expect(QuizResult(protocolID: "x", correct: 0, total: 0).score == 0)
        #expect(!QuizResult(protocolID: "x", correct: 0, total: 0).passed)
    }

    @Test("Reset clears everything")
    func reset() {
        var state = LearningState()
        state.apply(.finishedQuiz(QuizResult(protocolID: "dnssec", correct: 3, total: 3), at: t0))
        state.apply(.reset)
        #expect(state.isEmpty)
    }

    @Test("The reducer is deterministic and replayable")
    func replay() {
        let events: [LearningEvent] = [
            .openedProtocol("tls13", at: t0),
            .readLesson(id: "tls13-l1", protocolID: "tls13", at: t0),
            .finishedQuiz(QuizResult(protocolID: "tls13", correct: 2, total: 3), at: day(1)),
            .finishedQuiz(QuizResult(protocolID: "tls13", correct: 3, total: 3), at: day(2)),
        ]
        let a = events.reduce(into: LearningState()) { $0.apply($1) }
        let b = events.reduce(into: LearningState()) { $0.apply($1) }
        #expect(a == b)
        #expect(a["tls13"].passStreak == 1, "the failed attempt should not count toward the streak")
    }

    @Test("State survives a Codable round trip")
    func codable() throws {
        var state = LearningState()
        state.apply(.finishedQuiz(QuizResult(protocolID: "ipsec", correct: 3, total: 3), at: t0))
        state.apply(.readLesson(id: "ipsec-l1", protocolID: "ipsec", at: t0))

        let data = try JSONEncoder().encode(state)
        let restored = try JSONDecoder().decode(LearningState.self, from: data)
        #expect(restored == state)
        #expect(restored["ipsec"].dueDate == state["ipsec"].dueDate)
    }
}

@Suite("Review scheduling")
struct ReviewSchedulerTests {

    @Test("Intervals expand as the streak grows")
    func ladder() {
        #expect(ReviewScheduler.interval(forPassStreak: 0) == 1)
        #expect(ReviewScheduler.interval(forPassStreak: 1) == 1)
        #expect(ReviewScheduler.interval(forPassStreak: 2) == 3)
        #expect(ReviewScheduler.interval(forPassStreak: 3) == 7)
        #expect(ReviewScheduler.interval(forPassStreak: 4) == 21)
        #expect(ReviewScheduler.interval(forPassStreak: 5) == 60)
        #expect(ReviewScheduler.interval(forPassStreak: 99) == 60, "the ladder caps rather than running away")
    }

    @Test("Passing schedules the next review further out each time")
    func scheduling() {
        var state = LearningState()
        state.apply(.finishedQuiz(QuizResult(protocolID: "ssh", correct: 3, total: 3), at: t0))
        #expect(state["ssh"].dueDate == day(1))

        state.apply(.finishedQuiz(QuizResult(protocolID: "ssh", correct: 3, total: 3), at: day(1)))
        #expect(state["ssh"].passStreak == 2)
        #expect(state["ssh"].dueDate == day(4), "second pass pushes review out three days")

        state.apply(.finishedQuiz(QuizResult(protocolID: "ssh", correct: 3, total: 3), at: day(4)))
        #expect(state["ssh"].dueDate == day(11))
    }

    @Test("Failing resets the ladder and brings the protocol back tomorrow")
    func failureResets() {
        var state = LearningState()
        for d in [0.0, 1.0, 4.0] {
            state.apply(.finishedQuiz(QuizResult(protocolID: "saml", correct: 3, total: 3), at: day(d)))
        }
        #expect(state["saml"].passStreak == 3)

        state.apply(.finishedQuiz(QuizResult(protocolID: "saml", correct: 1, total: 3), at: day(11)))
        #expect(state["saml"].passStreak == 0)
        #expect(state["saml"].dueDate == day(12))
        #expect(state["saml"].isPassed, "the best score still stands — only the review ladder resets")
    }

    @Test("Due only once the date has arrived")
    func dueness() {
        var state = LearningState()
        state.apply(.finishedQuiz(QuizResult(protocolID: "ssh", correct: 3, total: 3), at: t0))
        #expect(!state["ssh"].isDue(on: day(0.5)))
        #expect(state["ssh"].isDue(on: day(1)))
        #expect(state["ssh"].isDue(on: day(30)))
        #expect(!LearningState()["ssh"].isDue(on: day(30)), "never studied is not the same as due")
    }
}
