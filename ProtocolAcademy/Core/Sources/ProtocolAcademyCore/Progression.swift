import Foundation

/// Read-only derived answers about a learner's position in the library.
///
/// Combining catalog, progress, and entitlements in one place keeps "what should I
/// study next" out of the views, where it was previously spread across three of them.
public struct Progression: Sendable {
    public let catalog: Catalog
    public let state: LearningState
    public let entitlements: EntitlementSet

    public init(catalog: Catalog, state: LearningState, entitlements: EntitlementSet) {
        self.catalog = catalog
        self.state = state
        self.entitlements = entitlements
    }

    /// Protocols the learner can currently open.
    public var accessible: [SecurityProtocol] { catalog.accessible(with: entitlements) }

    // MARK: - Totals

    public var passedCount: Int { accessible.filter { state[$0.id].isPassed }.count }
    public var masteredCount: Int { accessible.filter { state[$0.id].isMastered }.count }
    public var lessonsRead: Int { accessible.reduce(0) { $0 + state[$1.id].lessonsRead.count } }

    public var totalLessonsAvailable: Int {
        accessible.reduce(0) { $0 + $1.training.lessons.count }
    }

    /// Share of the unlocked library that has been passed, 0...1.
    public var overallProgress: Double {
        let pool = accessible
        guard !pool.isEmpty else { return 0 }
        return Double(passedCount) / Double(pool.count)
    }

    // MARK: - Review

    /// Passed protocols whose review interval has elapsed, soonest-due first.
    public func dueForReview(on date: Date) -> [SecurityProtocol] {
        accessible
            .filter { state[$0.id].isDue(on: date) }
            .sorted { lhs, rhs in
                let l = state[lhs.id].dueDate ?? .distantFuture
                let r = state[rhs.id].dueDate ?? .distantFuture
                return l == r ? lhs.name < rhs.name : l < r
            }
    }

    public func dueCount(on date: Date) -> Int { dueForReview(on: date).count }

    // MARK: - What next

    /// The single best thing to do right now.
    ///
    /// Review beats new material — there is no point unlocking a thirteenth protocol
    /// while the third is fading.
    public func suggestedNext(on date: Date) -> Suggestion? {
        if let due = dueForReview(on: date).first {
            return Suggestion(entry: due, reason: .reviewDue)
        }
        if let continuing = nextInStartedTrack() {
            return Suggestion(entry: continuing.entry, reason: .continueTrack(continuing.track))
        }
        if let fresh = easiestUnpassed() {
            return Suggestion(entry: fresh, reason: .startHere)
        }
        return nil
    }

    public struct Suggestion: Sendable, Equatable {
        public let entry: SecurityProtocol
        public let reason: Reason

        public enum Reason: Sendable, Equatable {
            case reviewDue
            case continueTrack(Track)
            case startHere
        }

        public var headline: String {
            switch reason {
            case .reviewDue: "Due for review"
            case .continueTrack(let track): "Continue \(track.title)"
            case .startHere: "Start here"
            }
        }
    }

    /// The next unpassed protocol in whichever started track is furthest along.
    private func nextInStartedTrack() -> (track: Track, entry: SecurityProtocol)? {
        let started = catalog.tracks
            .map { ($0, progress(for: $0)) }
            .filter { $0.1.passed > 0 && $0.1.nextUp != nil }
            .sorted { $0.1.fraction > $1.1.fraction }
        guard let (track, progress) = started.first, let next = progress.nextUp else { return nil }
        return (track, next)
    }

    private func easiestUnpassed() -> SecurityProtocol? {
        accessible
            .filter { !state[$0.id].isPassed }
            .min {
                $0.difficulty.rank == $1.difficulty.rank
                    ? $0.name < $1.name
                    : $0.difficulty.rank < $1.difficulty.rank
            }
    }

    // MARK: - Tracks

    public struct TrackProgress: Sendable, Equatable {
        public let track: Track
        /// Protocols in this track the learner can actually open.
        public let unlocked: Int
        public let passed: Int
        public let total: Int
        /// Next unpassed, unlocked protocol in track order.
        public let nextUp: SecurityProtocol?

        public var fraction: Double { total == 0 ? 0 : Double(passed) / Double(total) }
        public var isComplete: Bool { total > 0 && passed == total }
        public var isLockedBeyond: Bool { unlocked < total }
    }

    public func progress(for track: Track) -> TrackProgress {
        let entries = catalog.protocols(in: track)
        let openable = entries.filter { entitlements.canAccess($0) }
        return TrackProgress(
            track: track,
            unlocked: openable.count,
            passed: entries.filter { state[$0.id].isPassed }.count,
            total: entries.count,
            nextUp: openable.first { !state[$0.id].isPassed }
        )
    }

    public var trackProgress: [TrackProgress] { catalog.tracks.map(progress(for:)) }

    // MARK: - Breakdowns

    public struct CategoryProgress: Sendable, Equatable {
        public let category: SecurityProtocol.Category
        public let passed: Int
        public let total: Int
        public var fraction: Double { total == 0 ? 0 : Double(passed) / Double(total) }
    }

    public var categoryProgress: [CategoryProgress] {
        SecurityProtocol.Category.allCases.compactMap { category in
            let pool = accessible.filter { $0.category == category }
            guard !pool.isEmpty else { return nil }
            return CategoryProgress(
                category: category,
                passed: pool.filter { state[$0.id].isPassed }.count,
                total: pool.count
            )
        }
    }

    public func recentlyStudied(limit: Int = 8) -> [SecurityProtocol] {
        accessible
            .filter { state[$0.id].lastStudied != nil }
            .sorted { (state[$0.id].lastStudied ?? .distantPast) > (state[$1.id].lastStudied ?? .distantPast) }
            .prefix(limit)
            .map { $0 }
    }
}
