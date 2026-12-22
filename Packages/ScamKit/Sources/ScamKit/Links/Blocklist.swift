import Foundation

/// Domains the police have ordered blocked, held as sorted 64-bit hashes so 150,000 of them fit in about 1 MB.
public struct Blocklist: Sendable {
    private let hashes: [UInt64]

    public init(data: Data) {
        hashes = data.withUnsafeBytes { raw in
            (0..<(raw.count / 8)).map { UInt64(littleEndian: raw.loadUnaligned(fromByteOffset: $0 * 8, as: UInt64.self)) }
        }
    }

    public init(domains: some Sequence<String>) {
        hashes = Set(domains.map(Self.hash)).sorted()
    }

    /// Both lists together, so a bad download can't take away what the app shipped with.
    public func adding(_ other: Blocklist) -> Blocklist { Blocklist(hashes: Set(hashes).union(other.hashes).sorted()) }

    private init(hashes: [UInt64]) { self.hashes = hashes }

    public static let bundled = Blocklist(data: try! Data(contentsOf: Resource.url("blocklist", "bin")))

    public var count: Int { hashes.count }

    public var data: Data {
        hashes.reduce(into: Data(capacity: hashes.count * 8)) { data, hash in
            withUnsafeBytes(of: hash.littleEndian) { data.append(contentsOf: $0) }
        }
    }

    /// Matches the host itself or a parent, but never a bare public suffix or shared host such as `netlify.app`.
    /// The list only holds full names, so a parent matches only if the police listed that parent.
    public func contains(host: String) -> Bool {
        let labels = host.split(separator: ".")
        guard labels.count >= 2 else { return false }
        return (0...(labels.count - 2)).contains { contains(hash: Self.hash(labels[$0...].joined(separator: "."))) }
    }

    private func contains(hash: UInt64) -> Bool {
        var low = 0, high = hashes.count
        while low < high {
            let middle = (low + high) / 2
            if hashes[middle] < hash { low = middle + 1 } else { high = middle }
        }
        return low < hashes.count && hashes[low] == hash
    }

    /// FNV-1a. Hosted/build.py must use the same function.
    public static func hash(_ domain: String) -> UInt64 {
        domain.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
    }

    /// Reads the police CSV files. Throws when a file isn't one, such as an error page served as a success.
    public init(policeFiles: [String]) throws {
        self.init(domains: try policeFiles.flatMap { file in
            let rows = file.split(whereSeparator: \.isNewline)
            let header = rows.first?.split(separator: ",").map { $0.trimmingPrefix("\u{FEFF}") } ?? []
            guard let column = header.firstIndex(where: { $0 == "網域" || $0 == "網址" }) else { throw CocoaError(.fileReadCorruptFile) }
            return rows.dropFirst().compactMap { row in
                let fields = row.split(separator: ",", omittingEmptySubsequences: false)
                return fields.indices.contains(column) ? Self.host(from: fields[column]) : nil
            }
        })
    }

    static func host(from field: Substring) -> String? {
        let trimmed = field.lowercased().trimmingPrefix("?").trimmingPrefix("http://").trimmingPrefix("https://").trimmingPrefix("www.")
        let host = trimmed.prefix { !"/?:#".contains($0) }.trimmingCharacters(in: .whitespaces)
        guard host.contains("."), host.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || ".-_".contains($0)) }),
              !shared.contains(host) else { return nil }
        return host
    }

    /// Hosting and social services that many honest sites share. Blocking one would flag all of them.
    private static let shared: Set<String> = [
        "netlify.app", "vercel.app", "github.io", "web.app", "pages.dev", "google.com", "sites.google.com", "facebook.com",
        "line.me", "lin.ee", "instagram.com", "t.me", "myshopify.com", "wixsite.com", "blogspot.com", "apple.com",
        "apps.apple.com", "play.google.com", "youtube.com", "shopee.tw",
    ]
}
