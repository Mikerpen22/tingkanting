import Foundation

/// Finds security incidents in the exchanges' daily 重大訊息 feed.
///
/// Listed companies must disclose serious incidents here, so it is the earliest official source for
/// most large Taiwanese breaches. The feed only holds the latest day, so the app keeps what it finds.
public struct DisclosureParser: Sendable {
    private let directory: Directory

    public init(directory: Directory = .shared) { self.directory = directory }

    public func breaches(in data: Data, now: Date = .now) throws -> [Breach] {
        try breaches(in: JSONDecoder().decode([[String: String]].self, from: data), now: now)
    }

    func breaches(in rows: [[String: String]], now: Date = .now) -> [Breach] { rows.compactMap { breach($0, now: now) } }

    private func breach(_ row: [String: String], now: Date) -> Breach? {
        // The two exchanges name the same columns differently, and one has a trailing space.
        let row = Dictionary(row.map { ($0.key.trimmingCharacters(in: .whitespaces), $0.value) }, uniquingKeysWith: { first, _ in first })
        guard let subject = row["主旨"].map(Self.unwrapped),
              let code = row["公司代號"] ?? row["SecuritiesCompanyCode"],
              let name = (row["公司名稱"] ?? row["CompanyName"])?.replacing(Self.marketMark, with: ""),
              let date = row["發言日期"].flatMap(Self.date),
              date <= now.addingTimeInterval(24 * 3600),
              let detail = row["說明"].map(Self.unwrapped),
              subject.replacing(Self.subjectDenial, with: "").contains(Self.incident), !subject.contains(Self.noIncident) else { return nil }
        // 「本公司及子公司」 means the parent was hit too; 「代子公司A及子公司B」 is only the subsidiaries.
        let isSubsidiary = subject.contains(/(?:子|孫)公司/)
            && !subject.contains(/(?:本|母)公司(?:及|與|暨|和).{0,4}(?:子|孫)公司/)
        let organisation = isSubsidiary ? subsidiary(in: subject) : directory.organisations.first { $0.stockCode == code }
        let clauses = detail.split { "。;；".contains($0) }.map { $0.split { ",，:：惟".contains($0) }.map(String.init) }
        // Filings mention passwords and orders for other reasons, so only a sentence about a leak says what leaked.
        let leaked = clauses.filter { $0.contains { $0.contains(Self.leak) && !$0.contains(Self.negation) && !$0.contains(Self.staffOnly) } }
            .joined().map { $0.replacing(Self.contacted) { $0.output.verb == nil ? $0.output.0 : "" } }
            .filter { !$0.contains(Self.negation) && !$0.contains(Self.staffOnly) && !$0.contains(/重設|更換|變更|提醒/) }.joined(separator: " ")
            .replacing(/(?:郵件|郵箱|信箱|(?i:e-?mail))地址/, with: "信箱")
            .replacing(/姓名\S{0,20}手機(?!簡訊|(?i:app))/) { $0.output + "號碼" }
        let exposed = Exposure.allCases.filter { $0.keywords.contains { leaked.localizedCaseInsensitiveContains($0) } }
        return Breach(
            id: "\(code)-\(row["發言日期"]!)-\(row["發言時間"] ?? "")",
            company: organisation?.name ?? (isSubsidiary ? "\(name)的\(subject.contains("子公司") ? "子公司" : "孫公司")" : name),
            organisationID: organisation?.id,
            date: date,
            summary: subject,
            exposed: exposed,
            deniesLeak: exposed.isEmpty && clauses.joined().contains { $0.contains(Self.denial) && !$0.contains(Self.halfDenial) },
            source: URL(string: "https://mops.twse.com.tw/mops/#/web/t05sr01_1")!
        )
    }

    /// The bank or insurer a holding company is filing for. Its broker shares the name, so a bank must be called one
    /// in the subsidiary's own name, before the rest of the headline.
    private func subsidiary(in subject: String) -> Organisation? {
        let header = subject[..<(subject.firstMatch(of: /公告|說明|發生|遭|，/)?.range.lowerBound ?? subject.endIndex)]
        for marker in header.matches(of: /(?:子|孫)公司/) {
            let tail = header[marker.range.upperBound...]
            let end = tail.firstMatch(of: /、|及|與|暨|和/)?.range.lowerBound ?? tail.endIndex
            let named = tail[..<end].lowercased()
            if let found = directory.organisations.first(where: { organisation in
                organisation.aliases.contains { named.hasPrefix($0.lowercased()) }
                    && (organisation.category != .bank || named.contains("銀行"))
            }) {
                return found
            }
        }
        return nil
    }

