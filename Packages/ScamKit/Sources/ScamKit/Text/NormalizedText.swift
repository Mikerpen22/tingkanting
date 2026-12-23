import Foundation

/// Message text with common evasions undone, plus a map back to the original so matches can be highlighted.
///
/// Scam texts split words with symbols or spaces (「飆 股」「加-賴」), mix in simplified characters
/// and use full-width letters to slip past keyword filters.
struct NormalizedText {
    let original: String
    let string: String
    /// Where each UTF-16 unit of `string` came from.
    private let sources: [String.Index]
    private let warnings: [Warning]
    private let quotes: [Quote]

    private struct Warning {
        let range: Range<String.Index>
        /// Talk about scams, rather than 「請勿」, which scammers use too.
        let isScamTalk: Bool
    }

    /// A 「 and the 」 that ends it, if there is one.
    private struct Quote {
        let open: String.Index
        let close: String.Index?
    }

    private init(original: String, string: String, sources: [String.Index], warnings: [Warning], quotes: [Quote]) {
        self.original = original
        self.string = string
        self.sources = sources
        self.warnings = warnings
        self.quotes = quotes
    }

    init(_ original: String) {
        self.original = original
        var characters: [Character] = []
        var sources: [String.Index] = []
        for index in original.indices {
            guard let character = Self.fold(original[index]) else { continue }
            characters.append(character)
            sources.append(index)
        }
        let kept = Self.withoutFillers(characters)
        string = String(kept.map { characters[$0] })
        self.sources = kept.flatMap { index in repeatElement(sources[index], count: characters[index].utf16.count) }
        warnings = Self.warnings(in: string)
        quotes = Self.quotes(in: string)
    }

    func matches(of pattern: NSRegularExpression) -> [Range<String.Index>] {
        pattern.matches(in: string, range: NSRange(string.startIndex..., in: string))
            .compactMap { Range($0.range, in: string) }
    }

    func originalRange(of range: Range<String.Index>) -> Range<String.Index> {
        let lower = range.lowerBound.utf16Offset(in: string), upper = range.upperBound.utf16Offset(in: string)
        guard upper > lower else { return original.startIndex..<original.startIndex }
        return sources[lower]..<original.index(after: sources[upper - 1])
    }

    /// Whether a match is part of advice about scams rather than a request. That's advice, or a scammer's words
    /// in 「quotes」 when the message talks about scams elsewhere. A 「請勿」 elsewhere is enough only for a list, like
    /// 「監管帳戶」、「解除分期」, because a request would quote just one.
    func isWarning(at range: Range<String.Index>, onlyScamTalk: Bool) -> Bool {
        let warnings = onlyScamTalk ? warnings.filter(\.isScamTalk) : warnings
        guard !warnings.contains(where: { $0.range.overlaps(range) }) else { return true }
        guard !warnings.isEmpty, let quote = quote(around: range) else { return false }
        return warnings.contains(where: \.isScamTalk) || isListed(quote)
    }

    /// The same text with talk about scams no longer excusing anything.
    func withoutScamTalk() -> NormalizedText {
        NormalizedText(original: original, string: string, sources: sources, warnings: warnings.filter { !$0.isScamTalk }, quotes: quotes)
    }

    private func quote(around range: Range<String.Index>) -> ClosedRange<String.Index>? {
        guard let quote = quotes.last(where: { $0.open < range.upperBound }), let close = quote.close, range.lowerBound < close else { return nil }
        return quote.open...close
    }

    private func isListed(_ quote: ClosedRange<String.Index>) -> Bool {
        ["、", "或", "和", "及", "與"].contains { joint in
            string[quote.upperBound...].hasPrefix("」\(joint)「") || string[...quote.lowerBound].hasSuffix("」\(joint)「")
        }
    }

    /// Found once per message, like the warnings. Looking back from every match made one long chat take seconds.
    private static func quotes(in string: String) -> [Quote] {
        var close: String.Index?
        return string.indices.reversed().compactMap { index in
            if string[index] == "」" { close = index }
            return string[index] == "「" ? Quote(open: index, close: close) : nil
        }.reversed()
    }

    /// Talk about scams excuses its whole sentence. 「請勿」 excuses only its own clause and any that carry it on,
    /// because scammers write 「請勿聲張，將存款匯入監管帳戶」.
    ///
    /// Found once per message. Checking around every match made long repetitive messages take over a minute.
    private static func warnings(in string: String) -> [Warning] {
        func has(_ pattern: NSRegularExpression, _ part: Substring) -> Bool {
            pattern.firstMatch(in: string, range: NSRange(part.startIndex..<part.endIndex, in: string)) != nil
        }
        return string.split { "。!?;\n".contains($0) }.flatMap { sentence -> [Warning] in
            if has(scamTalk, sentence), !has(demand, sentence) { return [Warning(range: sentence.startIndex..<sentence.endIndex, isScamTalk: true)] }
            var isCarriedOn = false
            return sentence.split(separator: ",").filter { clause in
                isCarriedOn = has(prohibition, clause) && !has(demand, clause) || (isCarriedOn && ["或", "及", "以及", "也", "亦", "更", "以免"].contains(where: clause.hasPrefix))
                return isCarriedOn
            }
            .map { Warning(range: $0.startIndex..<$0.endIndex, isScamTalk: false) }
        }
    }

