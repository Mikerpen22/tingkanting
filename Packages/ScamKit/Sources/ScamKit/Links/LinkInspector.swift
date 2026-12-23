import Foundation

struct Link: Hashable, Sendable {
    let host: String
    let range: Range<String.Index>
    /// Written to be read as another address: 「https://bank.com.tw@evil.com」, or with a Cyrillic а for an a.
    var isDisguised = false
}

/// Decides what a message's links say about its sender.
struct LinkInspector: Sendable {
    let directory: Directory
    let blocklist: Blocklist

    static func links(in text: NormalizedText) -> [Link] {
        let disguised = text.matches(of: Self.disguise), special = disguised + text.matches(of: Self.chineseAddress)
        let unusual = special.map { range in
            let host = text.string[range].drop { $0 != "/" }.drop { $0 == "/" }
            return Link(host: String(host), range: text.originalRange(of: range), isDisguised: disguised.contains(range))
        }
        return unusual + text.matches(of: Self.pattern).compactMap { range in
            guard !special.contains(where: range.overlaps) else { return nil }
            let raw = text.string[range]
            let afterScheme = raw.range(of: "://").map { raw[$0.upperBound...] } ?? raw
            let host = afterScheme.prefix { !"/?:#".contains($0) }.lowercased()
            let topLevel = host.split(separator: ".").last.map(String.init) ?? ""
            let hasScheme = raw.contains("://")
            guard hasScheme || afterScheme.contains("/") || Self.knownTopLevels.contains(topLevel) else { return nil }
            // 「12.24/09:30」 is a date and time. An address made of numbers has four.
            guard topLevel.contains(where: \.isLetter) || host.split(separator: ".").count == 4 else { return nil }
            return Link(host: String(host.trimmingPrefix("www.")), range: text.originalRange(of: range))
        }
    }

    func evidence(for link: Link, claimed: Organisation?) -> Evidence? {
        if link.isDisguised { return Evidence(.impostorLink, ranges: [link.range], detail: "這個網址假裝成別的網站。") }
        // First, so a bad entry in a downloaded list can't flag a bank or the police.
        if isOfficial(link.host) { return nil }
        if blocklist.contains(host: link.host) { return Evidence(.blockedLink, ranges: [link.range]) }
        if !isAccountable(link.host), let imitated = directory.organisations.first(where: { $0.tokens.contains { link.host.contains($0) } }) {
            return Evidence(.impostorLink, ranges: [link.range], detail: "這不是\(imitated.name)的官方網址。")
        }
        if !isAccountable(link.host), link.host.contains("gov") {
            return Evidence(.impostorLink, ranges: [link.range], detail: "這不是政府的網址。")
        }
        if Self.shorteners.contains(link.host) {
            // It hides where it leads, so unlike a wrong address it can't prove the sender is an impostor.
            return Evidence(claimed?.linksOnlyToItself == true ? .paymentLink : .shortLink, ranges: [link.range], detail: Sign.shortLink.info.truth)
        }
        if let claimed, claimed.linksOnlyToItself, !isAccountable(link.host) {
            return Evidence(.impostorLink, ranges: [link.range], detail: "這不是\(claimed.name)的官方網址。")
        }
        if isUnusual(link.host) { return Evidence(.riskyLink, ranges: [link.range]) }
        return nil
    }

    func isOfficial(_ host: String) -> Bool {
        Self.publicSector.contains { host == $0 || host.hasSuffix("." + $0) }
            || directory.organisations.contains { $0.domains.contains { host == $0 || host.hasSuffix("." + $0) } }
    }

    /// Whether someone answerable runs the site. `.com.tw`, `.org.tw` and `.net.tw` need a registered company or
    /// group, and only 238 of the 135,000 domains on the police list have one. News sites get shared with
    /// warnings, and card notices name the shops people pay.
    func isAccountable(_ host: String) -> Bool {
        isOfficial(host) || [".com.tw", ".org.tw", ".net.tw"].contains(where: host.hasSuffix)
            || Self.knownSites.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    private func isUnusual(_ host: String) -> Bool {
        host.hasPrefix("xn--") || host.contains(".xn--") || !host.utf8.allSatisfy { $0 < 128 }
            || host.allSatisfy { $0.isNumber || $0 == "." }
            || Self.riskyTopLevels.contains(host.split(separator: ".").last.map(String.init) ?? "")
    }

    private static let pattern = try! NSRegularExpression(
        // Starting only where a word starts, and capping labels at DNS's 63 and their number, keeps long runs of letters fast.
        pattern: #"(?<![a-z0-9-])(?:h[tx]{2}ps?://)?(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.){1,126}(?:[a-z]{2,}|\d{1,3})(?::\d+)?(?:/[a-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]*)?"#
    )

    /// Anyone can see the é in 「café」, so it isn't a disguise.
    private static let disguise = try! NSRegularExpression(
        pattern: #"h[tx]{2}ps?://(?:[a-z0-9._%:+!$&=*~-]{1,200}@[a-z0-9-]+\.[a-z0-9.-]+|[a-z0-9.-]{0,60}[[\p{Cyrillic}\p{Greek}\p{Latin}]--[a-zà-ÿ]][^\s/?#]{0,60})"#
    )
    /// 「https://台電繳費.台灣」 or 「https://taipower.台灣」. Without the scheme it's only words, and Chinese right after an
    /// ordinary address isn't part of it.
    private static let chineseAddress = try! NSRegularExpression(
        pattern: #"h[tx]{2}ps?://(?:[a-z0-9-]{0,62}\p{Han}|[a-z0-9-]{1,63}\.(?=[台臺]灣))[^\s/?#,。!;]{0,60}"#
    )

    /// The top-level domains most common on the police blocklist, leaving out .com, .net and .tw.
    private static let riskyTopLevels: Set<String> = [
        "shop", "top", "store", "cc", "site", "xyz", "asia", "icu", "cyou", "online", "link", "beer", "cn", "website",
        "vip", "buzz", "space", "sbs", "monster", "cfd", "bond", "click", "life", "fun", "live", "pro", "club", "win",
        "lol", "help", "ltd", "work", "rest", "bar", "quest", "world", "today", "ink", "mom", "cam", "hair", "skin",
    ]
    private static let knownTopLevels = riskyTopLevels.union(["com", "net", "org", "tw", "io", "me", "co", "app", "dev", "info", "biz", "hk", "ly", "gl", "us", "uk", "jp", "ai", "to", "be", "gd"])
    /// Only governments and schools can register these.
    private static let publicSector: Set<String> = ["gov.tw", "edu.tw", "gov.taipei", "gov", "gov.uk", "gov.au", "gov.sg", "gov.hk", "gov.vn"]
    private static let knownSites: Set<String> = [
        "udn.com", "ettoday.net", "cnyes.com", "setn.com", "storm.mg", "mirrormedia.mg", "nownews.com", "yahoo.com", "mygopen.com",
        "youtube.com", "youtu.be", "apple.com", "netflix.com", "spotify.com", "agoda.com", "booking.com", "uber.com",
    ]
    private static let shorteners: Set<String> = [
        "bit.ly", "reurl.cc", "lihi.cc", "lihi1.com", "lihi2.com", "lihi3.com", "tinyurl.com", "ppt.cc", "pse.is", "goo.su", "is.gd", "t.ly", "cutt.ly", "rb.gy", "shorturl.at", "s.id", "t.co", "goo.gl", "bitly.ws", "rebrand.ly", "maac.io",
    ]
}
