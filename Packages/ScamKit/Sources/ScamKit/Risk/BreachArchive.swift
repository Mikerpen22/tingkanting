import Foundation

extension Breach {
    /// Incidents confirmed by hand, as of the day the app was built.
    public static let archive = Resource.decode("breaches", as: [Breach].self)

    /// Reads a newer copy of the archive.
    public static func archive(in data: Data) throws -> [Breach] { try JSONDecoder.scamKit.decode([Breach].self, from: data) }

    /// Adds newly found incidents, newest first, without repeating ones already known.
    public static func merge(_ known: [Breach], _ found: [Breach]) -> [Breach] {
        Dictionary((known + found).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }).values
            .sorted { ($0.date, $0.id) > ($1.date, $1.id) }
    }
}
