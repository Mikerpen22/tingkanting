import Foundation

extension Int {
    /// Money the way people say it: 1.3 億, 206 萬.
    var spokenMoney: String {
        switch self {
        case 100_000_000...: "\((Double(self) / 100_000_000).formatted(.number.precision(.fractionLength(0...1)))) 億"
        case 10_000...: "\((self / 10_000).formatted()) 萬"
        default: formatted()
        }
    }
}

extension Date {
    var spokenDay: String {
        formatted(Date.FormatStyle(locale: Locale(identifier: "zh_TW"), timeZone: TimeZone(identifier: "Asia/Taipei")!).month(.defaultDigits).day())
    }

    /// 12/22 下午1:30
    var spokenMoment: String {
        formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "zh_TW"), timeZone: TimeZone(identifier: "Asia/Taipei")!).month(.defaultDigits).day())
    }

    var spokenMonth: String {
        formatted(Date.FormatStyle(locale: Locale(identifier: "zh_TW"), timeZone: TimeZone(identifier: "Asia/Taipei")!).month(.defaultDigits))
    }
}
