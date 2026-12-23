import Foundation
import ScamKit

/// The public sources behind the risk screen. None needs a key, and none is told anything about the person.
///
/// The workflow in `Hosted/` publishes our own copy. The exchanges only publish the latest day, so it remembers
/// filings from days when this phone wasn't looking. It's also how we correct what we said about a company
/// without waiting for an app update.
enum Feed {
    /// Ours to move, and no limit on traffic.
    private static let site = URL(string: "https://tingkanting.withallab.com/data/")!
    /// The same files at another company, for when the first is down or flooded with requests.
    private static let copy = URL(string: "https://mikerpen22.github.io/tingkanting/data/")!
    /// A mirror of that copy, on other networks again. Its feed can be 12 hours old.
    private static let mirror = URL(string: "https://cdn.jsdelivr.net/gh/Mikerpen22/tingkanting@gh-pages/data/")!
    private static let dashboard = URL(string: "https://165dashboard.tw/CIB_DWS_API/api/")!
    private static let exchanges = [
        URL(string: "https://openapi.twse.com.tw/v1/opendata/t187ap04_L")!,
        URL(string: "https://www.tpex.org.tw/openapi/v1/mopsfin_t187ap04_O")!,
    ]

    /// The day's figures are 1 KB and the stories 50, and their server can't say "unchanged". So the month waits for a new day,
    /// and the stories, a few a month, for a new week. An empty list means they weren't due.
    static func police(after known: Date?) async -> (day: FraudStats?, month: FraudStats?, stories: [CaseStory]?) {
        let day = await ranking("Daily")
        guard let day, day.date != known else { return (day, nil, nil) }
        let isSameWeek = known.map { Calendar.taipei.isDate($0, equalTo: day.date, toGranularity: .weekOfYear) } ?? false
        async let month = ranking("Monthly")
        async let stories = isSameWeek ? [] : await cases()
        return await (day, month, stories)
    }

    private static func ranking(_ period: String) async -> FraudStats? {
        await all([dashboard.appending(path: "Dashboard/Get\(period)FraudMethodRanking")], read: FraudStats.init(dashboard:)).first
    }

    private static func cases() async -> [CaseStory]? {
        let today = Calendar.taipei.startOfDay(for: .now).formatted(.iso8601)
        let url = dashboard.appending(path: "CaseStudy/GetDailyCaseStudyList").appending(queryItems: [.init(name: "date", value: today)])
        return await all([url], read: CaseStory.stories).first { !$0.isEmpty }
    }

    /// Security incidents in the exchanges' own files.
    static func filings() async -> [Breach] {
        await all(exchanges, read: DisclosureParser().breaches).flatMap { $0 }
    }

    /// Nil when no network has our copy, or only one older than the phone has used. An old one could undo a correction,
    /// and one from the future would make the phone refuse every copy after it.
    static func hosted(since used: Date?) async -> HostedFeed? {
        for host in [site, copy, mirror] {
            let feed = await all([host.appending(path: "feed.json")], read: HostedFeed.init).first
            if let feed, feed.changed >= used ?? .distantPast, feed.changed < .now.addingTimeInterval(24 * 3600) { return feed }
        }
        return nil
    }

    /// About 1 MB, against 15 MB for the police files it's made from. The mirror goes first: it was quick on every Taiwanese network we measured.
    static func blocklist(_ version: String) async -> Blocklist? {
        for host in [mirror, site, copy] {
            var request = URLRequest(url: host.appending(path: "blocklist-\(version).bin"), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
            request.allowsConstrainedNetworkAccess = false
            if let file = try? await data(for: request), Blocklist.version(of: file) == version { return Blocklist(data: file) }
        }
        return nil
    }

    /// Everything that could be fetched and read, in no particular order.
    private static func all<Value: Sendable>(_ urls: [URL], read: @escaping @Sendable (Data) throws -> Value) async -> [Value] {
        await withTaskGroup(of: Value?.self) { group in
            for url in urls {
                let request = URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 15)
                group.addTask { try? await read(data(for: request)) }
            }
            return await group.reduce(into: []) { if let value = $1 { $0.append(value) } }
        }
    }

    private static func data(for request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}
