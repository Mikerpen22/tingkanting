import Foundation

/// What a person has already lost or handed over.
///
/// Steps and wording follow 165, the National Police Agency, the FSC regulation on fraud reports and
/// other official pages, checked 2026-12-22. Sources are listed in FORMichael.md.
public enum Loss: String, CaseIterable, Codable, Identifiable, Sendable {
    case transfer, card, code, bankCard, cash, giftCard, personalData, app, intimatePhoto

    public var id: Self { self }

    /// Someone else may be watching or controlling this phone, so its calls can't be trusted.
    public var needsAnotherPhone: Bool { self == .app }

    public var title: String {
        switch self {
        case .transfer: "轉帳或匯款"
        case .card: "刷了信用卡"
        case .code: "給了驗證碼或密碼"
        case .bankCard: "交出提款卡或存摺"
        case .cash: "把現金交給人"
        case .giftCard: "買點數給了序號"
        case .personalData: "給了身分證或個資"
        case .app: "裝了他給的 App"
        case .intimatePhoto: "私密照被威脅"
        }
    }

    public var steps: [RescueStep] {
        switch self {
        case .transfer: [
            .init("打 165", "告訴警察匯到哪個帳號、多少錢、幾點匯的。", .call("165")),
            .init("打給你的銀行", "說你被騙了，請他們幫忙攔下這筆錢。", .callBank),
            .keepEvidence,
            .init("今天去派出所報案", "帶身分證和匯款紀錄。銀行最多先凍結 48 小時，要拿到「受理案件證明單」才算報案完成。", .findPolice),
        ]
        case .card: [
            .init("打給發卡銀行", "請他們停卡，並說這筆是被騙的。號碼在卡片背面。", .callBank),
            .init("請銀行查手機支付", "問這張卡有沒有被綁到別人的 Apple Pay 或 Google Pay。"),
            .init("打 165", "告訴警察網址和刷卡金額。", .call("165")),
            .report,
        ]
        case .code: [
            .init("打給你的銀行", "請他們先停用網路銀行，再換密碼。", .callBank),
            .init("打 165", "告訴警察你給了什麼，給了誰。", .call("165")),
            .keepEvidence,
            .report,
        ]
        case .bankCard: [
            .init("打給你的銀行", "馬上掛失提款卡。", .callBank),
            .init("打 165", "告訴警察卡片交給誰，或寄到哪裡。", .call("165")),
            .init("今天去派出所報案", "帶對話紀錄和寄件單。帳戶可能被拿去騙別人，越早報案對你越好。", .findPolice),
        ]
        case .cash: [
            .init("打 110", "告訴警察在哪裡、交給誰。如果他還會再來，一定要說。", .call("110")),
            .init("不要再跟他見面", "也不要自己抓人。"),
            .keepEvidence,
            .report,
        ]
        case .giftCard: [
            .init("不要再傳序號", "還沒傳出去的卡，先收好。"),
            .init("請點數公司鎖卡", "GASH 可以照 165 的說明鎖卡。其他點數，打卡片上的客服電話。", .open(URL(string: "https://165.npa.gov.tw/#/article/A/1018")!)),
            .init("打 165", "告訴警察買了幾張、多少錢。", .call("165")),
            .report,
        ]
        case .personalData: [
            .init("之後有人打來，先掛斷", "他說得出你的名字和身分證字號，也不代表是真的。"),
            .init("申請聯徵中心註記", "免費。提醒銀行，有人用你的名字辦貸款時要多查證。", .dial("02-2316-3232")),
            .init("身分證被拿走，要掛失", "親自去戶政事務所，或打電話給戶籍地的戶政事務所。"),
        ]
        case .app: [
            .init("開飛航模式", "先讓對方連不到你的手機。"),
            .init("用別支手機打給銀行", "請他們先停用網路銀行。", .callBank),
            .init("用別支手機打 165", "告訴警察裝了什麼，誰叫你裝的。", .call("165")),
            .init("把證據拍下來", "用別支手機，拍下那個 App、對話和網址。"),
            .init("拍好了，再刪掉那個 App", "還有不認識的「描述檔」，也要刪掉。", .removeProfile),
        ]
        case .intimatePhoto: [
            .init("不要付錢，不要刪對話", "付了，他只會要更多。對話是證據。"),
            .init("打給性影像處理中心", "每天 9 點到 22 點。他們會幫你讓照片下架。", .dial("02-6605-7373")),
            .init("打 110", "可以要求同性別的警察幫你。", .call("110")),
            .init("心裡難受，打 1925", "24 小時都有人陪你說話，不用錢。", .call("1925")),
        ]
        }
    }
}

public struct RescueStep: Hashable, Sendable {
    public enum Action: Hashable, Sendable {
        /// A hotline in the directory, by id.
        case call(String)
        case dial(String)
        /// The person picks their bank, because only they know which one.
        case callBank
        case findPolice
        case open(URL)
        /// Only the person can, in 設定.
        case removeProfile
    }

    public let title: String
    public let detail: String
    public let action: Action?

    init(_ title: String, _ detail: String, _ action: Action? = nil) {
        self.title = title
        self.detail = detail
        self.action = action
    }

    static let keepEvidence = RescueStep("把證據留下來", "對話、帳號、電話、網址都截圖。不要刪掉。")
    static let report = RescueStep("去派出所報案", "帶身分證和截圖。只打 165 還不算報案。", .findPolice)
}
