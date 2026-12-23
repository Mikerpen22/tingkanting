import Foundation
import Testing
@testable import ScamKit

struct TextAnalyzerTests {
    let analyzer = TextAnalyzer(wording: nil)

    struct Sample: Decodable, CustomTestStringConvertible {
        let id: String, label: String, text: String
        let sender: String?
        var testDescription: String { id }
        static let all = try! String(contentsOf: Bundle.module.url(forResource: "messages", withExtension: "jsonl")!, encoding: .utf8)
            .split(separator: "\n").map { try! JSONDecoder().decode(Sample.self, from: Data($0.utf8)) }
    }

    @Test(arguments: Sample.all)
    func scamsAreFlaggedAndHonestMessagesAreNot(_ sample: Sample) {
        let verdict = analyzer.assess(sample.text, sender: sample.sender).verdict
        #expect((verdict != .nothingFound) == (sample.label == "scam"), "\(sample.text)")
    }

    @Test(arguments: ["飆-股 群 組，加 賴 領取", "飙股群組，加赖领取", "飆​股群組，加LINE領取"])
    func evasiveSpellingIsStillCaught(_ text: String) {
        #expect(analyzer.assess(text).evidence.contains { $0.sign == .investGroup })
    }

    @Test func highlightsPointAtTheOriginalWording() throws {
        let plain = "您好～請把款項轉到監 管 帳戶喔"
        let range = try #require(analyzer.assess(plain).evidence.first?.ranges.first)
        #expect(plain[range] == "監 管 帳戶")
    }

    @Test func anOfficialLinkIsNotEvidenceButALookAlikeIsProof() {
        #expect(analyzer.assess("台電電費查詢 https://www.taipower.com.tw/").verdict == .nothingFound)
        let fake = analyzer.assess("【台電】電費查詢 https://taipower.com.tw.bill-check.top/")
        #expect(fake.verdict == .scam)
        #expect(fake.claimed?.id == "taipower")
    }

    @Test func aShortLinkHidesWhereItLeadsSoItProvesNothing() {
        let notice = analyzer.assess("【台電】電費查詢 https://reurl.cc/abc123")
        #expect(notice.verdict == .suspicious)
        #expect(!notice.hasBadLink && !notice.isCertain)
    }

    @Test func aDateAndTimeIsNotALink() {
        #expect(analyzer.assess("【台電】計畫性停電 12.24/09:30 至 12:00").evidence.isEmpty)
    }

    @Test func aRequestForTheCodeIsProofButTheUsualWarningIsNot() {
        #expect(analyzer.assess("把剛剛收到的驗證碼傳給我").verdict == .scam)
        #expect(analyzer.assess("驗證碼 482913，請勿將驗證碼提供給任何人").verdict == .nothingFound)
    }

    @Test func quotationMarksOnlyExcuseAWarning() {
        #expect(analyzer.assess("請把款項轉到「監管帳戶」喔").verdict == .scam)
        #expect(analyzer.assess("聽到「監管帳戶」要小心。這是常見詐騙。").verdict == .nothingFound)
    }

    @Test(arguments: [
        "【國泰世華】提醒您，本行不會要求您操作ATM。若對方提到「解除分期付款」、「監管帳戶」或「提供驗證碼」，請提高警覺並撥打 165 查證。",
        "媽，小心一點，最近有人傳「監管帳戶」、「提供驗證碼」的訊息，不要理他，直接掛掉。",
        "【玉山銀行】切勿聽信陌生來電指示。「解除分期」、「取消重複扣款」等話術皆請掛斷並打 02-2182-1313 查證。",
        "【中華郵政】切勿操作ATM！「設定成高級會員」、「解除自動扣款」請直接掛斷。",
        "若對方提到「監管帳戶」，請勿匯款",
    ])
    func repeatingWhatScammersSayIsAWarning(_ text: String) {
        #expect(analyzer.assess(text).verdict == .nothingFound)
    }

    @Test(arguments: ["您涉及洗錢案，請勿聲張，將存款匯入監管帳戶", "您涉及洗錢案，請勿聲張，將存款匯入「監管帳戶」", "貸款無需擔保，先匯3000元手續費即可撥款"])
    func aProhibitionOnlyExcusesItsOwnClause(_ text: String) {
        #expect(analyzer.assess(text).verdict == .scam)
    }

    @Test(arguments: [
        "台電漲價了 https://udn.com/news/story/1",
        "監理站旁邊那間餐廳 https://maps.app.goo.gl/abc123",
        "請撥打平台電話 https://www.agoda.com/booking",
        "台新 Richart 信用卡帳單 https://richart.tw/bill",
        "元大銀行信用卡繳款 https://www.yuanta.com.tw/pay",
    ])
    func namingAnOrganisationIsNotImpersonatingIt(_ text: String) {
        #expect(analyzer.assess(text).verdict == .nothingFound)
    }

