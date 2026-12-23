import Foundation
import os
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

    // Real sizes measured live: ranking ~820 B, cases ~53 KB, feed ~29 KB, exchanges ~124-284 KB, blocklist ~1.08 MB.
    private static let rankingLimit = 64 * 1024
    private static let casesLimit = 1024 * 1024
    private static let feedLimit = 2 * 1024 * 1024
    private static let exchangeLimit = 10 * 1024 * 1024
    private static let blocklistLimit = 10 * 1024 * 1024

    /// Daily figures stay as fresh as the dashboard. Monthly figures wait for a new complete month,
    /// and stories wait 14 days after this phone last got some so phones don't all hit the server together.
    static func police(day wantDay: Bool, month wantMonth: Bool, stories wantStories: Bool) async -> (day: FraudStats?, month: FraudStats?, stories: [CaseStory]?) {
        async let day = wantDay ? ranking("Daily") : nil
        async let month = wantMonth ? ranking("Monthly") : nil
        async let stories = wantStories ? cases() : nil
        return await (day, month, stories)
    }

    private static func ranking(_ period: String) async -> FraudStats? {
        await all([dashboard.appending(path: "Dashboard/Get\(period)FraudMethodRanking")], limit: rankingLimit) { try FraudStats(dashboard: $0) }.first
    }

    private static func cases() async -> [CaseStory]? {
        let today = Calendar.taipei.startOfDay(for: .now).formatted(.iso8601)
        let url = dashboard.appending(path: "CaseStudy/GetDailyCaseStudyList").appending(queryItems: [.init(name: "date", value: today)])
        return await all([url], limit: casesLimit) { try CaseStory.stories(dashboard: $0) }.first { !$0.isEmpty }
    }

    /// Security incidents in the exchanges' own files.
    static func filings() async -> [Breach] {
        await all(exchanges, limit: exchangeLimit) { try DisclosureParser().breaches(in: $0) }.flatMap { $0 }
    }

    /// Nil when no network has our copy, or only one older than the phone has used. An old one could undo a correction,
    /// and one from the future would make the phone refuse every copy after it.
    static func hosted(since used: Date?) async -> HostedFeed? {
        for host in [site, copy, mirror] {
            let request = URLRequest(url: host.appending(path: "feed.json"), cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 15)
            guard let bytes = try? await data(for: request, limit: feedLimit),
                  let feed = try? HostedFeed(data: bytes) else { continue }
            // The same version is normal when nothing changed, so stop here instead of asking the other hosts.
            if feed.changed >= used ?? .distantPast, feed.changed < .now.addingTimeInterval(24 * 3600) { return feed }
        }
        return nil
    }

    /// About 1 MB, against 15 MB for the police files it's made from. The mirror goes first: it was quick on every Taiwanese network we measured.
    static func blocklist(_ version: String) async -> Blocklist? {
        guard isValidVersion(version) else { return nil }
        for host in [mirror, site, copy] {
            var request = URLRequest(url: host.appending(path: "blocklist-\(version).bin"), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
            request.allowsConstrainedNetworkAccess = false
            if let file = try? await data(for: request, limit: blocklistLimit), Blocklist.version(of: file) == version { return Blocklist(data: file) }
        }
        return nil
    }

    /// Must be a 64-character lower-case SHA-256 hex digest before it becomes part of a URL path.
    private static func isValidVersion(_ version: String) -> Bool {
        version.count == 64 && version.allSatisfy { $0.isASCII && ($0.isNumber || ("a"..."f").contains($0)) }
    }

    /// Everything that could be fetched and read, in no particular order.
    private static func all<Value: Sendable>(_ urls: [URL], limit: Int, read: @escaping @Sendable (Data) throws -> Value) async -> [Value] {
        await withTaskGroup(of: Value?.self) { group in
            for url in urls {
                let request = URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 15)
                group.addTask { try? await read(data(for: request, limit: limit)) }
            }
            return await group.reduce(into: []) { if let value = $1 { $0.append(value) } }
        }
    }

    private static func data(for request: URLRequest, limit: Int) async throws -> Data {
        let task = URLSession.shared.dataTask(with: request)
        let reader = LimitedReader(limit: limit)
        task.delegate = reader
        return try await reader.wait(for: task)
    }
}

/// Streams a response in chunks and cancels immediately if it exceeds `limit`, avoiding both OOM and byte-by-byte awaits.
private final class LimitedReader: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private struct State {
        var data = Data()
        var continuation: CheckedContinuation<Data, any Error>?
        var result: Result<Data, any Error>?
    }

    private let limit: Int
    private let state = OSAllocatedUnfairLock(initialState: State())

    init(limit: Int) { self.limit = limit }

    func wait(for task: URLSessionDataTask) async throws -> Data {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let ready: Result<Data, any Error>? = state.withLock { state in
                    if let result = state.result { return result }
                    state.continuation = continuation
                    return nil
                }
                if let ready { continuation.resume(with: ready) } else { task.resume() }
            }
        } onCancel: {
            task.cancel()
        }
    }

    private func finish(_ result: Result<Data, any Error>) {
        let waiting = state.withLock { state -> CheckedContinuation<Data, any Error>? in
            guard state.result == nil else { return nil }
            state.result = result
            let continuation = state.continuation
            state.continuation = nil
            return continuation
        }
        waiting?.resume(with: result)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.expectedContentLength <= Int64(limit) else {
            completionHandler(.cancel)
            finish(.failure(URLError(.badServerResponse)))
            return
        }
        if response.expectedContentLength > 0 {
            let expected = Int(response.expectedContentLength)
            state.withLock { $0.data.reserveCapacity(expected) }
        }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive chunk: Data) {
        let accepted = state.withLock { state -> Bool in
            guard state.result == nil, state.data.count + chunk.count <= limit else { return false }
            state.data.append(chunk)
            return true
        }
        if !accepted {
            dataTask.cancel()
            finish(.failure(URLError(.dataLengthExceedsMaximum)))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        finish(error.map(Result.failure) ?? .success(state.withLock(\.data)))
    }
}