    private static let prohibition = try! NSRegularExpression(
        pattern: "請勿|切勿|居民勿|勿將|勿提供|勿加|勿以|勿點|絕不|不會(?:要求|請|以|主動|用|傳|打|透過)|無[需須](?:您|你)?(?:再|先)?(?:操作|提供|匯|轉|繳|付|點|登|輸入)|不需要?(?:再|提前|另外)?(?:操作|提供|匯|轉|繳|付|寄)|不應|不要相信|別相信|不要提供|別提供|不要匯|不要點|先別轉|(?<!不)小心|當心"
    )

    /// No warning tells people to hurry and hand something over, so one that does is a scam dressed as a warning.
    private static let demand = try! NSRegularExpression(pattern: "請(?:您|你)?(?:立即|立刻|馬上|儘快|盡快|儘速|盡速)(?:將|把|匯|轉[帳入]|繳[納款]|提供(?:您|你)?的?(?:簡訊|驗證|帳|卡|密|身分))")

    /// 「提醒您」 isn't here, because phishing texts open with it too.
    private static let scamTalk = try! NSRegularExpression(
        pattern: "詐騙(?:頻傳|猖獗|層出不窮)|宣稱|佯稱|謊稱|釣魚簡訊|結果被騙|慎防|謹防|提防|沒有[^,]{0,10}功能|防詐(?!保證|認證|驗證|協議|專員)|反詐騙?(?:提醒|宣導|講座|活動)|識詐|詐騙手法|常見詐騙|(?:就是|都是|是|皆為|均為|都屬|皆屬)詐騙|呼籲|宣導|提醒民眾|警方提醒(?![您你])|165提醒|詐團|警方表示|刑事局表示|假檢警案|仿冒|照做被騙|求職者|若接到|如接到|若收到|如遇|(?:遇到|聽到|提到|有人傳|有人說|對方說)「|凡是|停止聯繫|報導"
        // News says these too, but so do scammers talking to 您 about 您的帳戶.
        + "|^(?!.*(?:請(?:您|你|將|把|先|點)|(?:您|你)的帳戶)).*?(?:防範|警方說|落網|查獲|逮捕|攔阻)"
    )

    private static func fold(_ character: Character) -> Character? {
        guard let scalar = character.unicodeScalars.first(where: { !$0.properties.isDefaultIgnorableCodePoint }) else { return nil }
        if scalar.isASCII, character != "\r\n" { return Character(scalar).lowercased().first }
        // Joiners and accents cling to the letter before them. One hidden in every word would break every rule.
        let character = character.unicodeScalars.count > 1 && character != "\r\n" ? Character(scalar) : character
        if isHan(character) { return simplified[character] ?? character }
        if character.isWhitespace { return character.isNewline ? "\n" : " " }
        // Letters drawn another way, like 𝗟𝗜𝗡𝗘, Ｌ and Ⓛ.
        let plain = String(character).precomposedStringWithCompatibilityMapping
        return (plain.count == 1 ? plain : String(character)).lowercased().first
    }

    /// Where the characters are, without spaces and symbols wedged between two Chinese ones. A single pass, because
    /// looking both ways from every dash made a long row of them take minutes.
    private static func withoutFillers(_ characters: [Character]) -> [Int] {
        var kept: [Int] = [], pending: [Int] = []
        for index in characters.indices {
            if fillers.contains(characters[index]) { pending.append(index); continue }
            let isWedged = kept.last.map { isHan(characters[$0]) } == true && isHan(characters[index])
            kept += isWedged ? [index] : pending + [index]
            pending = []
        }
        return kept + pending
    }

    private static func isHan(_ character: Character) -> Bool {
        character.unicodeScalars.first.map { (0x4E00...0x9FFF).contains($0.value) } ?? false
    }

    private static let fillers: Set<Character> = [" ", ".", "-", "_", "*", "|", "/", "~", "·", "•", "^", "+", "'", "\""]

    /// Every character that only the mainland writes, over the one Taiwan writes. The second list holds those that are also
    /// rare characters here, or that have another spelling.
    private static let simplified: [Character: Character] = {
        let lines = try! String(contentsOf: Resource.url("simplified", "txt"), encoding: .utf8).split(separator: "\n")
        return Dictionary(uniqueKeysWithValues: zip(lines[0], lines[1]))
            .merging(zip("网游确离余异后账赚启么着", "網遊確離餘異後帳賺啟麼著")) { $1 }
    }()
}