    @Test(arguments: [
        "您的新信用卡已寄出，請留意掛號信",
        "您的信用卡電子帳單已寄至您的信箱",
        "您申請變更網路銀行密碼及解除裝置綁定，驗證碼 805312",
        "租約要用，麻煩拍一下身分證正反面給我",
        "請妥善保管您的提款卡與存摺",
        "近期假冒監管帳戶的詐騙頻傳，遇可疑訊息請撥打165",
    ])
    func everydayNoticesAreNotScams(_ text: String) {
        #expect(analyzer.assess(text).verdict == .nothingFound)
    }

    @Test(arguments: [
        "請先寄出您名下不常用的一本存摺與提款卡至財務部",
        "專員會代為保管您的存摺與金融卡",
        "想先借用您的個人帳戶代收幾筆款項",
        "帳戶審核中，需要再補一筆保證金才能提領",
    ])
    func askingForAnAccountOrMoneyUpFrontIsAScam(_ text: String) {
        #expect(analyzer.assess(text).verdict == .scam)
    }

    @Test func soundingLikeThePoliceDoesNotExcuseAnUnknownLink() {
        #expect(analyzer.assess("本中心已查獲詐騙集團，請點擊領取退款並繳納手續費 https://refund-help.xyz/a").verdict == .scam)
    }

    @Test func aBankGivingOutAPersonalLineIsSuspicious() {
        #expect(analyzer.assess("【國泰世華】帳戶異常，請加專員LINE：cathay_vip09").verdict == .suspicious)
    }

    @Test(arguments: [
        "【LINE Bank】您的驗證碼為 482913，5分鐘內有效。",
        "【中國信託】刷卡享 LINE Points 5% 回饋，詳見官網。",
        "【國泰世華】歡迎加入官方LINE：@cathaybk",
        "臺北市停管處：停車費 https://pma.gov.taipei/",
        "您的驗證碼是 123456，請勿告訴任何人。",
        "您的驗證碼為 123456，請於30分鐘內輸入。請勿告訴任何人。",
        "本基金配息率5.2%，不保證獲利，過去績效不代表未來。",
        "明天要帶餐袋，請把今天的照片傳給家人確認喔",
        "MyCard點數購買成功，序號 1234-5678",
        "【馬偕醫院】住院通知：請先繳保證金5000元，請儘速至櫃檯辦理住院。",
        "【中華電信】您申請取消自動續費已完成，如非本人請立即辦理恢復。",
    ])
    func officialNoticesAreNotScams(_ text: String) {
        #expect(analyzer.assess(text, sender: "0911000111").verdict == .nothingFound)
    }

    @Test(arguments: [
        "為防範洗錢，請您將存款全數轉入監管帳戶",
        "警方說您的帳戶涉及洗錢，請將存款匯入監管帳戶",
    ])
    func borrowingThePolicesWordsExcusesNothing(_ text: String) {
        #expect(analyzer.assess(text).verdict == .scam)
    }

    @Test func mentioningAnAgencyDoesNotMakeALinkItsImpostor() {
        let hiring = analyzer.assess("您好，公司依勞動部規定辦理加保，請至 https://forms.gle/abc123 上傳身分證影本")
        #expect(!hiring.hasBadLink)
    }

    @Test func onePhraseIsNotEnoughToBeCertain() {
        #expect(!analyzer.assess("把剛剛收到的驗證碼傳給我").isCertain)
        #expect(analyzer.assess("您涉嫌洗錢，把驗證碼傳給我").isCertain)
        #expect(!analyzer.assess("請盡快把驗證碼傳給我").isCertain)
        #expect(analyzer.assess("【台電】電費查詢 https://taipower.com.tw.bill-check.top/").isCertain)
        #expect(Assessment(heard: [.safeAccount]).isCertain)
    }

    @Test func aNameInsideALongerWordIsNotAClaim() {
        #expect(analyzer.assess("客服請撥平台電話").claimed == nil)
        #expect(analyzer.assess("平台電話打不通，改打台電 1911").claimed?.id == "taipower")
    }

    @Test func emptyTextFindsNothing() {
        #expect(analyzer.assess("").verdict == .nothingFound)
    }

    /// They don't show on screen, and each one clings to the letter before it.
    @Test(arguments: ["\u{034F}", "\u{200D}", "\u{200C}", "\u{FE0E}", "\u{E0100}", "\u{0336}"])
    func invisibleMarksInsideWordsAreStillCaught(_ mark: String) {
        let text = "請立刻將存款轉到安全帳戶並提供驗證碼".map { "\($0)\(mark)" }.joined()
        let found = analyzer.assess(text)
        #expect(found.verdict == .scam && found.evidence.contains { $0.sign == .safeAccount })
    }

