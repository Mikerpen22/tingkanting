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
        /// When the copy of ours that this came from last changed.
        var hosted: Date?
        /// The latest day whose police figures and stories have all arrived.
        var policeDay: Date?
        /// When their server last answered.
        var policeAnswered: Date?
    }

    private static let followedKey = "followed"
    /// How long an incident stays on the list.
    private static let recent: TimeInterval = 120 * 24 * 3600
    /// We may correct something at any time, and asking our copy costs almost nothing.
    private static let fresh: TimeInterval = 3600
    /// The police's figures can be two days behind, and their server answers in full each time.
    private static let policeRest: TimeInterval = 4 * 3600
    /// How long to wait when nothing answered, as in a tunnel. The police's server never answers from abroad, so on its
    /// own it waits as long as our copy does.
    private static let retry: TimeInterval = 600

    private init() {}

    private(set) var snapshot = AppGroup.load(Snapshot.key, as: Snapshot.self) ?? Snapshot() {
        didSet { AppGroup.save(snapshot, as: Snapshot.key) }
    }
    private(set) var isRefreshing = false
    /// True when the last attempt couldn't get the police's figures.
    private(set) var isOutdated = false
    @ObservationIgnored private var asked = Date.distantPast
    /// When we last heard from our copy, and when we last asked the police while online.
    @ObservationIgnored private var heard = Date.distantPast
    @ObservationIgnored private var askedPolice = Date.distantPast

    /// Companies the person uses, so a breach there is about them.
    private(set) var followed: Set<String> = AppGroup.load(followedKey, as: Set<String>.self) ?? [] {
        didSet { AppGroup.save(followed, as: Self.followedKey) }
    }

    func isFollowed(_ breach: Breach) -> Bool { breach.organisationID.map(followed.contains) ?? false }

    /// Followed companies first, then newest.
    var breaches: [Breach] { snapshot.breaches.filter(isFollowed) + snapshot.breaches.filter { !isFollowed($0) } }

    var unseenAlerts: Int { snapshot.breaches.count { isFollowed($0) && !snapshot.seen.contains($0.id) } }

    func markSeen() {
        let all = Set(snapshot.breaches.map(\.id))
        // Setting it saves the whole snapshot.
        if snapshot.seen != all { snapshot.seen = all }
    }

    func setFollowing(_ id: String, _ isOn: Bool) {
        followed = isOn ? followed.union([id]) : followed.subtracting([id])
    }

    /// The police publish one day at a time. With yesterday's here, there's nothing newer to ask their server for.
    private var hasYesterday: Bool {
        snapshot.policeDay.map { $0 >= Calendar.taipei.startOfDay(for: .now.addingTimeInterval(-24 * 3600)) } ?? false
    }

    /// Asks only for what can have changed. Returns our copy, or nil if it wasn't asked for or didn't answer.
    func refreshIfStale() async -> HostedFeed? {
        func isOver(_ rest: TimeInterval, since date: Date) -> Bool { abs(date.timeIntervalSinceNow) > rest }
        guard isOver(Self.retry, since: asked), isOver(Self.fresh, since: max(heard, snapshot.updated ?? .distantPast)) else { return nil }
        return await refresh(askingPolice: !hasYesterday && isOver(Self.fresh, since: askedPolice)
            && isOver(Self.policeRest, since: snapshot.policeAnswered ?? .distantPast))
    }

    @discardableResult
    func refresh(askingPolice: Bool = true) async -> HostedFeed? {
        guard !isRefreshing else { return nil }
        isRefreshing = true
        defer { isRefreshing = false }
        async let daily = askingPolice ? await Feed.daily() : nil
        async let monthly = askingPolice ? await Feed.monthly() : nil
        async let cases = askingPolice ? await Feed.cases() : []
        let hosted = await Feed.hosted(since: snapshot.hosted)
        let filings = await (hosted?.filings ?? []) + (hosted?.isBehind() == false ? [] : Feed.filings())
        let (day, month, stories) = await (daily, monthly, cases)
        let known = Set(snapshot.breaches.map(\.id))
        var next = snapshot
        next.daily = day ?? snapshot.daily
        next.monthly = month ?? snapshot.monthly
        next.cases = CaseStory.merge(snapshot.cases, stories)
        next.withdrawn = hosted?.withdrawn ?? snapshot.withdrawn
        next.hosted = hosted?.changed ?? snapshot.hosted
        // Our confirmed list wins, so it can correct what we said about a company.
        next.breaches = Breach.merge(Breach.merge(hosted?.breaches ?? [], snapshot.breaches), filings)
            .filter { !next.withdrawn.contains($0.id) && -$0.date.timeIntervalSinceNow < Self.recent }
        if let day, month != nil, !stories.isEmpty { next.policeDay = day.date }
        if day != nil { next.policeAnswered = .now }
        if hosted != nil, day != nil || !askingPolice, !Task.isCancelled { next.updated = .now }
        snapshot = next
        // Leaving the app cancels a refresh. That says nothing about the source.
        if !Task.isCancelled {
            asked = .now
            if hosted != nil { heard = .now }
            if askingPolice, hosted != nil || day != nil { askedPolice = .now }
            if askingPolice { isOutdated = day == nil }
        }
        for breach in next.breaches where !known.contains(breach.id) && isFollowed(breach) { await Alerts.shared.send(breach) }
        return hosted
    }
}
