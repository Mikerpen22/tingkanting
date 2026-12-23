import Foundation

extension String {
    /// Hides codes, passwords, ID numbers and card or account numbers before a message is passed on. Links, amounts,
    /// dates and phone numbers stay readable, because the family member needs them to judge it.
    public var maskingCodes: String {
        let mentionsCode = contains(/驗[證証]碼|验证码|認證碼|授權碼|簡訊碼|動態碼|交易碼|登入碼|安全碼|密碼|密码|三碼|(?i:otp|cvv|cvc|\bpin\b)/)
        return replacing(/(?:https?:\/\/)?[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+(?:\/[\x21-\x7E]*)?|\+?\d+(?:[ 　\-－]\d+)*(?![A-Za-z\d])|[A-Za-z\d]+/) { match in
            // Full-width digits are digits too.
            let word = String(match.output).applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? String(match.output)
            let isSecret = word.isSecret(mentionsCode: mentionsCode, before: self[..<match.range.lowerBound].suffix(12), after: self[match.range.upperBound...].prefix(3))
            return isSecret ? String(repeating: "•", count: match.output.count) : String(match.output)
        }
    }

    private func isSecret(mentionsCode: Bool, before: Substring, after: Substring) -> Bool {
        let digits = count(where: \.isNumber), hasLetter = contains(where: \.isLetter)
        let isLink = hasPrefix("http") || contains(/^[^\/]+\.[A-Za-z]{2,}(?:\/|$)/)
        guard digits > 0, !isLink else { return false }
        // The second digit is 1 or 2 for citizens, and 8 or 9 for residents from abroad. More than 10 digits are an account.
        if wholeMatch(of: /[A-Za-z][1289]\d{8}/) != nil || (digits > 10 && first != "+") { return true }
        // Three digits are a secret only right after the name of the code on a card, because 165 and 110 are what to call.
        if wholeMatch(of: /\d{3}/) != nil { return before.contains(/(?:三碼|安全碼|(?i:cvv|cvc)2?)[^\d，。,；;！!？?\n]{0,4}$/) }
        let isAmount = after.contains(/^ ?[元塊萬]/) || before.contains(/(?:[$＄幣]|(?i:twd)) ?$/)
        let isDate = wholeMatch(of: /(?:(?:20)?\d\d-)?(?:0?\d|1[0-2])-(?:[0-2]?\d|3[01])/) != nil || (wholeMatch(of: /20\d\d/) != nil && after.contains(/^(?: ?年|\/\d)/))
        let isPhone = digits >= 9 && (first == "0" || first == "+")
        // Digits around a dot are a date or an amount.
        return mentionsCode && count >= 4 && !isAmount && !isDate && !isPhone && (hasLetter || !contains("."))
    }
}
