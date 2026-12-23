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

    @Test(arguments: [
        ("您的動態碼為 482910，請於 3 分鐘內輸入", "482910"), ("您的驗證碼為 1 2 3 4 5 6，切勿告知他人", "1 2 3 4 5 6"),
        ("您的驗證碼為 １２３４５６，請勿告知他人", "１２３４５６"), ("信用卡後三碼 842，請核對", "842"), ("居留證號 A800000014，請確認", "A800000014"),
        ("卡號 4111.2222.3333.4444", "4111"), ("卡號 4111－2222－3333－4444", "4111"), ("您的验证码 482910", "482910"), ("驗証碼 482910", "482910"),
        ("驗證碼 1-2-3-4-5-6", "1-2"), ("驗證碼 1　2　3　4　5　6", "1　2"), ("驗證碼 482910 30 分鐘內有效", "482910"),
        ("驗證碼 482910 年底活動專用", "482910"), ("卡片背面三碼 842", "842"), ("CVV2：842", "842"), ("PIN 4829", "4829"),
        ("我的密碼是 Mei.1958", "1958"), ("身分證 A１２３４５６７８９", "１２３"),
    ])
    func hidesCodesHoweverTheyAreWritten(_ message: String, _ secret: String) {
        #expect(!message.maskingCodes.contains(secret))
    }

    @Test(arguments: ["驗證碼收到了嗎？12.24 09:30 前要繳 300 元", "要驗證碼的都是詐騙，請撥 165", "請勿告知他人安全碼，防詐請撥 165 或 110", "2026-12-24 前輸入密碼", "2026/12/24 前輸入密碼", "115/12/24 消費，請勿提供安全碼",
        "刷卡 1,234,567元，請勿透露後三碼", "PChome 24h 刷卡 NT$1200，請勿透露安全碼", "密碼忘了請打 02-2383-1000", "密碼請到 https://fetc-tw.top/8812345 重設"])
    func aMessageAboutCodesKeepsItsDatesAndLinks(_ message: String) {
        #expect(message.maskingCodes == message)
    }

    @Test(arguments: [
        ("我的密碼是 hunterSecret", "hunterSecret"),
        ("我的密碼是 MyPass!12", "MyPass"),
        ("我的密碼是 abc!123", "abc"),
        ("復原詞 apple banana cherry date elderberry fig grape honeydew indigo jasmine kiwi lemon", "apple"),
        ("復原詞 apple banana cherry date elderberry fig grape honeydew indigo jasmine kiwi lemon", "lemon"),
        ("帳號 0123456789", "0123456789"),
        ("銀行帳號是 1234567890", "1234567890"),
        ("點數卡序號 4829168392", "4829168392"),
        ("驗證碼為 24-11-05", "24-11-05"),
        ("驗證碼為 12-05", "12-05"),
        ("信用卡後3碼 842", "842"),
        ("身分證字號是 A 123456789", "123456789"),
        ("A-123456789", "123456789"),
        ("卡號 4111/2222/3333/4444", "4111"),
        ("我的密碼是 1234.5678", "1234"),
        ("簡訊確認碼為 482916", "482916"),
    ])
    func hidesPasswordsSeedPhrasesAccountsAndFormattedCodes(_ message: String, _ secret: String) {
        #expect(!message.maskingCodes.contains(secret))
    }

    @Test func keepsOrderNumbersAlongsideHiddenCodes() {
        let plain = "訂單編號 202612230001，2026/12/24 前匯款 1500 元，客服 02-2383-1000 https://fetc-tw.top/8812345"
        #expect(plain.maskingCodes == plain)

        let mixed = "訂單編號 9876543210，請打 0912-345-678，驗證碼為 482916"
        let masked = mixed.maskingCodes
        #expect(masked.contains("9876543210") && masked.contains("0912-345-678") && !masked.contains("482916"))
    }
}
