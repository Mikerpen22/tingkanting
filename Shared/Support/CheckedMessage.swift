import Foundation
import ScamKit

struct CheckedMessage: Sendable {
    let text: String
    /// Without codes and card numbers, for passing on. A long chat takes a while, so it's ready before anyone asks.
    let masked: String
    let assessment: Assessment
}

extension AppGroup {
    static var blocklistURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)?.appending(path: "blocklist.bin")
    }

    /// The newest police list on this phone, or the one the app shipped with.
    static func analyzer(wording: Wording? = .bundled) -> TextAnalyzer {
        let downloaded = blocklistURL.flatMap { try? Data(contentsOf: $0, options: .mappedIfSafe) }.map(Blocklist.init(data:))
        return TextAnalyzer(blocklist: downloaded ?? .bundled, wording: wording)
    }

    /// Off the main thread, so the hand keeps moving while it reads.
    @concurrent static func check(_ text: String) async -> CheckedMessage {
        CheckedMessage(text: text, masked: text.maskingCodes, assessment: analyzer().assess(text))
    }
}
