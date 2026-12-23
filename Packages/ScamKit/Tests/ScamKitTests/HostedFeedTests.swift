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

    @Test func aBadBreachOrFilingIsSkippedWithoutLosingTheRest() throws {
        let goodBreach = #"{"id":"good","company":"A","organisationID":null,"date":"2026-12-22T00:00:00+08:00","summary":"a","exposed":["name"],"deniesLeak":false,"source":"https://www.cna.com.tw/a"}"#
        let badBreach = #"{"id":"bad","company":"B","organisationID":null,"date":"2026-12-22T00:00:00+08:00","summary":"b","exposed":["unknownKind"],"deniesLeak":false,"source":"https://www.cna.com.tw/b"}"#
        let goodFiling = #"{"主旨":"公告本公司發生資安事件","說明":"","公司代號":"2412","公司名稱":"中華電","發言日期":"1151221"}"#
        let badFiling = #"{"主旨":123,"公司代號":null}"#
        let hash = String(repeating: "a", count: 64)
        let file = """
        {"changed":"2026-12-22T05:37:00+08:00","filings":[\(badFiling),\(goodFiling)],"breaches":[\(badBreach),\(goodBreach)],"withdrawn":["old-1"],"blocklist":"\(hash)","exchanges":{"L":"2026-12-22T00:00:00+08:00"}}
        """
        let feed = try HostedFeed(data: Data(file.utf8))
        #expect(feed.breaches.map(\.id) == ["good"])
        #expect(feed.filings.map(\.organisationID) == ["cht"])
        #expect(feed.withdrawn == ["old-1"])
        #expect(feed.blocklist == hash)
    }

    @Test(arguments: [
        "not json",
        #"{"changed":"2026-12-22T05:37:00+08:00","filings":[],"breaches":[]}"#,
        #"{"changed":"2026-12-22T05:37:00+08:00","filings":"wrong","breaches":[],"withdrawn":[],"blocklist":"","exchanges":{}}"#,
        #"{"changed":"2026-12-22T05:37:00+08:00","filings":[],"breaches":{},"withdrawn":[],"blocklist":"","exchanges":{}}"#,
    ])
    func aBrokenOuterFeedIsStillRefused(_ json: String) {
        #expect(throws: (any Error).self) { try HostedFeed(data: Data(json.utf8)) }
    }

    @Test func breachesDatedMoreThanADayAheadAreRefused() throws {
        let now = taipei(23, 12)
        let ok = #"{"id":"ok","company":"A","organisationID":null,"date":"2026-12-23T00:00:00+08:00","summary":"a","exposed":[],"deniesLeak":false,"source":"https://www.cna.com.tw/a"}"#
        let future = #"{"id":"future","company":"B","organisationID":null,"date":"2026-12-25T00:00:00+08:00","summary":"b","exposed":[],"deniesLeak":false,"source":"https://www.cna.com.tw/b"}"#
        let futureFiling = #"{"主旨":"公告本公司發生資安事件","說明":"","公司代號":"2412","公司名稱":"中華電","發言日期":"1151225"}"#
        let file = #"{"changed":"2026-12-23T05:37:00+08:00","filings":[\#(futureFiling)],"breaches":[\#(ok),\#(future)],"withdrawn":[],"blocklist":"","exchanges":{}}"#
        let feed = try HostedFeed(data: Data(file.utf8), now: now)
        #expect(feed.breaches.map(\.id) == ["ok"])
        #expect(feed.filings.isEmpty)
    }
}
