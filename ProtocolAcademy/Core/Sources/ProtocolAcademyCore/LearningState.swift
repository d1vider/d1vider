import Foundation

/// What the learner has done with one protocol.
public struct ProtocolRecord: Codable, Hashable, Sendable {
    public var opened = false
    public var lessonsRead: Set<String> = []
    public var attempts = 0
    public var bestCorrect = 0
    public var quizTotal = 0
    /// Consecutive passing attempts. Drives how far out the next review is scheduled.
    public var passStreak = 0
    public var lastStudied: Date?
    /// When this protocol should come back for review. Nil until it is first passed.
    public var dueDate: Date?

    public init() {}

    public var bestScore: Double { quizTotal == 0 ? 0 : Double(bestCorrect) / Double(quizTotal) }
    public var isPassed: Bool { quizTotal > 0 && bestScore >= QuizResult.passMark }
    public var isMastered: Bool { quizTotal > 0 && bestCorrect == quizTotal }

    public func isDue(on date: Date) -> Bool {
        guard let dueDate else { return false }
        return dueDate <= date
    }
}

/// Everything the app remembers about a learner, as one value.
///
/// Changed from the previous design on purpose: state moves only through `apply`,
/// so a sequence of events always produces the same state. That makes the scoring
/// and review rules testable without a device, a clock, or a UI.
public struct LearningState: Codable, Hashable, Sendable {
    public private(set) var records: [String: ProtocolRecord]

    public init(records: [String: ProtocolRecord] = [:]) {
        self.records = records
    }

    public subscript(protocolID: String) -> ProtocolRecord {
        records[protocolID] ?? ProtocolRecord()
    }

    public var isEmpty: Bool { records.isEmpty }

    // MARK: - Reducer

    public mutating func apply(_ event: LearningEvent) {
        switch event {
        case .openedProtocol(let id, let date):
            var record = self[id]
            guard !record.opened else { return }
            record.opened = true
            record.lastStudied = date
            records[id] = record

        case .readLesson(let lessonID, let protocolID, let date):
            var record = self[protocolID]
            guard record.lessonsRead.insert(lessonID).inserted else { return }
            record.lastStudied = date
            records[protocolID] = record

        case .finishedQuiz(let result, let date):
            var record = self[result.protocolID]
            record.attempts += 1
            record.quizTotal = result.total
            record.bestCorrect = max(record.bestCorrect, result.correct)
            record.lastStudied = date
            if result.passed {
                record.passStreak += 1
                record.dueDate = ReviewScheduler.nextReview(after: date, passStreak: record.passStreak)
            } else {
                // A failed attempt resets the ladder: the material clearly is not stuck yet.
                record.passStreak = 0
                record.dueDate = ReviewScheduler.nextReview(after: date, passStreak: 0)
            }
            records[result.protocolID] = record

        case .reset:
            records = [:]
        }
    }

    public func applying(_ event: LearningEvent) -> LearningState {
        var copy = self
        copy.apply(event)
        return copy
    }
}

public enum LearningEvent: Hashable, Sendable {
    case openedProtocol(String, at: Date)
    case readLesson(id: String, protocolID: String, at: Date)
    case finishedQuiz(QuizResult, at: Date)
    case reset
}

/// Decides when a passed protocol should come back.
///
/// A deliberately simple expanding ladder rather than full SM-2: the app has no
/// per-question grading, so the only signal is whether the quiz was passed. Getting
/// fancier than the available signal would be false precision.
public enum ReviewScheduler {
    /// Days until the next review, indexed by pass streak.
    public static let intervalDays: [Double] = [1, 3, 7, 21, 60]

    public static func interval(forPassStreak streak: Int) -> Double {
        guard streak > 0 else { return intervalDays[0] }
        let index = min(streak - 1, intervalDays.count - 1)
        return intervalDays[index]
    }

    public static func nextReview(after date: Date, passStreak: Int) -> Date {
        date.addingTimeInterval(interval(forPassStreak: passStreak) * 86_400)
    }
}
