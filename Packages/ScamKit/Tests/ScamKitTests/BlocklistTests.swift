import Testing
@testable import ScamKit

struct BlocklistTests {
    @Test func bundledListHoldsPoliceDomains() {
        #expect(Blocklist.bundled.count > 100_000)
        #expect(Blocklist.bundled.contains(host: "taipower-tw.site"))
        #expect(Blocklist.bundled.contains(host: "pay.taipower-tw.site"))
    }

    @Test(arguments: ["google.com", "line.me", "netlify.app", "github.io", "gov.tw", "com.tw", "shopee.tw", "cathaybk.com.tw"])
    func sharedAndOfficialHostsAreNeverBlocked(_ host: String) {
        #expect(!Blocklist.bundled.contains(host: host))
    }

    @Test func aBadListCannotFlagAnOfficialSite() {
        let analyzer = TextAnalyzer(blocklist: Blocklist(domains: ["cathaybk.com.tw", "165.npa.gov.tw"]))
        #expect(analyzer.assess("帳單明細 https://www.cathaybk.com.tw/x").evidence.isEmpty)
        #expect(analyzer.assess("報案 https://165.npa.gov.tw").evidence.isEmpty)
    }

    @Test func survivesARoundTripThroughData() {
        let list = Blocklist(domains: ["a.top", "b.shop"])
        #expect(Blocklist(data: list.data).contains(host: "x.b.shop"))
    }

    @Test func aBadDownloadCannotTakeProtectionAway() {
        let list = Blocklist.bundled.adding(Blocklist(domains: ["new.example.top"]))
        #expect(list.contains(host: "new.example.top") && list.contains(host: "taipower-tw.site"))
    }

    @Test func readsMessyRowsFromThePoliceFiles() throws {
        let blocked = "\u{FEFF}民國年月,網域,網站性質\r\n11412,?shopkings.top,x\r\n11412,HTTPS://A.top:80/x,x\r\n11412,netlify.app,x"
        let investing = "\u{FEFF}網站名稱,網址,件數\n某投資,www.benorvasy.cc/h5,1"
        let list = try Blocklist(policeFiles: [blocked, investing])
        #expect(["shopkings.top", "a.top", "benorvasy.cc"].allSatisfy(list.contains))
        #expect(!list.contains(host: "shop.netlify.app"))
    }

    @Test func rejectsAnErrorPage() {
        #expect(throws: (any Error).self) { try Blocklist(policeFiles: ["<html>維護中</html>"]) }
    }
}
