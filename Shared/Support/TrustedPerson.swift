import Foundation

/// The one person to ask before doing anything.
struct TrustedPerson: Codable, Equatable {
    static let key = "trustedPerson"

    var name: String
    var phone: String

    var callURL: URL? { URL(string: "tel:\(phone.filter { $0.isNumber || $0 == "+" })") }

    static var saved: TrustedPerson? { AppGroup.load(key, as: TrustedPerson.self) }
}
