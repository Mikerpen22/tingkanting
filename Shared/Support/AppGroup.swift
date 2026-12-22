import Foundation
import ScamKit

struct CheckedMessage: Sendable {
    let text: String
    let assessment: Assessment
}

/// Storage the app shares with its extensions and widget.
enum AppGroup {
    static let id = "group.com.mikerpen22.tingkanting"
    // UserDefaults is thread-safe but not marked Sendable.
    nonisolated(unsafe) static let defaults = UserDefaults(suiteName: id)!

    static var blocklistURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)?.appending(path: "blocklist.bin")
    }

    /// The newest police list on this phone, or the one the app shipped with.
    static func analyzer() -> TextAnalyzer {
        let downloaded = blocklistURL.flatMap { try? Data(contentsOf: $0, options: .mappedIfSafe) }.map(Blocklist.init(data:))
        return TextAnalyzer(blocklist: downloaded ?? .bundled)
    }

    /// Off the main thread, so the hand keeps moving while it reads.
    @concurrent static func check(_ text: String) async -> CheckedMessage {
        CheckedMessage(text: text, assessment: analyzer().assess(text))
    }

    static func load<T: Decodable>(_ key: String, as type: T.Type) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    static func save(_ value: some Encodable, as key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
