import Foundation

/// A real organisation that scammers impersonate, with contact details verified against its own site.
public struct Organisation: Codable, Hashable, Identifiable, Sendable {
    public enum Category: String, Codable, Sendable {
        case hotline, bank, telecom, utility, government, delivery, shopping, insurance, toll
    }

    public let id: String
    public let name: String
    public let aliases: [String]
    public let category: Category
    /// Works from a mobile phone. Nil when no number could be confirmed on an official page.
    public let phone: String?
    public let domains: [String]
    /// Distinctive words that appear in this organisation's look-alike domains, such as "fetc".
    public let tokens: [String]
    /// Set when the organisation itself is listed, so its filings can be told from its parent's.
    public let stockCode: String?
    /// The official page these details were read from.
    public let sourceURL: URL

    public var phoneURL: URL? { phone.flatMap { URL(string: "tel:\($0.filter(\.isNumber))") } }

    /// Public services link only to their own domains, so any other link under their name is an impostor's.
    var linksOnlyToItself: Bool { category == .government || category == .utility || category == .toll }
}

public struct Directory: Sendable {
    public static let shared = Directory(organisations: Resource.decode("directory", as: [Organisation].self))

    public let organisations: [Organisation]
    private let byID: [String: Organisation]

    public init(organisations: [Organisation]) {
        self.organisations = organisations
        byID = Dictionary(uniqueKeysWithValues: organisations.map { ($0.id, $0) })
    }

    public subscript(id: String) -> Organisation? { byID[id] }

    /// Prefers the name that signs the message in 【brackets】, then the first, because messages often mention several
    /// organisations. Inside a sentence, as in 「代收通知：【台水】水費」, brackets name a bill and not the sender.
    func claimed(in text: String) -> Organisation? {
        let signatures = text.ranges(of: /[【\[][^】\]]{1,20}[】\]]/).filter { bracket in
            text[..<bracket.lowerBound].last { $0 != " " }.map("。!?;\n】]".contains) ?? true
        }
        let mentions = organisations.filter { $0.category != .hotline }.compactMap { organisation -> (Organisation, String.Index, Int)? in
            let hits = organisation.aliases
                .compactMap { name in Self.firstMention(of: name.lowercased(), in: text).map { ($0, name.count) } }
            return hits.min { ($0.0, -$0.1) < ($1.0, -$1.1) }.map { (organisation, $0.0, $0.1) }
        }
        let signed = mentions.filter { mention in signatures.contains { $0.contains(mention.1) } }
        return (signed.isEmpty ? mentions : signed).min { ($0.1, -$0.2) < ($1.1, -$1.2) }?.0
    }

    /// Chinese has no spaces, so 「平台電話」 contains 「台電」 and 「永遠傳來」 contains 「遠傳」.
    private static let wordsRunningIntoNames: Set<String> = ["平台", "櫃台", "前台", "後台", "舞台", "月台", "陽台", "永遠", "真誠", "熱誠"]

    private static func firstMention(of name: String, in text: String) -> String.Index? {
        var searched = text.startIndex
        while let range = text.range(of: name, range: searched..<text.endIndex) {
            let before = text[..<range.lowerBound].suffix(1)
            if !wordsRunningIntoNames.contains(String(before + name.prefix(1))) { return range.lowerBound }
            searched = range.upperBound
        }
        return nil
    }
}

enum Resource {
    #if SWIFT_PACKAGE
    private static let bundle = Bundle.module
    #else
    private final class Marker {}
    private static let bundle = Bundle(for: Marker.self)
    #endif

    static func url(_ name: String, _ type: String) -> URL { bundle.url(forResource: name, withExtension: type)! }

    /// Bundled files are checked by tests, so a decoding failure is a build mistake.
    static func decode<T: Decodable>(_ name: String, as type: T.Type) -> T {
        try! JSONDecoder.scamKit.decode(type, from: Data(contentsOf: url(name, "json")))
    }
}

extension JSONDecoder {
    static var scamKit: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