    // Regex isn't Sendable, but these are never changed.
    /// The exchange's notes for investors, as in 國巨*, 麗豐-KY and 太景*-KY.
    private nonisolated(unsafe) static let marketMark = /\*?(?:-(?:KY|DR|創))?$/
    /// Something happened. New security officers and certificates get filed with the same words.
    private nonisolated(unsafe) static let incident =
        /駭客|網路攻擊|勒索|資訊系統[^未無沒]{0,12}遭[^未無沒]{0,10}(?:攻擊|入侵)|會員資料[^未無沒]{0,12}(?:外洩|洩漏|外流|竊|攻擊|入侵|遭未經)|(?:資安|資通安全|資訊安全|個資|個人資料|客戶資料)[^未無沒]{0,12}(?:事件|事故|外洩|洩漏|攻擊|入侵|異常|遭)/
    private nonisolated(unsafe) static let subjectDenial =
        /(?:並?[無未]|沒有|未有|未發生)(?:發生)?(?:任何)?(?:資安|資通安全|資訊安全|個資|個人資料|客戶資料|會員資料)(?:事件|事故|外洩|洩漏|外流)|(?:並?[無未]|沒有)遭受?(?:駭客|網路攻擊|攻擊|入侵)/
    private nonisolated(unsafe) static let noIncident =
        /澄清|否認|並非事實|不實|媒體報導|傳聞|謠言|辦法|投保|認證|演練|^(?!.*(?:遭|受到)).*(?:(?:成立|設立|設置|建置).{0,12}(?:小組|委員會|中心|團隊|部門|組織)|(?:推出|發表|研發|上市).{0,16}(?:新?產品|方案|服務|系統)|防範(?:駭客|網路攻擊|勒索|資安|入侵))/
    private nonisolated(unsafe) static let leak = /外洩|洩漏|外流|竊|存取|擷取|未經授權|涉及[的之]?(?:個人|客戶|會員)?資料(?:為|包含|包括)/
    private nonisolated(unsafe) static let negation =
        /(?:並?無|尚無|沒(?:有)?|未)(?:涉及?|有|外洩|洩漏|外流|流出|發現|影響|波及|受|包含|含|遭|存取|竊|資料|個資|個人資料|客戶|會員|信用卡|任何)|並(?:未|無|沒有)|不(?:含|包含|涉及|影響)/
    /// Employees' details are no use to someone calling a customer.
    private nonisolated(unsafe) static let staffOnly = /^(?!.*(?:客戶|會員|消費者|顧客|用戶|使用者|旅客|玩家|保戶)).*員工(?:之|的)?(?:姓名|資訊|資料|個資|個人資料)/
    /// How the company or the scammer reached people. It says nothing about what leaked.
    /// Possessive runs with an optional verb consume each channel chain once, keeping hostile input linear.
    private nonisolated(unsafe) static let contacted =
        /(?:官網|手機|簡訊|電話|電子郵件|(?i:e-?mail|line|會員app)|[、及或與和])++(?:等|相關|方式|管道|主動|個別|進行|發送)*+(?<verb>通知|聯繫|告知|發布|提醒|宣導|反詐騙|防詐騙)?/
    private nonisolated(unsafe) static let denial =
        /(?:無|未有|未涉及|未造成|沒有).{0,20}(?:個資|個人資料|客戶資料|會員資料).{0,12}(?:外洩|洩漏|外流|遭竊)|(?:個資|個人資料|客戶資料|會員資料).{0,6}(?:未|無|沒有).{0,4}(?:外洩|洩漏|外流|遭竊)/
    private nonisolated(unsafe) static let halfDenial = /排除|確認|可能|調查|證據|跡證|[未無有]發現|(?:跡象|事證)顯示|(?:其他|其餘).{0,4}(?:個資|個人資料|客戶資料|會員資料)/

    /// Disclosures are hard-wrapped with full-width padding in the middle of words.
    private static func unwrapped(_ text: String) -> String { text.filter { !$0.isWhitespace } }

    /// "1151221" is 21 December of year 115 of the Republic, or 2026.
    private static func date(_ text: String) -> Date? {
        guard text.count == 7, let number = Int(text) else { return nil }
        return Calendar.taipei.date(from: DateComponents(year: number / 10_000 + 1911, month: number / 100 % 100, day: number % 100))
    }
}

extension Calendar {
    public static let taipei: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return calendar
    }()
}
