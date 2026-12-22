import Foundation
import Observation
import ScamKit

/// What's happening in Taiwan right now. It starts from what the app shipped with, so the screen is never empty.
@Observable @MainActor
final class RiskStore {
    /// Background refresh and the screens must share one copy, or the older one overwrites the newer.
    static let shared = RiskStore()

    struct Snapshot: Codable, Equatable {
        static let key = "risk"

        var daily = FraudStats.bundledDay
        var monthly = FraudStats.bundledMonth
        var cases = CaseStory.bundled
        var breaches = Breach.archive
        var withdrawn: Set<Breach.ID> = []
        var seen: Set<Breach.ID> = Set(Breach.archive.map(\.id))
        var updated: Date?
    }

    private static let followedKey = "followed"
    /// How long an incident stays on the list.
    private static let recent: TimeInterval = 120 * 24 * 3600
    /// The sources change every few hours at most.
    private static let fresh: TimeInterval = 3600

    private init() {}

    private(set) var snapshot = AppGroup.load(Snapshot.key, as: Snapshot.self) ?? Snapshot() {
        didSet { AppGroup.save(snapshot, as: Snapshot.key) }
    }
    private(set) var isRefreshing = false
    /// True when the last attempt couldn't get the police's figures.
    private(set) var isOutdated = false

    /// Companies the person uses, so a breach there is about them.
    private(set) var followed: Set<String> = AppGroup.load(followedKey, as: Set<String>.self) ?? [] {
        didSet { AppGroup.save(followed, as: Self.followedKey) }
    }

    func isFollowed(_ breach: Breach) -> Bool { breach.organisationID.map(followed.contains) ?? false }

    /// Followed companies first, then newest.
    var breaches: [Breach] { snapshot.breaches.filter(isFollowed) + snapshot.breaches.filter { !isFollowed($0) } }

    var unseenAlerts: Int { snapshot.breaches.count { isFollowed($0) && !snapshot.seen.contains($0.id) } }

    func markSeen() { snapshot.seen = Set(snapshot.breaches.map(\.id)) }

    func setFollowing(_ id: String, _ isOn: Bool) {
        followed = isOn ? followed.union([id]) : followed.subtracting([id])
    }

    /// Coming back from Control Center shouldn't ask the police's server for everything again.
    func refreshIfStale() async {
        guard isOutdated || snapshot.updated.map({ abs($0.timeIntervalSinceNow) > Self.fresh }) ?? true else { return }
        await refresh()
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        async let daily = Feed.daily()
        async let monthly = Feed.monthly()
        async let cases = Feed.cases()
        async let filings = Feed.filings()
        async let curated = Feed.curated()
        async let withdrawn = Feed.withdrawn()
        let (day, month, stories, found, confirmed, takenBack) = await (daily, monthly, cases, filings, curated, withdrawn)
        let known = Set(snapshot.breaches.map(\.id))
        var next = snapshot
        next.daily = day ?? snapshot.daily
        next.monthly = month ?? snapshot.monthly
        next.cases = CaseStory.merge(snapshot.cases, stories)
        next.withdrawn = takenBack ?? snapshot.withdrawn
        // Our confirmed list wins, so it can correct what we said about a company.
        next.breaches = Breach.merge(Breach.merge(confirmed ?? [], snapshot.breaches), found)
            .filter { !next.withdrawn.contains($0.id) && -$0.date.timeIntervalSinceNow < Self.recent }
        if day != nil, confirmed != nil, takenBack != nil, !Task.isCancelled { next.updated = .now }
        snapshot = next
        // Leaving the app cancels a refresh. That says nothing about the source.
        if !Task.isCancelled { isOutdated = day == nil }
        for breach in next.breaches where !known.contains(breach.id) && isFollowed(breach) { await Alerts.shared.send(breach) }
    }
}
