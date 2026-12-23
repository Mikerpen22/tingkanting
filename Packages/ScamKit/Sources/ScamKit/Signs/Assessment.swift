/// Deliberately has no "safe" case. The engine can recognise a scam but can't tell that a message is honest.
public enum Verdict: String, Codable, Sendable {
    case scam, suspicious, nothingFound
}

public struct Evidence: Hashable, Sendable {
    public let sign: Sign
    /// Where the sign appears in the original message. Empty when the person reported it.
    public let ranges: [Range<String.Index>]
    /// A more specific explanation than the sign's own, such as one naming the organisation.
    public let detail: String?

    public init(_ sign: Sign, ranges: [Range<String.Index>] = [], detail: String? = nil) {
        self.sign = sign
        self.ranges = ranges
        self.detail = detail
    }

    public var truth: String { detail ?? sign.info.truth }
}

public struct Assessment: Sendable {
    public let verdict: Verdict
    /// Strongest first.
    public let evidence: [Evidence]
    /// The real organisation the sender claims to be.
    public let claimed: Organisation?

    public init(evidence: [Evidence], claimed: Organisation? = nil) {
        self.evidence = evidence.sorted { $0.sign.strength > $1.sign.strength }
        self.claimed = claimed
        let score = evidence.reduce(0) { $0 + $1.sign.strength.rawValue }
        verdict = switch score {
        case Strength.proof.rawValue...: .scam
        case Strength.strong.rawValue...: .suspicious
        default: .nothingFound
        }
    }

    /// The link is on the police list or imitates an official site. Unlike wording, that can't be misread, so it's the
    /// only thing that may hide a message.
    public var hasBadLink: Bool { evidence.contains { [.blockedLink, .impostorLink].contains($0.sign) } }

    /// Nothing sure was found. What the sender asks for can still settle it.
    public var isGuess: Bool { verdict == .nothingFound || evidence.contains { $0.sign == .scamWording } }

    /// Whether to say 「這是詐騙」 rather than 「很像詐騙」. One matched phrase can be misread, so proof found in the wording
    /// needs a second serious sign from other words. What the person heard for themselves doesn't.
    public var isCertain: Bool {
        let serious = evidence.filter { $0.sign.strength >= .strong }
        return hasBadLink || serious.contains { proof in
            proof.sign.strength == .proof && (proof.ranges.isEmpty || serious.contains { other in
                other.sign != proof.sign && !other.ranges.contains { range in proof.ranges.contains { $0.overlaps(range) } }
            })
        }
    }

    public init(heard signs: some Sequence<Sign>) {
        self.init(evidence: signs.map { Evidence($0) })
    }
}
