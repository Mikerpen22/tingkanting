import Foundation
import Testing
@testable import ScamKit

struct WordingTests {
    let rules = TextAnalyzer(wording: nil), analyzer = TextAnalyzer()

    /// Openers and new stories, with nothing in them for a rule to match.
    static let scams = [
        "你好，我是在交友軟體上看到你的，感覺你人很好，可以加個好友聊聊嗎？",
        "我姐姐想跟你買，她不會用蝦皮，你可以直接跟她聯絡嗎",
        "最近有在關注市場嗎？我這邊有整理一些資料，免費分享給有興趣的朋友",
    ]
    /// What people really send each other, and what companies send them.
    static let honest = [
        "媽我今天加班，晚餐不用等我，冰箱的湯你們先喝",
        "明天早上九點社區大掃除，請大家在中庭集合，記得帶手套",
        "哈哈哈那家真的超好吃，下次再約",
        "您的包裹已送達門市，請於7日內憑證件取貨，謝謝",
        "本期電費862元已於12月20日自您的帳戶扣繳成功",
    ]

    @Test(arguments: scams) func catchesWhatNoRuleKnows(_ text: String) {
        #expect(rules.assess(text).verdict == .nothingFound)
        let assessment = analyzer.assess(text)
        #expect(assessment.evidence.map(\.sign) == [.scamWording])
        #expect(assessment.evidence.first?.ranges.isEmpty == false)
    }

    @Test(arguments: honest) func staysQuietAboutOrdinaryMessages(_ text: String) {
        #expect(analyzer.assess(text).verdict == .nothingFound)
    }

    /// It can be wrong, so wording alone never turns a verdict red, calls it certain or hides a text.
    @Test(arguments: TextAnalyzerTests.Sample.all) func onlyEverAddsACaution(_ sample: TextAnalyzerTests.Sample) {
        let found = rules.assess(sample.text, sender: sample.sender), withWording = analyzer.assess(sample.text, sender: sample.sender)
        guard found.verdict == .nothingFound else { return #expect(withWording.verdict == found.verdict && withWording.evidence.count == found.evidence.count) }
        #expect(withWording.verdict != .scam && !withWording.isCertain && !withWording.hasBadLink)
    }

    @Test func theFileKeepsWhatWasLearned() {
        let wording = Wording(weights: [1: 1, 2: -0.5, 3: 0.001], start: -0.25)
        let read = Wording(data: wording.data)
        #expect(abs(read.score([1, 2]) - wording.score([1, 2])) < 0.01)
        // Too small for one step, so it isn't worth its five bytes.
        #expect(read.data.count == 8 + 2 * 5)
    }
}
