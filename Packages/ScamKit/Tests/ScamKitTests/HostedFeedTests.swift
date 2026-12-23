import Foundation
import Testing
@testable import ScamKit

struct HostedFeedTests {
    /// Written by `Hosted/build.py` on 22 December 2026, so a change there that the app can't read fails here.
    private func feed() throws -> HostedFeed {
        try HostedFeed(data: Data(contentsOf: #require(Bundle.module.url(forResource: "feed", withExtension: "json"))))
    }

    private func taipei(_ day: Int, _ hour: Int) -> Date {
        Calendar.taipei.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    @Test func readsWhatTheHostedJobWrites() throws {
        let feed = try feed()
        #expect(feed.filings.contains { $0.organisationID == "cathaybk" })
        #expect(feed.breaches.contains { $0.sourceName == "iThome" })
        #expect(feed.blocklist.count == 64)
    }

    @Test func isBehindOnceTheExchangesHavePublishedAgain() throws {
        let feed = try feed()
        #expect(!feed.isBehind(at: taipei(22, 23)))
        #expect(!feed.isBehind(at: taipei(23, 7)))
        #expect(feed.isBehind(at: taipei(23, 9)))
    }

    @Test func oneExchangeThatStopsAnsweringMakesTheCopyBehind() throws {
        let file = #"{"changed":"2026-12-22T05:37:00+08:00","filings":[],"breaches":[],"withdrawn":[],"blocklist":"","exchanges":{"L":"2026-12-22T00:00:00+08:00","O":"2026-12-20T00:00:00+08:00"}}"#
        #expect(try HostedFeed(data: Data(file.utf8)).isBehind(at: taipei(22, 12)))
    }

    @Test func aListIsNamedByTheHashOfItsBytes() {
        #expect(Blocklist.version(of: Data("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    /// A tap on the source must open a page, never a call or a shortcut.
    @Test func aSourceThatIsNotAPageIsLeftOut() throws {
        let breach = #"{"id":"a","company":"A","organisationID":null,"date":"2026-12-22T00:00:00+08:00","summary":"a","exposed":[],"deniesLeak":false,"source":"SOURCE"}"#
        let breaches = ["tel:0912345678", "https://www.cna.com.tw/a"].map { breach.replacing("SOURCE", with: $0) }.joined(separator: ",")
        let file = #"{"changed":"2026-12-22T05:37:00+08:00","filings":[],"breaches":[\#(breaches)],"withdrawn":[],"blocklist":"","exchanges":{}}"#
        #expect(try HostedFeed(data: Data(file.utf8)).breaches.map(\.source.scheme) == ["https"])
    }
}
