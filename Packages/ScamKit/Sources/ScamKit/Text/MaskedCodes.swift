import Foundation

extension String {
    /// Hides codes, passwords, seed phrases, ID numbers and card or account numbers before a message is passed on.
    /// Links, amounts, dates, phone numbers and order numbers stay readable, because the family member needs them to judge it.
    public var maskingCodes: String {
        let withoutSeeds = replacing(Self.seedPhrase) { match in
            "\(match.output.label)\(String(repeating: "•", count: match.output.words.count))"
        }
        let withoutPasswords = withoutSeeds.replacing(Self.passwordValue) { match in
            let value = String(match.output.value)
            let word = value.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? value
            let after = withoutSeeds[match.range.upperBound...].prefix(3)
            let isLink = word.hasPrefix("http") || word.contains(Self.domain)
            let isAmount = after.contains(Self.amountUnit) || word.contains(/^(?:[$＄幣]|(?i:twd))/)
            let isPhone = word.count(where: \.isNumber) >= 9 && (word.first == "0" || word.first == "+")
            guard !isLink, !isAmount, !isPhone, word.contains(where: { $0.isLetter || $0.isNumber }) else {
                return String(match.output.0)
            }
            return "\(match.output.label)\(String(repeating: "•", count: match.output.value.count))"
        }
        let mentionsCode = withoutPasswords.contains(Self.codeWord)
        return withoutPasswords.replacing(Self.token) { match in
            // Full-width digits are digits too.
            let word = String(match.output).applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? String(match.output)
            let before = withoutPasswords[..<match.range.lowerBound].suffix(12)
            let after = withoutPasswords[match.range.upperBound...].prefix(3)
            let isSecret = word.isSecret(mentionsCode: mentionsCode, before: before, after: after)
            return isSecret ? String(repeating: "•", count: match.output.count) : String(match.output)
        }
    }

    private func isSecret(mentionsCode: Bool, before: Substring, after: Substring) -> Bool {
        let digits = count(where: \.isNumber), hasLetter = contains(where: \.isLetter)
        let isLink = hasPrefix("http") || contains(Self.domain)
        guard digits > 0, !isLink else { return false }
        // The second digit is 1 or 2 for citizens, and 8 or 9 for residents from abroad.
        if filter({ $0.isLetter || $0.isNumber }).wholeMatch(of: Self.personalID) != nil { return true }
        if before.contains(Self.orderLabel) { return false }
        // More than 10 digits are a card or account number.
        if digits > 10 && first != "+" { return true }
        // Three digits are a secret only right after the name of the code on a card, because 165 and 110 are what to call.
        if digits == 3, count == 3 { return before.contains(Self.cardCodeLabel) }
        let isAmount = after.contains(Self.amountUnit) || before.contains(Self.currency)
        if isAmount { return false }
        // A value directly after a code or account label overrides date and phone shapes (e.g. "驗證碼為 12-05", "帳號 0123456789").
        if count >= 4, before.contains(Self.directCodeLabel) { return true }
        if digits >= 6, before.contains(Self.directAccountLabel) { return true }
        let isDate = wholeMatch(of: Self.date) != nil || (count == 4 && digits == 4 && hasPrefix("20") && after.contains(Self.yearEnding))
        let isPhone = digits >= 9 && (first == "0" || first == "+")
        // Digits around a dot are a date or an amount when not directly labelled as a code.
        return mentionsCode && count >= 4 && !isDate && !isPhone && (hasLetter || !contains("."))
    }

    // Kept, because a pattern written where it's used is built again for every word of a long chat.
    private nonisolated(unsafe) static let domain = /^[^\/]+\.[A-Za-z]{2,}(?:\/|$)/
    private nonisolated(unsafe) static let amountUnit = /^ ?[元塊萬]/
    private nonisolated(unsafe) static let currency = /(?:[$＄幣]|(?i:twd)) ?$/
    private nonisolated(unsafe) static let personalID = /[A-Za-z][1289]\d{8}/
    private nonisolated(unsafe) static let cardCodeLabel = /(?:[三3３]碼|安全碼|(?i:cvv|cvc)2?)[^\d，。,；;！!？?\n]{0,4}$/
    private nonisolated(unsafe) static let date = /(?:(?:20\d\d|1\d\d|\d\d)[-\/])?(?:0?\d|1[0-2])[-\/](?:[0-2]?\d|3[01])/
    private nonisolated(unsafe) static let yearEnding = /^(?: ?年|\/\d)/
    private nonisolated(unsafe) static let seedPhrase =
        /(?<label>(?:復原詞|恢復詞|助記詞|備份詞|(?i:seed\s*phrase|recovery\s*phrase))[：:為是 \t]*)(?<words>(?:\d+[.、)]\s*)?[A-Za-z]{2,}(?:[ \t,，、\n]+(?:\d+[.、)]\s*)?[A-Za-z]{2,}){3,})/
    private nonisolated(unsafe) static let passwordValue =
        /(?<label>(?:密碼|密码|(?i:\bpass(?:word|code)?\b))(?:[是為]\s*|[:：]\s*|\s+)[「『]?)(?<value>[\x21-\x7E]{4,})/
    private nonisolated(unsafe) static let codeWord =
        /(?:驗[證証]|验证|認證|授權|簡訊|確認|确认|動態|交易|登入|安全|核對|檢核|識別|通行|提款|取款|[三3３])[碼码]|密碼|密码|(?i:otp|cvv|cvc|\bpin\b)/
    private nonisolated(unsafe) static let token =
        /(?:https?:\/\/)?[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+(?:\/[\x21-\x7E]*)?|[A-Za-zＡ-Ｚａ-ｚ][ 　\-－]?[1289１２８９](?:[ 　\-－]?\d){8}(?![A-Za-z\d])|\+?\d+(?:[ 　\-－\/／]\d+)*(?![A-Za-z\d])|[A-Za-z\d]+/
    private nonisolated(unsafe) static let orderLabel =
        /(?:(?:訂單|貨號|包裹|案件|運單|託運|追蹤|物流|發票)(?:編號|號碼|號|單號)?|單號)[：:為是 \t]{0,4}$|(?i:\border\s*(?:no\.?|id|#))[：:\s]{0,4}$/
    private nonisolated(unsafe) static let directCodeLabel =
        /(?:(?:驗[證証]|验证|認證|授權|簡訊|確認|确认|動態|交易|登入|安全|核對|檢核|識別|通行|提款|取款)[碼码]|密碼|密码|(?i:otp|cvv|cvc|\bpin\b))[^\d，。,；;！!？?\n]{0,4}$/
    private nonisolated(unsafe) static let directAccountLabel =
        /(?:帳號|账号|帳戶|账户|戶頭|存摺|序號|序号|儲值碼|點數碼|卡號|卡号)[^\d，。,；;！!？?\n]{0,4}$/
}
