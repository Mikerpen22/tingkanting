import Foundation

struct Link: Hashable, Sendable {
    let host: String
    /// In the message as it came.
    let range: Range<String.Index>
    /// In the tidied text the rules read.
    let place: Range<String.Index>
    /// Written to be read as another address: 「https://bank.com.tw@evil.com」, or with a Cyrillic а for an a.
    var isDisguised = false
}

/// Decides what a message's links say about its sender.
struct LinkInspector: Sendable {
    let directory: Directory
    let blocklist: Blocklist

    static func links(in text: NormalizedText) -> [Link] {
        // Without https://, 「α.pdf」 is a file.
        let disguised = text.matches(of: Self.disguise).filter { range in
            let raw = text.string[range]
            return raw.contains("://") || isTopLevel(raw.split(separator: ".").last.map(String.init) ?? "", of: String(raw))
        }
        let special = disguised + text.matches(of: Self.chineseAddress)
        let unusual = special.map { range in
            let host = text.string[range].drop { $0 != "/" }.drop { $0 == "/" }
            return Link(host: String(host), range: text.originalRange(of: range), place: range, isDisguised: disguised.contains(range))
        }
        return unusual + text.matches(of: Self.pattern).compactMap { range in
            guard !special.contains(where: range.overlaps) else { return nil }
            let raw = text.string[range]
            let afterScheme = raw.range(of: "://").map { raw[$0.upperBound...] } ?? raw
            let hostPart = afterScheme.prefix { !"/?:#".contains($0) }, host = hostPart.lowercased()
            let topLevel = host.split(separator: ".").last.map(String.init) ?? ""
            let hasScheme = raw.contains("://")
            guard hasScheme || afterScheme.contains("/") || Self.isTopLevel(topLevel, of: host) else { return nil }
            // 「12.24/09:30」 is a date and time. An address made of numbers has four.
            guard topLevel.contains(where: \.isLetter) || host.split(separator: ".").count == 4 else { return nil }
            // Tidying drops a dot hung under a letter, but a browser doesn't, and opens another site than the one we'd read.
            let written = text.original[text.originalRange(of: hostPart.startIndex..<hostPart.endIndex)].unicodeScalars
            let isDisguised = written.contains { $0.properties.generalCategory == .nonspacingMark && !$0.properties.isDefaultIgnorableCodePoint }
            return Link(host: String(host.trimmingPrefix("www.")), range: text.originalRange(of: range), place: range, isDisguised: isDisguised)
        }
    }

    func evidence(for link: Link, claimed: Organisation?) -> Evidence? {
        if link.isDisguised { return Evidence(.impostorLink, ranges: [link.range], detail: "這個網址假裝成別的網站。") }
        // First, so a bad entry in a downloaded list can't flag a bank or the police.
        if isOfficial(link.host) { return nil }
        if blocklist.contains(host: link.host) { return Evidence(.blockedLink, ranges: [link.range]) }
        if !isAccountable(link.host), !isRented(link.host), let imitated = directory.organisations.first(where: { isImitating($0, link.host) }) {
            return Evidence(.impostorLink, ranges: [link.range], detail: "這不是\(imitated.name)的官方網址。")
        }
        if !isAccountable(link.host), link.host.contains(Self.governmentWord), !link.host.contains(Self.foreignGovernment) {
            return Evidence(.impostorLink, ranges: [link.range], detail: "這不是政府的網址。")
        }
        if Self.shorteners.contains(link.host) {
            // It hides where it leads, so unlike a wrong address it can't prove the sender is an impostor.
            return Evidence(claimed?.linksOnlyToItself == true ? .paymentLink : .shortLink, ranges: [link.range], detail: Sign.shortLink.info.truth)
        }
        if let claimed, claimed.linksOnlyToItself, !isAccountable(link.host), !Self.isUnder(link.host, Self.socialSites) {
            return Evidence(.impostorLink, ranges: [link.range], detail: "這不是\(claimed.name)的官方網址。")
        }
        if isUnusual(link.host) { return Evidence(.riskyLink, ranges: [link.range]) }
        return nil
    }

    func isOfficial(_ host: String) -> Bool {
        !isRented(host) && (Self.isUnder(host, Self.governments) || directory.organisations.contains { Self.isUnder(host, $0.domains) })
    }

    /// Under a real company's address, but anyone can get one: a customer's own line, a shop or a blog.
    private func isRented(_ host: String) -> Bool {
        ["hinet.net", "91app.com"].contains { host.hasSuffix("." + $0) } || Self.isUnder(host, ["mypaper.pchome.com.tw", "blog.udn.com"])
    }

    /// `ctbc-verify.top` is an impostor. Nobody knows whether `ctbc.tw` is until the bank says so, and none of the 135,000 sites
    /// on the police list is a company's bare name right under `.tw`. Banks do use those for their short links.
    ///
    /// A token that begins with a dot only counts at the start of a name. 「tcat」 is also in smartcat.com.
    private func isImitating(_ organisation: Organisation, _ host: String) -> Bool {
        organisation.tokens.contains { ("." + host).contains($0) && host != $0.trimmingCharacters(in: ["-", "."]) + ".tw" }
    }

