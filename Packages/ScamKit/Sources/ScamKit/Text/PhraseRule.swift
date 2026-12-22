import Foundation

/// Wording that raises a sign. Every group must match somewhere in the message.
struct PhraseRule: Sendable {
    let sign: Sign
    let groups: [NSRegularExpression]
    /// Secrecy itself says 「不要告訴」, so only talk about scams can excuse it.
    let isProhibition: Bool

    init(_ sign: Sign, _ groups: String..., isProhibition: Bool = false) {
        self.sign = sign
        self.groups = groups.map { try! NSRegularExpression(pattern: $0) }
        self.isProhibition = isProhibition
    }

    func evidence(in text: NormalizedText) -> Evidence? {
        let hits = groups.map { group in
            text.matches(of: group).filter { !text.isWarning(at: $0, onlyScamTalk: isProhibition) }
        }
        guard hits.allSatisfy({ !$0.isEmpty }) else { return nil }
        return Evidence(sign, ranges: hits.flatMap { $0 }.map(text.originalRange))
    }
}
