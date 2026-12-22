import Foundation
import Testing
@testable import ScamKit

struct RiskTests {
    private func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: #require(Bundle.module.url(forResource: name, withExtension: "json")))
    }

    @Test func readsTheDashboard() throws {
        let stats = try FraudStats(dashboard: fixture("daily"))
        #expect(stats.cases == 299)
        #expect(stats.loss == 130_657_000)
        #expect(stats.methods.first == .init(name: "假網拍", cases: 67, loss: 3_306_000))
        #expect(Calendar.taipei.component(.day, from: stats.date) == 20)
    }

    @Test func readsThePoliceCasesTheAppShipsWith() throws {
        let story = try #require(CaseStory.bundled.first)
        #expect(!story.title.isEmpty && !story.story.isEmpty)
        #expect(story.tips.allSatisfy { !$0.isEmpty && !$0.first!.isNumber })
        #expect(CaseStory.bundled.allSatisfy { !$0.title.contains("\u{3000}") })
        #expect(FraudStats.bundledDay.cases > 0 && FraudStats.bundledMonth.cases > FraudStats.bundledDay.cases)
    }

    @Test func aMethodThePoliceSplitInTwoIsCountedOnce() throws {
        let data = Data(#"{"body":{"Date":"2026-12-20T16:00:00Z","TotalCases":9,"TotalLosses":9,"TopFive":[{"Name":"假交友(投資詐財)詐騙","Cases":4,"Losses":3},{"Name":"假網拍詐騙","Cases":6,"Losses":1},{"Name":"假交友(徵婚詐財)詐騙","Cases":3,"Losses":2}]}}"#.utf8)
        #expect(try FraudStats(dashboard: data).methods == [.init(name: "假交友", cases: 7, loss: 50_000), .init(name: "假網拍", cases: 6, loss: 10_000)])
    }

    @Test func everyIncidentNamesWhoReportedIt() {
        #expect(Breach.archive.allSatisfy { !$0.sourceName.contains(".") })
    }

    @Test func casesStayNewestFirstWithoutRepeats() {
        let all = CaseStory.bundled
        #expect(CaseStory.merge(all, Array(all.prefix(2)), limit: 5) == CaseStory.merge([], all, limit: 5))
        #expect(CaseStory.merge([], all) == all.sorted { ($0.date, $0.id) > ($1.date, $1.id) })
    }

    @Test func findsOnlySecurityIncidentsAmongDisclosures() throws {
        let breaches = try DisclosureParser().breaches(in: fixture("twse"))
        #expect(breaches.count == 2)

        let bank = try #require(breaches.first { $0.organisationID == "cathaybk" })
        #expect(bank.company == "國泰世華銀行")
        #expect(bank.deniesLeak)
        #expect(bank.exposed.isEmpty)
        #expect(Calendar.taipei.dateComponents([.year, .month, .day], from: bank.date) == DateComponents(year: 2026, month: 12, day: 21))

        let distributor = try #require(breaches.first { $0.organisationID == nil })
        #expect(distributor.exposed == [.name, .phone, .email])
    }

    @Test func onlySaysCallersKnowYourNameWhenNamesLeaked() throws {
        let photosOnly = try #require(Breach.archive.first { $0.exposed == [.photo] })
        #expect(!photosOnly.expect.contains("名字"))
    }

    private func filing(_ subject: String, _ detail: String = "", code: String = "2412", name: String = "中華電") throws -> Breach? {
        let row = ["主旨": subject, "說明": detail, "公司代號": code, "公司名稱": name, "發言日期": "1151221"]
        return try DisclosureParser().breaches(in: JSONEncoder().encode([row])).first
    }

    @Test func doubtIsNotADenial() throws {
        #expect(try filing("公告本公司遭受網路攻擊", "尚無法排除客戶個資外洩之可能")?.deniesLeak == false)
        #expect(try filing("公告本公司遭受網路攻擊", "目前評估尚無個資、機密或重要文件資料外洩之情事")?.deniesLeak == true)
        #expect(try filing("公告本公司遭受網路攻擊", "客戶資料並無外洩")?.deniesLeak == true)
        #expect(try filing("公告本公司遭受網路攻擊", "部分會員姓名及電話遭外洩，惟信用卡資料未外洩")?.deniesLeak == false)
        #expect(try filing("公告本公司遭受網路攻擊", "部分客戶資料遭竊取。營業秘密等資料未外洩")?.deniesLeak == false)
    }

    @Test func onlyDataThatLeakedCountsAsExposed() throws {
        let detail = "部分會員姓名及電話遭外洩。已強制重設員工密碼。本次事件未影響客戶訂單。提醒客戶勿提供信用卡資料。"
        #expect(try filing("公告本公司遭受網路攻擊", detail)?.exposed == [.name, .phone])
    }

    @Test(arguments: ["代子公司台新銀行公告資訊安全長異動", "公告本公司通過資安認證", "澄清媒體報導本公司遭駭客攻擊", "公告本公司訂定資通安全事件通報及應變辦法", "公告本公司董事會通過投保資安事件保險"])
    func ordinarySecurityNewsIsNotABreach(_ subject: String) throws {
        #expect(try filing(subject) == nil)
    }

    @Test func filingsAreMatchedByCompanyCodeOrNamedSubsidiary() throws {
        #expect(try filing("公告本公司發生資安事件")?.organisationID == "cht")
        #expect(try filing("本公司電商平台電腦主機遭駭客攻擊", code: "9999", name: "某公司")?.organisationID == nil)
        #expect(try filing("代子公司永豐商業銀行公告遭受駭客攻擊", code: "2890", name: "永豐金")?.organisationID == "sinopac")
        #expect(try filing("代子公司中華精測公告遭受網路攻擊")?.organisationID == nil)
        #expect(try filing("代子公司永豐金證券公告遭受駭客攻擊", code: "2890", name: "永豐金")?.organisationID == nil)
        #expect(try filing("代子公司國泰人壽保險股份有限公司公告遭駭客攻擊", code: "2882", name: "國泰金") != nil)
        #expect(try filing("本公司及子公司遭受網路攻擊")?.organisationID == "cht")
    }

    @Test func theFilingNamesTheCompanyNotOneOfItsServices() throws {
        #expect(try filing("公告本公司發生資安事件", code: "2912", name: "統一超")?.company == "7-ELEVEN")
    }

    @Test func mergingTwiceChangesNothing() throws {
        let found = try DisclosureParser().breaches(in: fixture("twse"))
        let once = Breach.merge(Breach.archive, found)
        #expect(Breach.merge(once, found) == once)
        #expect(once.count { $0.organisationID == "cathaybk" } == 1)
        #expect(Breach.merge([], found + found).count == found.count)
    }
}
