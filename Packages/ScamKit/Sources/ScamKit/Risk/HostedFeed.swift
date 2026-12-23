import Foundation

/// The one small file we publish for every phone. `Hosted/build.py` writes it.
public struct HostedFeed: Sendable {
    /// When anything in it last changed.
    public let changed: Date
    /// Security incidents filed in the last 90 days. The exchanges only publish the latest day.
    public let filings: [Breach]
    /// Incidents from the news.
    public let breaches: [Breach]
    /// Incidents we got wrong and took back.
    public let withdrawn: Set<Breach.ID>
    /// The `Blocklist.version` of the scam-site list to use.
    public let blocklist: String
    private let lastRead: Date

    public init(data: Data, now: Date = .now) throws {
        struct Entry<Value: Decodable>: Decodable {
            let value: Value?
            init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
        }
        struct File: Decodable {
            let changed: Date
            let filings: [Entry<[String: String]>]
            let breaches: [Entry<Breach>]
            let withdrawn: Set<Breach.ID>
            let blocklist: String
            let exchanges: [String: Date]
        }
        let file = try JSONDecoder.scamKit.decode(File.self, from: data)
        let cutoff = now.addingTimeInterval(24 * 3600)
        changed = file.changed
        filings = DisclosureParser().breaches(in: file.filings.compactMap(\.value), now: now)
        // Tapping a source must open a page, never start a call or a shortcut.
        breaches = file.breaches.compactMap(\.value).filter { $0.source.scheme == "https" && $0.date <= cutoff }
        withdrawn = file.withdrawn
        blocklist = file.blocklist
        lastRead = file.exchanges.values.min() ?? .distantPast
    }

    /// The exchanges publish at about 05:00. If our job hasn't read them by 08:00, the phone should ask them itself.
    public func isBehind(at now: Date = .now) -> Bool {
        lastRead < Calendar.taipei.startOfDay(for: now.addingTimeInterval(-8 * 3600))
    }
}
