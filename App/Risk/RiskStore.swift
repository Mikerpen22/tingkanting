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

        /// Not default values, because decoding a saved snapshot would read all of these files first.
        static var bundled: Snapshot {
            Snapshot(
                daily: FraudStats.bundledDay, monthly: FraudStats.bundledMonth, cases: CaseStory.bundled,
                breaches: Breach.archive, withdrawn: [], seen: Set(Breach.archive.map(\.id))
            )
        }

        var daily: FraudStats
        var monthly: FraudStats
        var cases: [CaseStory]
        var breaches: [Breach]
        var withdrawn: Set<Breach.ID>
        var seen: Set<Breach.ID>
        var updated: Date?
        /// When the copy of ours that this came from last changed.
        var hosted: Date?
        /// When our copy last answered, even if its version was unchanged.
        var hostedAnswered: Date?
        /// The latest day whose daily police figures have arrived.
        var policeDay: Date?
        /// When their server last answered. Kept here, so starting the app again doesn't ask for the same figures.
        var policeAnswered: Date?
        /// When this phone last received stories from the police, so phones spread out over 14 days.
        var storiesUpdated: Date?
    }

    private static let followedKey = "followed"
    /// How long an incident stays on the list.
    private static let recent: TimeInterval = 120 * 24 * 3600
    /// We may correct something at any time, and asking our copy costs almost nothing.
    private static let fresh: TimeInterval = 3600
    /// The police's figures can be two days behind, and their server answers in full each time.
    private static let policeRest: TimeInterval = 4 * 3600
    /// The police write a few stories a month; each phone counts from its own last fetch.
    private static let storyRest: TimeInterval = 14 * 24 * 3600
    /// Wait a full day of our copy being missing or behind before asking the exchanges directly.
    private static let exchangeFallbackDelay: TimeInterval = 24 * 3600
    /// How long a source that didn't answer is left alone. Theirs never answers from abroad.
    private static let retry: TimeInterval = 600

    private init() {}

    private(set) var snapshot = AppGroup.load(Snapshot.key, as: Snapshot.self) ?? .bundled {
        didSet { AppGroup.save(snapshot, as: Snapshot.key) }
    }
    private(set) var isRefreshing = false
    /// True when the last attempt couldn't get the police's figures.
    private(set) var isOutdated = false
    @ObservationIgnored private var asked = Date.distantPast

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

    private var needsMonth: Bool { snapshot.monthly.isBeforeLastCompleteMonth() }

    private var needsStories: Bool {
        snapshot.storiesUpdated.map { isOver(Self.storyRest, since: $0) } ?? true
    }

    private func isOver(_ rest: TimeInterval, since date: Date) -> Bool { abs(date.timeIntervalSinceNow) > rest }

    /// Asks only for what can have changed. Returns our copy, or nil if it wasn't asked for or didn't answer.
    func refreshIfStale() async -> HostedFeed? {
        guard isOver(Self.retry, since: asked), isOutdated || isOver(Self.fresh, since: snapshot.updated ?? .distantPast) else { return nil }
        let wantPolice = (!hasYesterday || needsMonth || needsStories)
            && (isOutdated || isOver(Self.policeRest, since: snapshot.policeAnswered ?? .distantPast))
        return await refresh(askingPolice: wantPolice, forceDaily: false)
    }

    @discardableResult
    func refresh(askingPolice: Bool = true, forceDaily: Bool = true) async -> HostedFeed? {
        guard !isRefreshing else { return nil }
        isRefreshing = true
        defer { isRefreshing = false }
        let wantDay = askingPolice && (forceDaily || !hasYesterday)
        let wantMonth = askingPolice && needsMonth
        let wantStories = askingPolice && needsStories
        async let police = askingPolice ? await Feed.police(day: wantDay, month: wantMonth, stories: wantStories) : (nil, nil, nil)
        let hosted = await Feed.hosted(since: snapshot.hosted)
        let shouldAskExchanges: Bool = if let hosted {
            hosted.isBehind(at: .now.addingTimeInterval(-Self.exchangeFallbackDelay))
        } else if let lastHosted = snapshot.hostedAnswered ?? snapshot.updated {
            isOver(Self.exchangeFallbackDelay, since: lastHosted)
        } else {
            // First launch with our copy unreachable: ask the exchanges so today's filings still arrive.
            true
        }
        let filings = await (hosted?.filings ?? []) + (shouldAskExchanges ? Feed.filings() : [])
        let (day, month, stories) = await police
        let known = Set(snapshot.breaches.map(\.id))
        let maxDate = Date.now.addingTimeInterval(24 * 3600)
        var next = snapshot
        next.daily = day ?? snapshot.daily
        next.monthly = month ?? snapshot.monthly
        next.cases = CaseStory.merge(snapshot.cases, stories ?? [])
        next.withdrawn = hosted?.withdrawn ?? snapshot.withdrawn
        next.hosted = hosted?.changed ?? snapshot.hosted
        if hosted != nil, !Task.isCancelled { next.hostedAnswered = .now }
        // Our confirmed list wins, so it can correct what we said about a company.
        next.breaches = Breach.merge(Breach.merge(hosted?.breaches ?? [], snapshot.breaches), filings)
            .filter { !next.withdrawn.contains($0.id) && -$0.date.timeIntervalSinceNow < Self.recent && $0.date <= maxDate }
        if let day { next.policeDay = day.date }
        if let stories, !stories.isEmpty, !Task.isCancelled { next.storiesUpdated = .now }
        if (day != nil || month != nil || stories != nil), !Task.isCancelled { next.policeAnswered = .now }
        if hosted != nil, day != nil || !wantDay, !Task.isCancelled { next.updated = .now }
        snapshot = next
        // Leaving the app cancels a refresh. That says nothing about the source.
        if !Task.isCancelled {
            asked = .now
            isOutdated = wantDay && day == nil
        }
        for breach in next.breaches where !known.contains(breach.id) && isFollowed(breach) { await Alerts.shared.send(breach) }
        return hosted
    }
}
