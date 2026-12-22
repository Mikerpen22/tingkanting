import Foundation

extension String {
    /// Hides codes, ID numbers and card or account numbers before a message is passed on. Links, amounts and
    /// phone numbers stay readable, because the family member needs them to judge it.
    public var maskingCodes: String {
        let mentionsCode = contains(/驗證碼|認證碼|授權碼|簡訊碼|密碼|(?i:otp)/)
        return replacing(/(?:https?:\/\/)?[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+(?:\/[\x21-\x7E]*)?|\+?[A-Za-z0-9]+(?:[ -]\d+)*/) { match in
            let word = match.output, digits = word.count(where: \.isNumber)
            let isAmount = self[match.range.upperBound...].contains(/^ ?[元塊萬年]/)
            let isIdentity = word.wholeMatch(of: /[A-Za-z][12]\d{8}/) != nil
            let isAccount = digits > 10 && word.first != "+"
            // Longer than 8, only letters mixed with digits: a password, where digits alone are a phone number.
            let isCode = mentionsCode && digits > 0 && !isAmount && word.count >= 4 && (word.count <= 8 || word.contains(where: \.isLetter))
            let isLink = word.contains(".")
            return !isLink && (isIdentity || isAccount || isCode) ? String(repeating: "•", count: word.count) : String(word)
        }
    }
}
