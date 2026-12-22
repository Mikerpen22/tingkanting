import Foundation
import Observation
import ScamKit

/// The rescues in progress. Kept across launches because people get interrupted by the very calls they're told to make,
/// and kept per loss because someone who sent money may also have given away a code.
@Observable @MainActor
final class RescueStore {
    struct Progress: Codable, Equatable {
        let loss: Loss
        var step = 0

        var isFinished: Bool { step >= loss.steps.count }
        var stepsLeft: Int { loss.steps.count - step }
    }

    private static let key = "rescues"

    /// The one on screen comes first.
    private var all: [Progress] = AppGroup.load(key, as: [Progress].self) ?? [] {
        didSet { AppGroup.save(all, as: Self.key) }
    }

    var progress: Progress? { all.first }
    var unfinished: [Progress] { all.filter { !$0.isFinished } }

    /// Carries on where the person stopped, if they had started.
    func start(_ loss: Loss) {
        let resumed = unfinished.first { $0.loss == loss } ?? Progress(loss: loss)
        all = [resumed] + all.filter { $0.loss != loss }
    }

    func move(by steps: Int) {
        guard let current = progress else { return }
        all = [Progress(loss: current.loss, step: min(max(0, current.step + steps), current.loss.steps.count))] + all.dropFirst()
    }

    func close() { all = Array(all.dropFirst()) }
}
