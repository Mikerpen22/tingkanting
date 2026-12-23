import Foundation

/// Finds security incidents in the exchanges' daily 重大訊息 feed.
///
/// Listed companies must disclose serious incidents here, so it is the earliest official source for
/// most large Taiwanese breaches. The feed only holds the latest day, so the app keeps what it finds.
public struct DisclosureParser: Sendable {
    private let directory: Directory

    public init(directory: Directory = .shared) { self.directory = directory }

    public func breaches(in data: Data) throws -> [Breach] {
        try breaches(in: JSONDecoder().decode([[String: String]].self, from: data))
    }

    func breaches(in rows: [[String: String]]) -> [Breach] { rows.compactMap(breach) }

    private func breach(_ row: [String: String]) -> Breach? {
        // The two exchanges name the same columns differently, and one has a trailing space.
        let row = Dictionary(row.map { ($0.key.trimmingCharacters(in: .whitespaces), $0.value) }, uniquingKeysWith: { first, _ in first })
        guard let subject = row["主旨"].map(Self.unwrapped),
              let code = row["公司代號"] ?? row["SecuritiesCompanyCode"],
              let name = (row["公司名稱"] ?? row["CompanyName"])?.replacing(Self.marketMark, with: ""),
              let date = row["發言日期"].flatMap(Self.date),
              let detail = row["說明"].map(Self.unwrapped),
              subject.contains(Self.incident), !subject.contains(Self.noIncident) else { return nil }
        // 「本公司及子公司」 means the parent was hit too.
        let isSubsidiary = subject.contains("子公司") && !subject.contains(/(?:及|與|暨|和).{0,3}子公司/)
        let organisation = isSubsidiary ? subsidiary(in: subject) : directory.organisations.first { $0.stockCode == code }
        let clauses = detail.split { "。;；".contains($0) }.map { $0.split { ",，:：惟".contains($0) }.map(String.init) }
        // Filings mention passwords and orders for other reasons, so only a sentence about a leak says what leaked.
        let leaked = clauses.filter { $0.contains { $0.contains(Self.leak) && !$0.contains(Self.negation) && !$0.contains(Self.staffOnly) } }
            .joined().map { $0.replacing(Self.contacted, with: "") }
            .filter { !$0.contains(Self.negation) && !$0.contains(Self.staffOnly) && !$0.contains(/重設|更換|變更|提醒/) }.joined(separator: " ")
            .replacing(/(?:郵件|郵箱|信箱|(?i:e-?mail))地址/, with: "信箱")
            .replacing(/姓名\S{0,20}手機(?!簡訊|(?i:app))/) { $0.output + "號碼" }
        let exposed = Exposure.allCases.filter { $0.keywords.contains { leaked.localizedCaseInsensitiveContains($0) } }
        return Breach(
            id: "\(code)-\(row["發言日期"]!)-\(row["發言時間"] ?? "")",
            company: organisation?.name ?? (isSubsidiary ? "\(name)的子公司" : name),
            organisationID: organisation?.id,
            date: date,
            summary: subject,
            exposed: exposed,
            deniesLeak: exposed.isEmpty && clauses.joined().contains { $0.contains(Self.denial) && !$0.contains(Self.halfDenial) },
            source: URL(string: "https://mops.twse.com.tw/mops/#/web/t05sr01_1")!
        )
    }

    /// The bank a holding company is filing for. Its broker and insurer share the name, so a bank must be called one.
    private func subsidiary(in subject: String) -> Organisation? {
        guard let marker = subject.range(of: "子公司") else { return nil }
        let named = subject[marker.upperBound...].lowercased()
        return directory.organisations.first { organisation in
            organisation.aliases.contains { named.hasPrefix($0.lowercased()) }
                && (organisation.category != .bank || named.prefix(14).contains("銀行"))
        }
    }

    // Regex isn't Sendable, but these are never changed.
    /// The exchange's notes for investors, as in 國巨*, 麗豐-KY and 太景*-KY.
    private nonisolated(unsafe) static let marketMark = /\*?(?:-(?:KY|DR|創))?$/
    /// Something happened. New security officers and certificates get filed with the same words.
    private nonisolated(unsafe) static let incident =
        /駭客|網路攻擊|勒索|資訊系統[^未無]{0,12}遭[^未無]{0,10}(?:攻擊|入侵)|會員資料[^未無]{0,12}(?:外洩|洩漏|外流|竊|攻擊|入侵|遭未經)|(?:資安|資通安全|資訊安全|個資|個人資料|客戶資料).{0,12}(?:事件|事故|外洩|洩漏|攻擊|入侵|異常|遭)/
    private nonisolated(unsafe) static let noIncident = /澄清|並非事實|不實|媒體報導|辦法|投保|認證|演練/
    private nonisolated(unsafe) static let leak = /外洩|洩漏|外流|竊|存取|擷取|未經授權|涉及[的之]?(?:個人|客戶|會員)?資料(?:為|包含|包括)/
    private nonisolated(unsafe) static let negation = /無|未涉及|未有|未外洩|未發現|未影響|未波及|未受|並未|不含|不包含|不影響/
    /// Employees' details are no use to someone calling a customer.
    private nonisolated(unsafe) static let staffOnly = /^(?!.*(?:客戶|會員|消費者|顧客|用戶|使用者|旅客|玩家|保戶)).*員工(?:之|的)?(?:姓名|資訊|資料|個資|個人資料)/
    /// How the company or the scammer reached people. It says nothing about what leaked.
    private nonisolated(unsafe) static let contacted =
        /(?:官網|手機|簡訊|電話|電子郵件|(?i:e-?mail|line|會員app)|[、及或與和])+(?:等|相關|方式|管道|主動|個別|進行|發送)*(?:通知|聯繫|告知|發布|提醒|宣導|反詐騙|防詐騙)/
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
