import Foundation

/// Lessons followed by a quiz, attached to one protocol.
public struct TrainingModule: Codable, Hashable, Sendable {
    public let lessons: [Lesson]
    public let quiz: [QuizQuestion]

    /// Every screen in the flow: each lesson, then each question.
    public var stepCount: Int { lessons.count + quiz.count }
}

public struct Lesson: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let body: String
    public let takeaway: String
}

public struct QuizQuestion: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let prompt: String
    public let options: [String]
    public let answerIndex: Int
    public let explanation: String

    public func isCorrect(_ index: Int) -> Bool { index == answerIndex }
}

/// The outcome of one completed quiz attempt.
public struct QuizResult: Hashable, Sendable {
    /// Score at or above which a protocol counts as passed.
    public static let passMark = 0.7

    public let protocolID: String
    public let correct: Int
    public let total: Int

    public init(protocolID: String, correct: Int, total: Int) {
        self.protocolID = protocolID
        self.correct = correct
        self.total = total
    }

    public var score: Double { total == 0 ? 0 : Double(correct) / Double(total) }
    public var passed: Bool { total > 0 && score >= Self.passMark }
    public var isPerfect: Bool { total > 0 && correct == total }
    public var percentText: String { "\(Int((score * 100).rounded()))%" }
}
