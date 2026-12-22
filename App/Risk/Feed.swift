import Foundation
import ScamKit

/// The public sources behind the risk screen. None needs a key, and none is told anything about the person.
///
/// `copy` is our own, refreshed every three hours by the workflow in `Hosted/`. The exchanges only publish the
/// latest day, so it remembers filings from days when this phone wasn't looking. It's also how we correct what
/// we said about a company without waiting for an app update.
enum Feed {
    private static let copy = URL(string: "https://mikerpen22.github.io/tingkanting/data/")!
    private static let dashboard = URL(string: "https://165dashboard.tw/CIB_DWS_API/api/")!
    private static let exchanges = [
        URL(string: "https://openapi.twse.com.tw/v1/opendata/t187ap04_L")!,
        URL(string: "https://www.tpex.org.tw/openapi/v1/mopsfin_t187ap04_O")!,
    ]
    private static let blockedDomains = [
        URL(string: "https://opdadm.moi.gov.tw/api/v1/no-auth/resource/api/dataset/29E8E643-88ED-4952-B21E-BD42A3B7108C/resource/2107C529-1DA4-4359-A25E-A2AFF5E93248/download")!,
        URL(string: "https://opdadm.moi.gov.tw/api/v1/no-auth/resource/api/dataset/033197D4-70F4-45EB-9FB8-6D83532B999A/resource/A00B1802-6A4A-42B4-B842-B66A2D937DAE/download")!,
    ]

    static func daily() async -> FraudStats? {
        await all([dashboard.appending(path: "Dashboard/GetDailyFraudMethodRanking")], read: FraudStats.init(dashboard:)).first
    }

    static func monthly() async -> FraudStats? {
        await all([dashboard.appending(path: "Dashboard/GetMonthlyFraudMethodRanking")], read: FraudStats.init(dashboard:)).first
    }

    static func cases() async -> [CaseStory] {
        let today = Calendar.taipei.startOfDay(for: .now).formatted(.iso8601)
        let url = dashboard.appending(path: "CaseStudy/GetDailyCaseStudyList").appending(queryItems: [.init(name: "date", value: today)])
        return await all([url], read: CaseStory.stories).flatMap { $0 }
    }

    /// Filings that report a security incident.
    static func filings() async -> [Breach] {
        await all([copy.appending(path: "filings.json")] + exchanges, read: DisclosureParser().breaches).flatMap { $0 }
    }

    /// Incidents we confirmed by hand. Nil when our copy can't be reached.
    static func curated() async -> [Breach]? {
        await all([copy.appending(path: "breaches.json")], read: Breach.archive(in:)).first
    }

    /// Incidents we got wrong and took back. Nil when our copy can't be reached.
    static func withdrawn() async -> Set<Breach.ID>? {
        await all([copy.appending(path: "withdrawn.json")]) { try JSONDecoder().decode(Set<Breach.ID>.self, from: $0) }.first
    }

    /// About 1 MB, against 15 MB for the police files it's made from.
    static func blocklist() async throws -> Blocklist {
        var request = URLRequest(url: copy.appending(path: "blocklist.bin"), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.allowsConstrainedNetworkAccess = false
        return try await Blocklist(data: data(for: request))
    }

    static func blocklistFromPolice() async throws -> Blocklist {
        var files: [String] = []
        for url in blockedDomains {
            var request = URLRequest(url: url)
            request.allowsExpensiveNetworkAccess = false
            request.allowsConstrainedNetworkAccess = false
            files.append(String(decoding: try await data(for: request), as: UTF8.self))
        }
        return try Blocklist(policeFiles: files)
    }

    /// Everything that could be fetched and read, in no particular order.
    private static func all<Value: Sendable>(_ urls: [URL], read: @escaping @Sendable (Data) throws -> Value) async -> [Value] {
        await withTaskGroup(of: Value?.self) { group in
            for url in urls {
                let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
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
