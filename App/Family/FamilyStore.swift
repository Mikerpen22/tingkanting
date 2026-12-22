import Foundation
import Observation

@Observable @MainActor
final class FamilyStore {
    private static let passphraseKey = "passphrase"

    var trusted: TrustedPerson? = .saved {
        didSet { AppGroup.save(trusted, as: TrustedPerson.key) }
    }
    /// A word only the family knows, to unmask someone pretending to be one of them.
    var passphrase: String = AppGroup.load(passphraseKey, as: String.self) ?? "" {
        didSet { AppGroup.save(passphrase, as: Self.passphraseKey) }
    }
}
