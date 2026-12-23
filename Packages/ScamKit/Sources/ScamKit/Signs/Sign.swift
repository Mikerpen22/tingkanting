/// One warning sign of fraud.
///
/// Text analysis and the tap-what-they-said checklists both produce `Sign`s, so a phrase
/// found in a message and the same phrase heard on a call always lead to the same verdict.
public enum Sign: String, CaseIterable, Codable, Sendable {
    case accountCrime, safeAccount, secrecy, transferToPolice, remoteStatement
    case atmSetting, askForCode, handOverCard, cashPickup, giftCard, installApp
    case guaranteedProfit, investGroup, payFirst, onlineLove
    case newNumber, borrowMoney, sellerCheck, offPlatform, easyMoney
    case prize, threat, recoverMoney, urgency, foreignNumber
    case blockedLink, impostorLink, paymentLink, riskyLink, shortLink, notFrom111
    case scamWording
}

public enum Strength: Int, Comparable, Sendable {
    /// Common in honest messages too.
    case weak = 1
    /// Honest senders rarely do this.
    case strong = 2
    /// No honest bank, agency or company ever does this.
    case proof = 4

    public static func < (a: Strength, b: Strength) -> Bool { a.rawValue < b.rawValue }
}

extension Sign {
    public struct Info: Sendable {
        public let strength: Strength
        /// How a person would describe it, for the checklists.
        public let heard: String
        /// Why it gives the scam away.
        public let truth: String
    }

    public var info: Info { Self.catalog[self]! }
    public var strength: Strength { info.strength }

    private static let catalog: [Sign: Info] = [
        .accountCrime: .init(strength: .strong, heard: "說我的帳戶或證件涉案", truth: "先掛斷，自己打 165 查證。"),
        .safeAccount: .init(strength: .proof, heard: "要我把錢轉到安全帳戶", truth: "沒有安全帳戶，也沒有監管帳戶。"),
        .secrecy: .init(strength: .proof, heard: "叫我不要告訴家人或行員", truth: "叫你不要告訴家人，就是詐騙。"),
        .transferToPolice: .init(strength: .proof, heard: "說要幫我轉接 165 或警察", truth: "要查證，先掛斷，再自己打 165。"),
        .remoteStatement: .init(strength: .proof, heard: "用 LINE 或視訊做筆錄", truth: "警察不會用 LINE 或視訊做筆錄。"),
        .atmSetting: .init(strength: .proof, heard: "要我操作 ATM 或網銀解除設定", truth: "ATM 和網銀不能解除分期，也不能退款。"),
        .askForCode: .init(strength: .proof, heard: "要我給驗證碼或密碼", truth: "驗證碼和密碼不要告訴任何人，銀行的人也一樣。"),
        .handOverCard: .init(strength: .proof, heard: "要我交出提款卡或存摺", truth: "提款卡和存摺，不要交給任何人。"),
        .cashPickup: .init(strength: .proof, heard: "要派人來收現金", truth: "警察和檢察官不會派人跟你收現金。"),
        .giftCard: .init(strength: .proof, heard: "要我買點數卡給他序號", truth: "點數只能儲值遊戲。要你傳序號，就是詐騙。"),
        .installApp: .init(strength: .strong, heard: "要我安裝他給的 App", truth: "來路不明的 App 可以看到你的畫面和簡訊。"),
        .guaranteedProfit: .init(strength: .proof, heard: "保證賺錢、穩賺不賠", truth: "合法業者依法不能保證獲利。"),
        .investGroup: .init(strength: .strong, heard: "拉我進投資群組", truth: "群組裡的老師和同學，可能是同一夥人。"),
        .payFirst: .init(strength: .proof, heard: "要先付一筆錢才能領錢", truth: "要先付錢才能領錢，就是騙局。"),
        .onlineLove: .init(strength: .strong, heard: "沒見過面的網友跟我談錢", truth: "沒見過面就談錢，先跟親友說。"),
        .newNumber: .init(strength: .weak, heard: "說是親友，換了號碼", truth: "打他原本的號碼，確認是不是本人。"),
        .borrowMoney: .init(strength: .strong, heard: "急著跟我借錢", truth: "先掛掉，打他原本的號碼再說。"),
        .sellerCheck: .init(strength: .proof, heard: "要我認證賣場或簽保障", truth: "說無法下單，要你找客服認證，是詐騙。"),
        .offPlatform: .init(strength: .strong, heard: "要我離開平台私下交易", truth: "離開平台，就沒有付款保障。"),
        .easyMoney: .init(strength: .strong, heard: "工作輕鬆，薪水很高", truth: "輕鬆高薪，可能是要騙你的帳戶。"),
        .prize: .init(strength: .strong, heard: "說我中獎或有錢可領", truth: "沒參加過的活動，不會中獎。"),
        .threat: .init(strength: .proof, heard: "威脅要公開照片或傷害家人", truth: "先別付錢，付了只會要更多。"),
        .recoverMoney: .init(strength: .proof, heard: "說能幫我追回被騙的錢", truth: "說有特殊管道能追回錢的，就是詐騙。"),
        .urgency: .init(strength: .weak, heard: "催我馬上處理", truth: "一直催你，是不想讓你查證。"),
        .foreignNumber: .init(strength: .weak, heard: "號碼開頭是 +", truth: "開頭是 +，就是從國外打來的。"),
        .blockedLink: .init(strength: .proof, heard: "網址已被警方封鎖", truth: "這個網址在警方的詐騙網站名單上。"),
        .impostorLink: .init(strength: .proof, heard: "網址是假冒的", truth: "這不是官方網址。"),
        .paymentLink: .init(strength: .strong, heard: "要我點連結付款", truth: "不要從訊息裡的連結付錢或填資料。"),
        .riskyLink: .init(strength: .weak, heard: "網址很奇怪", truth: "詐騙網站很常用這種網址。"),
        .shortLink: .init(strength: .weak, heard: "是縮短的網址", truth: "短網址看不出會連到哪裡。"),
        .notFrom111: .init(strength: .weak, heard: "自稱政府，但不是 111 傳來的", truth: "政府簡訊是 111 傳來的，開頭有你的手機末三碼。"),
        .scamWording: .init(strength: .strong, heard: "說法很像詐騙", truth: "詐騙訊息常這樣寫。"),
    ]
}
