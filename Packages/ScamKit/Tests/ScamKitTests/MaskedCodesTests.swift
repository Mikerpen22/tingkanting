import Testing
@testable import ScamKit

struct MaskedCodesTests {
    @Test func hidesCodesButKeepsTheLinkAndTheWords() {
        let message = "驗證碼482916，身分證A123456789，卡號4321 8765 1234 5678，繳 300 元 https://fetc-tw.top/8812345"
        let masked = message.maskingCodes
        #expect(!masked.contains("482916") && !masked.contains("123456789") && !masked.contains("8765"))
        #expect(masked.contains("繳 300 元 https://fetc-tw.top/8812345"))
    }

    @Test func hidesCodesWithLetters() {
        #expect(!"您的驗證碼為 A7K9Q2，請勿告訴他人".maskingCodes.contains("A7K9Q2"))
        #expect(!"我的密碼是 mei19580412".maskingCodes.contains("mei1958"))
    }

    @Test(arguments: ["請匯 12500 元到 fetc-tw.top/8812345", "有事打 0912-345-678 或 +886 912 345 678"])
    func keepsWhatTheFamilyNeedsToJudge(_ message: String) {
        #expect(message.maskingCodes == message)
    }
}
