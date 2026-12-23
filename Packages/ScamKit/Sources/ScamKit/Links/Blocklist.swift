import CryptoKit
import Foundation

/// Domains the police have ordered blocked, held as sorted 64-bit hashes so 150,000 of them fit in about 1 MB.
///
/// The file is searched where it lies, because the SMS filter gets very little memory and opens it for every text.
public struct Blocklist: Sendable {
    /// The sorted hashes, 8 bytes each.
    public let data: Data

    public init(data: Data) { self.data = data }

    public init(domains: some Sequence<String>) { self.init(hashes: Set(domains.map(Self.hash))) }

    /// Both lists together, so a bad download can't take away what the app shipped with.
    public func adding(_ other: Blocklist) -> Blocklist { Blocklist(hashes: hashes.union(other.hashes)) }

    private init(hashes: Set<UInt64>) {
        data = hashes.sorted().reduce(into: Data(capacity: hashes.count * 8)) { data, hash in
            withUnsafeBytes(of: hash.littleEndian) { data.append(contentsOf: $0) }
        }
    }

    private var hashes: Set<UInt64> { data.withUnsafeBytes { file in Set((0..<count).map { Self.hash(at: $0, in: file) }) } }

    private static func hash(at index: Int, in file: UnsafeRawBufferPointer) -> UInt64 {
        UInt64(littleEndian: file.loadUnaligned(fromByteOffset: index * 8, as: UInt64.self))
    }

    public static let bundled = Blocklist(data: try! Data(contentsOf: Resource.url("blocklist", "bin"), options: .mappedIfSafe))
    public static var bundledVersion: String { version(of: bundled.data) }

    /// The SHA-256 of a list's file. It shows whether a phone already has that list, and whether a download arrived intact.
    public static func version(of file: Data) -> String {
        SHA256.hash(data: file).map { String(format: "%02x", $0) }.joined()
    }

    public var count: Int { data.count / 8 }

    /// Matches the host itself or a parent, but never a bare public suffix or shared host such as `netlify.app`.
    /// The list only holds full names, so a parent matches only if the police listed that parent.
    public func contains(host: String) -> Bool {
        let labels = host.split(separator: ".")
        guard labels.count >= 2 else { return false }
        return (0...(labels.count - 2)).contains { contains(hash: Self.hash(labels[$0...].joined(separator: "."))) }
    }

    private func contains(hash: UInt64) -> Bool {
        data.withUnsafeBytes { file in
            var low = 0, high = count
            while low < high {
                let middle = (low + high) / 2
                if Self.hash(at: middle, in: file) < hash { low = middle + 1 } else { high = middle }
            }
            return low < count && Self.hash(at: low, in: file) == hash
        }
    }

    /// FNV-1a. Hosted/build.py must use the same function.
    public static func hash(_ domain: String) -> UInt64 {
        domain.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
    }
}
