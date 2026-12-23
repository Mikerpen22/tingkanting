import Foundation

/// Personal data that a company has said was exposed.
public enum Exposure: String, CaseIterable, Codable, Sendable {
    case name, phone, address, email, nationalID, card, password, order, photo

    public var title: String {
        switch self {
        case .name: "姓名"
        case .phone: "電話"
        case .address: "地址"
        case .email: "電子郵件"
        case .nationalID: "身分證字號"
        case .card: "信用卡"
        case .password: "密碼"
        case .order: "訂單"
        case .photo: "照片"
        }
    }

    /// Words companies use for it in their disclosures.
    var keywords: [String] {
        switch self {
        case .name: ["姓名"]
        case .phone: ["電話", "手機號碼", "手機門號", "聯絡方式"]
        case .address: ["地址", "住址"]
        case .email: ["電子郵件", "email", "e-mail", "信箱"]
        case .nationalID: ["身分證", "身份證"]
        case .card: ["信用卡", "卡號"]
        case .password: ["密碼"]
        case .order: ["訂單", "交易紀錄", "購買紀錄"]
        case .photo: ["照片", "大頭照"]
        }
    }
}

public struct Breach: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let company: String
    public let organisationID: String?
    public let date: Date
    public let summary: String
    public let exposed: [Exposure]
    /// The company stated that no personal data leaked.
    public let deniesLeak: Bool
    public let source: URL

    /// Whether ordinary people have a stake in it. A parts maker's outage is real news, but not theirs.
    public var concernsPeople: Bool { organisationID != nil || !exposed.isEmpty }

    /// Who reported it, so nobody has to take our word for what we say about a company.
    public var sourceName: String {
        source.host().map { Self.sites[$0] ?? $0 } ?? ""
    }

    /// Every site in `Hosted/newsrooms.json` needs a name here, or people see a web address instead.
    static let sites = [
        "ec.ltn.com.tw": "自由時報",
        "fashion.ettoday.net": "ETtoday",
        "finance.ettoday.net": "ETtoday",
        "infosecu.technews.tw": "科技新報",
        "moda.gov.tw": "數位發展部",
        "money.udn.com": "經濟日報",
        "mops.twse.com.tw": "公開資訊觀測站",
        "news.ebc.net.tw": "東森新聞",
        "news.ltn.com.tw": "自由時報",
        "news.pts.org.tw": "公視新聞",
        "news.ttv.com.tw": "台視新聞",
        "news.tvbs.com.tw": "TVBS",
        "otspremium.com": "OTS 沖繩租車",
        "shop.vitabox.com.tw": "VITABOX",
        "technews.tw": "科技新報",
        "udn.com": "聯合新聞網",
        "www.4gamers.com.tw": "4Gamers",
        "www.bnext.com.tw": "數位時代",
        "www.cna.com.tw": "中央社",
        "www.ettoday.net": "ETtoday",
        "www.ey.gov.tw": "行政院",
        "www.fsc.gov.tw": "金管會",
        "www.ikea.com.tw": "IKEA",
        "www.ithome.com.tw": "iThome",
        "www.knews.com.tw": "知新聞",
        "www.malwarebytes.com": "Malwarebytes",
        "www.mirrordaily.news": "鏡報",
        "www.mirrormedia.mg": "鏡週刊",
        "www.nownews.com": "NOWnews",
        "www.npa.gov.tw": "警政署",
        "www.setn.com": "三立新聞",
        "www.sunshine.org.tw": "陽光基金會",
        "www.zhi-shan.org": "至善基金會",
    ]

    /// What scammers can now do with it. This is the part people can act on.
    public var expect: String {
        if exposed.contains(.order) { return "可能有人假冒客服，說得出你買了什麼。" }
        if exposed.contains(.nationalID) { return "有人說得出你的身分證字號，也不代表是真的。" }
        if exposed.contains(.card) { return "看看信用卡帳單，有沒有不認識的消費。" }
        if exposed.contains(.password) { return "換掉密碼。別的網站用同一組，也要換。" }
        if exposed.contains(.name) { return "可能有人打來，叫得出你的名字。" }
        return "可能有人假冒\(company)，說要處理這件事。"
    }
}
