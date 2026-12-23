import Foundation

/// Checks a message on the device. Nothing the person pastes leaves the phone.
public struct TextAnalyzer: Sendable {
    private let directory: Directory
    private let links: LinkInspector
    private let wording: Wording?

    /// - Parameter wording: Left out for training it, which needs to see what the rules find on their own.
    public init(directory: Directory = .shared, blocklist: Blocklist = .bundled, wording: Wording? = .bundled) {
        self.directory = directory
        self.wording = wording
        links = LinkInspector(directory: directory, blocklist: blocklist)
    }

    /// Much cheaper than a full check, and needs none of the lists.
    public static func hasLink(_ message: String) -> Bool { !LinkInspector.links(in: NormalizedText(message)).isEmpty }

    /// What `Wording` sees in a message. For training it.
    public func features(of message: String, sender: String? = nil) -> Set<UInt32> {
        let text = NormalizedText(message)
        return Wording.features(of: text, links: marks(LinkInspector.links(in: text)), signs: assess(message, sender: sender).evidence.map(\.sign))
    }

    /// - Parameter sender: The phone number or short code, when known.
    public func assess(_ message: String, sender: String? = nil) -> Assessment {
        let plain = NormalizedText(message)
        let claimed = directory.claimed(in: plain.string)
        let found = LinkInspector.links(in: plain)
        let unaccountable = found.filter { !links.isAccountable($0.host) }
        // Phishing borrows the police's words. A warning that leads to an unknown site gets no benefit of the doubt.
        let text = unaccountable.isEmpty ? plain : plain.withoutScamTalk()
        let asksForPayment = !unaccountable.isEmpty && PhraseRule.payment.evidence(in: text) != nil
        let phrases = PhraseRule.all.compactMap { $0.evidence(in: text) }
        // Friends and employers mention 監理站 too. Only a message that names itself and wants something is speaking for it.
        let isFromClaimed = claimed.map { speaks(for: $0, in: text.string) } == true
            && (asksForPayment || !phrases.isEmpty || text.string.contains { "【[".contains($0) })
        let linkEvidence = found.compactMap { links.evidence(for: $0, claimed: isFromClaimed ? claimed : nil) }
            + (isFromClaimed ? personalLine(in: text, claimed: claimed) : [])

        let payment: [Evidence] = asksForPayment ? [Evidence(.paymentLink, ranges: unaccountable.map(\.range))] : []
        let hasRiskyLink = linkEvidence.contains { $0.sign == .riskyLink }
        let lures = hasRiskyLink ? PhraseRule.withOddLink.compactMap { $0.evidence(in: text) } : []
        // A shop counting down to a prize draw on its own site is advertising.
        let isAdvertising = !found.isEmpty && unaccountable.isEmpty

        let evidence = merge(linkEvidence + phrases.filter { !(isAdvertising && Self.advertising.contains($0.sign)) } + payment + lures + senderEvidence(sender, claimed: claimed))
        let assessment = Assessment(evidence: evidence, claimed: claimed)
        // Only where the rules found too little to warn, so it can never be what turns a verdict red.
        guard assessment.verdict == .nothingFound, let wording else { return assessment }
        let marks = marks(found)
        guard wording.score(Wording.features(of: plain, links: marks, signs: evidence.map(\.sign))) > 0 else { return assessment }
        let clause = wording.clause(of: plain, links: marks).map { [plain.originalRange(of: $0)] }
        return Assessment(evidence: evidence + [Evidence(.scamWording, ranges: clause ?? [])], claimed: claimed)
    }

    private func marks(_ found: [Link]) -> [Wording.LinkMark] {
        found.map { ($0.place, links.isOfficial($0.host) ? 0xE001 : links.isAccountable($0.host) ? 0xE002 : 0xE000) }
    }

    private static let advertising: Set<Sign> = [.prize, .urgency]

    /// Names itself 【like this】, 「我是…」, or in its first words.
    private func speaks(for organisation: Organisation, in text: String) -> Bool {
        organisation.aliases.contains { name in
            guard let range = text.range(of: name.lowercased()) else { return false }
            let before = text[..<range.lowerBound]
            return before.count < 4 || before.hasSuffix("是") || before.suffix(8).contains { "【[".contains($0) }
        }
    }

    /// Official LINE accounts start with @. A bank or agency giving out any other ID deserves a second look.
    private func personalLine(in text: NormalizedText, claimed: Organisation?) -> [Evidence] {
        guard let claimed, claimed.linksOnlyToItself || claimed.category == .bank else { return [] }
        return text.matches(of: Self.lineID).map {
            Evidence(.offPlatform, ranges: [text.originalRange(of: $0)], detail: "官方 LINE 帳號的開頭是 @。")
        }
    }

    private static let lineID = try! NSRegularExpression(pattern: "(?:line|賴)(?: ?id[: ]{0,2}| ?: ?)(?!https?|lin\\.ee|line\\.me)[a-z0-9][a-z0-9_.-]{3,}")

    private func senderEvidence(_ sender: String?, claimed: Organisation?) -> [Evidence] {
        guard let sender = sender?.filter({ $0.isNumber || $0 == "+" }), !sender.isEmpty else { return [] }
        let isForeign = sender.hasPrefix("+") && !sender.hasPrefix("+886")
        let isFakeGovernment = claimed?.category == .government && sender != "111"
        return (isForeign ? [Evidence(.foreignNumber)] : []) + (isFakeGovernment ? [Evidence(.notFrom111)] : [])
    }

    /// Several links or phrases can raise the same sign. Counting each once keeps long messages from scoring higher.
    private func merge(_ evidence: [Evidence]) -> [Evidence] {
        Dictionary(grouping: evidence, by: \.sign).values.map { group in
            Evidence(group[0].sign, ranges: group.flatMap(\.ranges), detail: group[0].detail)
        }
        .sorted { ($0.ranges.first?.lowerBound, $0.sign.rawValue) < ($1.ranges.first?.lowerBound, $1.sign.rawValue) }
    }
}

private func < (a: (String.Index?, String), b: (String.Index?, String)) -> Bool {
    switch (a.0, b.0) {
    case let (x?, y?) where x != y: x < y
    case (_?, nil): true
    case (nil, _?): false
    default: a.1 < b.1
    }
}
