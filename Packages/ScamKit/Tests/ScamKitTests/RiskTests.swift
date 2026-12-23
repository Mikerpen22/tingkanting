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

    /// An installed app can't learn a name later, so a newsroom needs one before it can be quoted.
    @Test func everyNewsroomWeQuoteHasAName() throws {
        let list = URL(filePath: #filePath).appending(path: "../../../../../Hosted/newsrooms.json").standardizedFileURL
        let newsrooms = try JSONDecoder().decode([String].self, from: Data(contentsOf: list))
        #expect(newsrooms.filter { Breach.sites[$0] == nil } == [])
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

    /// Each is worded like a real filing that the app once misread.
    @Test(arguments: [
        ("造成會員資料外洩，受影響資料可能包含姓名、手機號碼，本事件未波及信用卡號", [Exposure.name, .phone]),
        ("消費者反映疑似個資外洩，有第三方不當取得資料並透過電子郵件聯繫消費者", []),
        ("會員個資外洩，本公司已以簡訊及電子郵件通知會員", []),
        ("會員姓名與電子郵件地址遭未經授權存取", [.name, .email]),
        ("部分員工姓名與公務電子郵箱地址遭未經授權存取，客戶資料未受影響", []),
        ("會員個資外洩，本公司已發送電子郵件通知受影響會員，並由專人電話通知", []),
        ("離職員工竊取名單，內含姓名、電話及地址。其餘客戶資料未外洩", [.name, .phone, .address]),
        ("員工及保戶之姓名遭竊", [.name]),
        ("會員姓名、地址以及電話遭未知第三方存取，包含未遮罩之信用卡號", [.name, .phone, .address, .card]),
        ("因系統未及時更新致會員姓名及電話外洩並已通知當事人", [.name, .phone]),
    ])
    func whoWasToldAndWhatWasSparedIsNotWhatLeaked(_ detail: String, _ exposed: [Exposure]) throws {
        #expect(try filing("公告本公司遭受網路攻擊", detail)?.exposed == exposed)
    }

    @Test(arguments: ["會員個資外洩，本公司已以手機簡訊通知受影響會員", "本公司手機APP後台系統遭未經授權存取", "可能涉及之資料未包含客戶姓名、電話", "已針對可能涉及之資料範圍進行調查，正比對是否包含客戶姓名、電話", "因員工筆電、手機及隨身碟遭竊，致客戶資料外洩", "會員個資外洩，已透過手機、電子郵件發送通知"])
    func namingAKindOfDataIsNotLeakingIt(_ detail: String) throws {
        #expect(try filing("公告本公司遭受網路攻擊", detail)?.exposed == [])
    }

    @Test(arguments: ["身分證字號誤載於公開檔案，此外並無其他個資外洩", "現階段尚無直接證據顯示客戶資料已外洩", "部分客戶資料外洩，其餘客戶資料未外洩", "初步尚未發現會員個資或核心機密檔案外洩之情事，惟仍持續進行全面性資安鑑識", "並未發現個資外洩或營運受重大影響之跡象", "目前未發現會員個資外洩情事", "會員個資未發現外洩", "尚無具體事證顯示相關個人資料已遭外洩不當利用", "目前沒有發現客戶資料外洩"])
    func halfADenialIsNotADenial(_ detail: String) throws {
        #expect(try filing("公告本公司發生個資事件", detail)?.deniesLeak == false)
    }

    @Test(arguments: ["經查並無個資或其他重要資料外洩之情事", "經全面清查並無個資外洩且無後續攻擊跡象", "本事件並無客戶資料外洩且尚未對本公司財務造成重大影響"])
    func aPlainDenialIsOne(_ detail: String) throws {
        #expect(try filing("公告本公司遭受網路攻擊", detail)?.deniesLeak == true)
    }

    /// Real titles from November and December 2026.
    @Test(arguments: ["公告本公司發生會員資料外洩事件", "公告本公司部分資訊系統遭受網路入侵事件", "有關集團部分資訊系統遭受攻擊之說明", "公告本公司會員資料遭未經授權存取"])
    func incidentsAreFoundHoweverTheTitleSaysIt(_ subject: String) throws {
        #expect(try filing(subject) != nil)
    }

    @Test(arguments: ["可能涉及的資料為車主姓名、手機、車牌號碼，約3,117筆，不含地址及付款資訊", "可能涉及之個人資料包含姓名、電話", "會員姓名、手機遭外洩"])
    func dataThatMayBeInvolvedCounts(_ detail: String) throws {
        #expect(try filing("說明本公司線上活動平台委外服務廠商資安事件", detail)?.exposed == [.name, .phone])
    }

    @Test(arguments: ["代子公司台新銀行公告資訊安全長異動", "公告本公司通過資安認證", "澄清媒體報導本公司遭駭客攻擊", "公告本公司訂定資通安全事件通報及應變辦法", "公告本公司董事會通過投保資安事件保險", "公告本公司會員資料同步異常致點數顯示錯誤說明", "公告本公司部分資訊系統遭雷擊致營運短暫中斷", "代子公司台新銀行公告資訊系統遭金管會裁罰", "說明本公司會員資料並未外洩", "公告本公司購置資訊系統入侵偵測設備"])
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

    @Test(arguments: [("國巨*", "國巨"), ("麗豐-KY", "麗豐"), ("太景*-KY", "太景"), ("青新-創", "青新"), ("中華電", "中華電")])
    func leavesOutTheExchangesNotesForInvestors(name: String, company: String) throws {
        #expect(try filing("公告本公司發生資安事件", code: "0000", name: name)?.company == company)
    }

    @Test func mergingTwiceChangesNothing() throws {
        let found = try DisclosureParser().breaches(in: fixture("twse"))
        let once = Breach.merge(Breach.archive, found)
        #expect(Breach.merge(once, found) == once)
        #expect(once.count { $0.organisationID == "cathaybk" } == 1)
        #expect(Breach.merge([], found + found).count == found.count)
    }

    /// The police's figures are drawn as one bubble per person and saved, so an absurd one would crash the app at every launch.
    @Test(arguments: [("0", "1"), ("-3", "1"), ("90000000", "1"), ("487", "1e300"), ("487", "-1")])
    func figuresThatCannotBeRightAreRefused(_ cases: String, _ losses: String) {
        let file = #"{"body":{"Date":"2026-12-21T00:00:00+08:00","TotalCases":\#(cases),"TotalLosses":\#(losses),"TopFive":[]}}"#
        #expect(throws: (any Error).self) { try FraudStats(dashboard: Data(file.utf8)) }
    }

    @Test(arguments: [
        "說明本公司客戶資料並未外洩",
        "公告本公司並無個資外洩",
        "公告本公司成立資安事件應變小組",
        "公告本公司推出防範網路攻擊新產品",
        "公告本公司否認網路傳聞本公司遭駭客攻擊",
    ])
    func denialsTeamsProductsAndRumorsAreNotBreaches(_ subject: String) throws {
        #expect(try filing(subject) == nil)
    }

    @Test func settingUpATeamDoesNotHideTheAttackItAnswers() throws {
        #expect(try filing("公告本公司遭受網路攻擊，已成立應變小組") != nil)
    }

    @Test func grandchildAndMultiSubsidiaryFilingsNeverBlameTheParentOrBank() throws {
        let grandchild = try #require(try filing("代孫公司中華資安公告遭受網路攻擊", code: "2412", name: "中華電"))
        #expect(grandchild.organisationID == nil && grandchild.company != "中華電信" && grandchild.company != "中華電")

        let multi = try #require(try filing("代子公司中華精測及子公司中華資安公告遭受網路攻擊", code: "2412", name: "中華電"))
        #expect(multi.organisationID == nil && multi.company != "中華電信" && multi.company != "中華電")

        let broker = try #require(try filing("代子公司台新證券公告與銀行合作系統遭駭客攻擊", code: "2887", name: "台新金"))
        #expect(broker.organisationID == nil && broker.company != "台新銀行" && broker.company != "台新金")
    }

    @Test func plainNegationHidesExposureWithoutHidingUnwarnedAccess() throws {
        #expect(try filing("公告本公司遭受網路攻擊", "部分系統遭未經授權存取，沒有涉及客戶姓名、電話及信用卡卡號")?.exposed == [])
        #expect(try filing("公告本公司遭受網路攻擊", "遭駭客無預警存取會員姓名、密碼及信用卡卡號")?.exposed == [.name, .card, .password])
    }

    @Test(arguments: [
        #"{"body":{"Date":"2026-12-25T00:00:00+08:00","TotalCases":400,"TotalLosses":1000,"TopFive":[]}}"#,
        #"{"body":{"Date":"2026-12-21T00:00:00+08:00","TotalCases":400,"TotalLosses":1000,"TopFive":[{"Name":"假投資詐騙","Cases":-5,"Losses":100}]}}"#,
        #"{"body":{"Date":"2026-12-21T00:00:00+08:00","TotalCases":400,"TotalLosses":1000,"TopFive":[{"Name":"假交友(投資詐財)詐騙","Cases":9000000000000000000,"Losses":100},{"Name":"假交友(徵婚詐財)詐騙","Cases":9000000000000000000,"Losses":100}]}}"#,
    ])
    func futureDatesAndImpossibleMethodCountsAreRefused(_ json: String) {
        let now = Calendar.taipei.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 12))!
        #expect(throws: (any Error).self) { try FraudStats(dashboard: Data(json.utf8), now: now) }
    }

    @Test func futureDatedFilingsAreRefused() throws {
        let now = Calendar.taipei.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 12))!
        let future = ["主旨": "公告本公司發生資安事件", "說明": "", "公司代號": "2412", "公司名稱": "中華電", "發言日期": "1151225"]
        let today = ["主旨": "公告本公司發生資安事件", "說明": "", "公司代號": "2412", "公司名稱": "中華電", "發言日期": "1151223"]
        let breaches = try DisclosureParser().breaches(in: JSONEncoder().encode([future, today]), now: now)
        #expect(breaches.count == 1)
    }

    @Test func monthlyFiguresAreOnlyAskedWhenBeforeLastCompleteMonth() throws {
        let nov = FraudStats.bundledMonth
        let dec23 = Calendar.taipei.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 12))!
        let dec31 = Calendar.taipei.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23))!
        let jan1 = Calendar.taipei.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 1))!
        #expect(!nov.isBeforeLastCompleteMonth(at: dec23))
        #expect(!nov.isBeforeLastCompleteMonth(at: dec31))
        #expect(nov.isBeforeLastCompleteMonth(at: jan1))
    }
}
