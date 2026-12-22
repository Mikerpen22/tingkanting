import Observation

/// Where the app is. The tabs, links, Siri and Spotlight all move it through here.
@Observable @MainActor
final class Navigator {
    static let shared = Navigator()

    enum Section: Hashable { case check, risk, family, settings }

    var section = Section.check
    var checkPath: [CheckRoute] = []
    /// Counts arrivals from outside the app. An open sheet closes on each one, or it would hide what the person came for.
    private(set) var arrivals = 0

    func show(_ route: CheckRoute) {
        section = .check
        checkPath = [route]
        arrivals += 1
    }

    func showRisk() {
        section = .risk
        arrivals += 1
    }
}
