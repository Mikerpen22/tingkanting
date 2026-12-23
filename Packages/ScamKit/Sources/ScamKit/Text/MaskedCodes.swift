import Foundation

extension String {
    /// Hides codes, ID numbers and card or account numbers before a message is passed on. Links, amounts and
    /// phone numbers stay readable, because the family member needs them to judge it.
    public var maskingCodes: String {
        let mentionsCode = contains(/驗證碼|验证码|認證碼|授權碼|簡訊碼|動態碼|交易碼|登入碼|安全碼|密碼|密码|[後末]三碼|(?i:otp|cvv|cvc|pin ?碼)/)
        // Shorter ones stay, because 165 and 110 are what the person should call.
        let shortest = contains(/[後末]三碼|安全碼|(?i:cvv|cvc)/) ? 3 : 4
        return replacing(/(?:https?:\/\/)?[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+(?:\/[\x21-\x7E]*)?|\+?[A-Za-z0-9０-９]+(?:[ -][\d０-９]+)*/) { match in
            let word = match.output, digits = word.count(where: \.isNumber), hasLetter = word.contains(where: \.isLetter)
            let isAmount = self[match.range.upperBound...].contains(/^ ?[元塊萬年]/)
            // The second digit is 1 or 2 for citizens, and 8 or 9 for residents from abroad.
            let isIdentity = word.wholeMatch(of: /[A-Za-z][1289]\d{8}/) != nil
            let isAccount = digits > 10 && word.first != "+"
            let isSpelledOut = word.wholeMatch(of: /[\d０-９](?: [\d０-９]){3,7}/) != nil
            // More than 8, only letters mixed with digits: a password, where digits alone are a phone number.
            let isCode = mentionsCode && digits > 0 && !isAmount && !word.contains(".") && word.count >= shortest && (word.count <= 8 || hasLetter || isSpelledOut)
            let isLink = word.contains(".") && hasLetter
            return !isLink && (isIdentity || isAccount || isCode) ? String(repeating: "•", count: word.count) : String(word)
        }
    }
}
