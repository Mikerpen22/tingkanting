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
        case .phone: ["電話", "手機號碼", "聯絡方式"]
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
        switch source.host() {
        case "mops.twse.com.tw": "公開資訊觀測站"
        case "www.cna.com.tw": "中央社"
        case "www.ithome.com.tw": "iThome"
        case "www.knews.com.tw": "知新聞"
        case "www.malwarebytes.com": "Malwarebytes"
        case let host: host ?? ""
        }
    }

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
