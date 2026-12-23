import Foundation

/// Reported fraud for one day or one month, from the police's 165 打詐儀錶板.
public struct FraudStats: Codable, Equatable, Sendable {
    public struct Method: Codable, Equatable, Identifiable, Sendable {
        public let name: String
        public let cases: Int
        public let loss: Int
        public var id: String { name }
        public var averageLoss: Int { cases == 0 ? 0 : loss / cases }
    }

    public let date: Date
    public let cases: Int
    /// New Taiwan dollars.
    public let loss: Int
    public let methods: [Method]

    public init(date: Date, cases: Int, loss: Int, methods: [Method]) {
        self.date = date
        self.cases = cases
        self.loss = loss
        self.methods = methods
    }

    /// The figures on the day the app was built, so the screen is never empty. They carry their date.
    public static let bundledDay = try! FraudStats(dashboard: Data(contentsOf: Resource.url("daily", "json")))
    public static let bundledMonth = try! FraudStats(dashboard: Data(contentsOf: Resource.url("monthly", "json")))

    /// The dashboard reports losses in units of NT$10,000 and dates as midnight Taipei time.
    public init(dashboard data: Data, now: Date = .now) throws {
        struct Response: Decodable {
            struct Body: Decodable {
                struct Item: Decodable { let Name: String; let Cases: Int; let Losses: Double }
                let Date: Date; let TotalCases: Int; let TotalLosses: Double; let TopFive: [Item]
            }
            let body: Body
        }
        let body = try JSONDecoder.scamKit.decode(Response.self, from: data).body
        // The screen draws one bubble per person, and methods with the same base name are summed.
        // Taiwan loses about NT$10 billion in a bad month, or 1 million of these units.
        guard body.Date <= now.addingTimeInterval(24 * 3600),
              (1...1_000_000).contains(body.TotalCases),
              body.TopFive.count <= 20,
              body.TopFive.allSatisfy({ (0...body.TotalCases).contains($0.Cases) }),
              ([body.TotalLosses] + body.TopFive.map(\.Losses)).allSatisfy((0...1e9).contains) else {
            throw CocoaError(.coderInvalidValue)
        }
        self.init(
            date: body.Date, cases: body.TotalCases, loss: Int(body.TotalLosses * 10_000),
            // The police split 假交友 by what comes after it. People only need it once.
            methods: Dictionary(grouping: body.TopFive) { Self.plainName($0.Name) }.map { name, items in
                Method(name: name, cases: items.reduce(0) { $0 + $1.Cases }, loss: items.reduce(0) { $0 + Int($1.Losses * 10_000) })
            }
            .sorted { ($0.cases, $0.name) > ($1.cases, $1.name) }
        )
    }

    /// True when these monthly figures are for a month before the last complete calendar month in Taipei time.
    public func isBeforeLastCompleteMonth(at now: Date = .now) -> Bool {
        let thisMonth = Calendar.taipei.dateInterval(of: .month, for: now)!.start
        let lastComplete = Calendar.taipei.date(byAdding: .month, value: -1, to: thisMonth)!
        return date < lastComplete
    }

    /// 「假交友(投資詐財)詐騙」 reads better as 「假交友」.
    private static func plainName(_ name: String) -> String {
        String(name.prefix { $0 != "(" && $0 != "（" }.replacing(/詐財詐騙$|詐騙$/, with: ""))
    }
}
