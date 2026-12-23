import Foundation

/// A real case the police wrote up, told by the person it happened to.
public struct CaseStory: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let date: Date
    public let story: [String]
    public let tips: [String]

    public static let bundled = try! stories(dashboard: Data(contentsOf: Resource.url("cases", "json")))

    /// Reads the police's 165 打詐儀錶板, which numbers the tips inside one block of text.
    public static func stories(dashboard data: Data, now: Date = .now) throws -> [CaseStory] {
        struct Response: Decodable {
            struct Item: Decodable { let Id: String; let CaseTitle: String; let CaseContent: String; let CaseDate: Date; let PreventionTips: String }
            let body: [Item]
        }
        let cutoff = now.addingTimeInterval(24 * 3600)
        return try JSONDecoder.scamKit.decode(Response.self, from: data).body.filter { $0.CaseDate <= cutoff }.map {
            CaseStory(
                id: $0.Id, title: headline($0.CaseTitle), date: $0.CaseDate, story: lines($0.CaseContent),
                tips: lines($0.PreventionTips).map { String($0.trimmingPrefix(/\d+[、.．]\s*/)) }
            )
        }
    }

    /// The police separate the halves of a headline with wide spaces.
    private static func headline(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespaces)
            .replacing(/([？！，。])\s+/) { String($0.1) }
            .replacing(/(\p{Han}|」)\s+(\p{Han}|「)/) { "\($0.1)，\($0.2)" }
    }

    private static func lines(_ text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// The newest ones, without repeating any.
    public static func merge(_ known: [CaseStory], _ found: [CaseStory], limit: Int = 10) -> [CaseStory] {
        let all = Dictionary((found + known).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }).values
        return Array(all.sorted { ($0.date, $0.id) > ($1.date, $1.id) }.prefix(limit))
    }
}