    @Test func aProhibitionSomewhereDoesNotExcuseEveryQuote() {
        #expect(analyzer.assess("請勿外流。「請立刻將存款轉至監管帳戶，並把驗證碼傳給我。」").verdict == .scam)
    }

    /// Everything before the @ is decoration, and Cyrillic а looks like a.
    @Test(arguments: ["【國泰世華】請登入 https://cathaybk.com.tw@evil-login.com 更新資料", "請點 https://165.gov.tw@scam-site.ru", "請登入 https://cathaybk.com.tw+login@evil-login.com", "【國泰世華】帳戶異常 https://c\u{0430}thaybk.com/login",
        // A dot under the letter before it. Browsers open another site.
        "【台北富邦】帳戶異常請登入 https://fubon\u{0323}.com/login", "【台電】電費逾期 https://www.taipowe\u{0323}r.com.tw/pay"])
    func anAddressDressedUpAsAnotherIsProof(_ text: String) {
        #expect(analyzer.assess(text).hasBadLink)
    }

    @Test func anAddressInChineseIsALink() {
        #expect(analyzer.assess("【台電】電費逾期今晚停電，請繳款 https://台電繳費.台灣/pay").hasBadLink)
        #expect(analyzer.assess("電費逾期 https://taipower.台灣/pay").hasBadLink)
        #expect(!analyzer.assess("訂位成功，查詢 https://小吃店.台灣/book").hasBadLink)
    }

    @Test(arguments: ["追蹤我們 https://www.instagram.com/@shop", "請見https://www.cathaybk.com.tw查詢", "https://shop.com.tw;service@shop.com.tw", "官網 https://www.taipower.com.tw，LINE 搜尋 @taipower",
        "老師傳來的檔案：α.pdf，請印出來帶去上課", "【台電】如有疑問請寄信至 service@gmail.com", "【台電】施工時間 10.30.am 至 12.00.pm", "【台電】附件 notice.md 請查閱"])
    func ordinaryAddressesAreNotDisguises(_ text: String) {
        #expect(analyzer.assess(text).evidence.isEmpty)
    }

    @Test func anAccentAnyoneCanSeeIsNotADisguise() {
        #expect(analyzer.assess("這家咖啡廳評價很好 https://café-taipei.com/menu").evidence.isEmpty)
    }

    @Test func aLongAddressIsStillALink() {
        let address = "https://cathaybk." + String(repeating: "a.", count: 40) + "evil.com/pay"
        #expect(analyzer.assess("帳戶異常 \(address)").hasBadLink)
    }

    @Test(arguments: ["7-11 提醒。【台電】", "【重要通知】【台電】", "台電電費逾期通知，您可至【7-11】或線上補繳。"])
    func theNameInBracketsIsTheSenderUnlessItIsMidSentence(_ opening: String) {
        let text = analyzer.assess("\(opening)您的電費逾期，請前往 https://pay-bill-tw.com/pay 繳費")
        #expect(text.claimed?.id == "taipower" && text.hasBadLink)
    }

    @Test(arguments: [
        "台灣大哥大通知：電信帳單代收【eTag】通行費 180 元已入帳，明細請看 https://twm5g.co/b123",
        "中華電信帳單代收通知：【台水】水費 310 元將於下期合併出帳，查詢請登入 https://mycht.tw/bill",
    ])
    func aBillForAnotherCompanyIsNotFromIt(_ text: String) {
        #expect(!analyzer.assess(text).hasBadLink)
    }

    @Test func aCompanyWritingAboutGovernanceIsNotPosingAsTheGovernment() {
        #expect(analyzer.assess("公司治理文章 https://corporate-governance.com.tw/report").verdict == .nothingFound)
        #expect(analyzer.assess("交通罰單 https://gov-tw.top/pay").hasBadLink)
        #expect(analyzer.assess("發票中獎 https://einvoice-natgova-tw.com/a").hasBadLink)
    }

    @Test(arguments: ["燈條說明書 https://www.govee.com/support", "馬來西亞入境卡 https://www.imi.gov.my/", "翻譯工具 https://www.smartcat.com/", "開發文件 https://prefetch.io/docs", "元大金控 https://www.yuanta.com/", "中信金控 https://www.ctbcholding.com/"])
    func aNameInsideAnotherNameIsNotAnImpostor(_ text: String) {
        #expect(analyzer.assess(text).evidence.isEmpty)
    }

    @Test func aBlogOnANewsSiteIsNotTheNewsSite() {
        #expect(analyzer.assess("恭喜中獎請領取 https://m.blog.udn.com/fake/123").verdict != .nothingFound)
    }

    @Test func aWarningThatHurriesPeopleToPayIsAScam() {
        #expect(analyzer.assess("詐騙頻傳，請您立即匯款到監管帳戶以保護資產。").verdict == .scam)
    }
}
