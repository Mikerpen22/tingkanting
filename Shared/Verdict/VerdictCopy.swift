import ScamKit
import SwiftUI

extension Verdict {
    var pose: PalmPose {
        switch self {
        case .scam: .stop
        case .suspicious: .wait
        case .nothingFound: .unsure
        }
    }

    var tint: Color {
        switch self {
        case .scam: Color(.danger)
        case .suspicious: Color(.caution)
        case .nothingFound: Color(.ink)
        }
    }
}

extension Assessment {
    var headline: String {
        switch verdict {
        case .scam: isCertain ? "這是詐騙" : "很像詐騙"
        case .suspicious: "先不要照做"
        case .nothingFound: evidence.isEmpty ? "沒找到詐騙特徵" : "還不能確定"
        }
    }

    var advice: String {
        switch verdict {
        case .scam: "不要點，不要回，先別刪掉。"
        case .suspicious: "先問過親友，或打電話查證。"
        // A hint too weak to accuse on still says what to check.
        case .nothingFound: evidence.first?.truth ?? "不代表安全。別給錢，別給密碼。"
        }
    }

    /// The advice still worth words once the pictures and buttons have said the rest.
    var caveat: String? { verdict == .nothingFound ? advice : nil }

    /// Why, strongest first. Capped because three is enough to convince.
    var reasons: [String] {
        guard verdict != .nothingFound else { return [] }
        return evidence.map(\.truth).prefix(3).map { $0 }
    }

    var spoken: String { ([headline + "。", advice] + reasons).joined() }

    /// What a family member sees when the check is passed to them.
    /// - Parameter message: With its codes already hidden.
    func shareText(masked message: String?) -> String {
        let quoted = message.map { "\n\n收到的訊息：\n\($0)" } ?? ""
        return "我用「停看聽」查了一下：\(headline)。\(reasons.first ?? advice)\n你幫我看看好嗎？\(quoted)"
    }
}
