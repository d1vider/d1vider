import Foundation
import Observation
import ProtocolAcademyCore

/// Persists `LearningState` and is the only thing allowed to mutate it.
///
/// All the rules live in the core reducer; this is storage and change notification,
/// nothing more. Progress never leaves the device, which is what lets the privacy
/// manifest declare no data collection.
@MainActor
@Observable
final class ProgressRepository {
    private static let storageKey = "learning.state.v2"

    private let defaults: UserDefaults
    private(set) var state: LearningState

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(LearningState.self, from: data) {
            self.state = decoded
        } else {
            self.state = LearningState()
        }
    }

    func apply(_ event: LearningEvent) {
        state.apply(event)
        save()
    }

    func reset() {
        apply(.reset)
        defaults.removeObject(forKey: Self.storageKey)
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