    private static func isUnder(_ host: String, _ domains: some Sequence<String>) -> Bool {
        domains.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// Whether someone answerable runs the site. `.com.tw`, `.org.tw`, `.net.tw` and `.edu.tw` need a registered company, group
    /// or school, and only 238 of the 135,000 domains on the police list have one. News sites get shared with
    /// warnings, and card notices name the shops people pay.
    func isAccountable(_ host: String) -> Bool {
        !isRented(host) && (isOfficial(host) || [".com.tw", ".org.tw", ".net.tw", ".edu.tw"].contains(where: host.hasSuffix)
            || Self.isUnder(host, Self.knownSites))
    }

    private func isUnusual(_ host: String) -> Bool {
        host.hasPrefix("xn--") || host.contains(".xn--") || !host.utf8.allSatisfy { $0 < 128 }
            || host.split(separator: ".").last?.contains(where: \.isLetter) == false
            || Self.riskyTopLevels.contains(host.split(separator: ".").last.map(String.init) ?? "")
    }

    private static let pattern = try! NSRegularExpression(
        // Starting only where a word starts, and capping labels at DNS's 63 and their number, keeps long runs of letters fast.
        pattern: #"(?<![a-z0-9@-])(?<![a-z0-9@-]\.)(?:h[tx]{2}ps?://)?(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.){1,126}(?:xn--[a-z0-9-]{2,59}|[a-z]{2,}|\d{1,3})(?::\d+)?(?:/[a-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]*)?"#
    )

    /// Anyone can see the é in 「café」, so it isn't a disguise.
    private static let disguise = try! NSRegularExpression(
        pattern: #"h[tx]{2}ps?://(?:[a-z0-9._%:+!$&=*~\\-]{1,200};?@[a-z0-9-]+\.[a-z0-9.-]+|[a-z0-9.-]{0,120}[[\p{Cyrillic}\p{Greek}\p{Armenian}\p{Latin}]--[a-zà-ÿ]][^\s/?#]{0,60}|(?:\d{8,10}|0x[0-9a-f]{8}|\[[0-9a-f:.]+\])(?![0-9a-z.]))"#
            // The same letters in an address written without https://.
            + #"|(?<![\p{L}\d.-])[a-z0-9.-]{0,60}[\p{Cyrillic}\p{Greek}\p{Armenian}][a-z0-9.\p{Cyrillic}\p{Greek}\p{Armenian}-]{0,60}\.[a-z]{2,}"#
    )
    /// 「https://台電繳費.台灣」 or 「https://taipower.台灣」. Without the scheme it's only words, and Chinese right after an
    /// ordinary address isn't part of it.
    private static let chineseAddress = try! NSRegularExpression(
        pattern: #"h[tx]{2}ps?://(?:[a-z0-9-]{0,62}\p{Han}|[a-z0-9.-]{1,120}\.(?=[台臺]灣))[^\s/?#,。!;]{0,60}"#
    )

    /// The top-level domains most common on the police blocklist, leaving out .com, .net and .tw.
    private static let riskyTopLevels: Set<String> = [
        "shop", "top", "store", "cc", "site", "xyz", "asia", "icu", "cyou", "online", "link", "beer", "cn", "website",
        "vip", "buzz", "space", "sbs", "monster", "cfd", "bond", "click", "life", "fun", "live", "pro", "club", "win",
        "lol", "help", "ltd", "work", "rest", "bar", "quest", "world", "today", "ink", "mom", "cam", "hair", "skin",
    ]
    private static let knownTopLevels = riskyTopLevels.union(["com", "net", "org", "tw", "io", "me", "co", "app", "dev", "info", "biz", "hk", "ly", "gl", "us", "uk", "jp", "ai", "to", "be", "gd"])
    /// A country's ending, but also what a file, a time or a sentence that forgot its space can end with.
    private static let wordsLikeCountries: Set<String> = ["am", "as", "at", "by", "do", "in", "is", "it", "md", "my", "no", "pm", "ps", "py", "rs", "sh", "so"]
    /// Any country's ending counts, but 「Mr.Li」 is a name.
    private static func isTopLevel(_ ending: String, of host: String) -> Bool {
        knownTopLevels.contains(ending) || ending.hasPrefix("xn--")
            || (ending.count == 2 && host.count >= 6 && !wordsLikeCountries.contains(ending) && Locale.Region(ending.uppercased()).isISORegion)
    }
    /// Only governments can register these.
    private static let governments = ["gov.tw", "gov.taipei", "gov", "gov.uk", "gov.au", "gov.sg", "gov.hk", "gov.vn"]
    /// Scam sites bury it in the name, like 「einvoice-natgova-tw.com」, but Govee makes lamps and a hangover isn't a government.
    nonisolated(unsafe) private static let governmentWord = /gov(?!e[er])/
    nonisolated(unsafe) private static let foreignGovernment = /(?:^|\.)gov\.[a-z]{2}$/
    /// Real agencies have a page on these, so linking there doesn't make someone an impostor. Anyone else can have one too.
    private static let socialSites = ["facebook.com", "instagram.com", "play.google.com"]
    private static let knownSites: Set<String> = [
        "udn.com", "ettoday.net", "cnyes.com", "setn.com", "storm.mg", "mirrormedia.mg", "nownews.com", "yahoo.com", "mygopen.com",
        "youtube.com", "youtu.be", "apple.com", "netflix.com", "spotify.com", "agoda.com", "booking.com", "uber.com",
    ]
    /// They hide where they lead, and a LINE invitation hides who is behind it.
    private static let shorteners: Set<String> = [
        "bit.ly", "reurl.cc", "lihi.cc", "lihi1.com", "lihi2.com", "lihi3.com", "tinyurl.com", "ppt.cc", "pse.is", "goo.su", "is.gd", "t.ly", "cutt.ly", "rb.gy", "shorturl.at", "s.id", "t.co", "goo.gl", "bitly.ws", "rebrand.ly", "maac.io",
        "lin.ee", "line.me",
    ]
}
