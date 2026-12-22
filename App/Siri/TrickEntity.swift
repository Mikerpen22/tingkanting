import AppIntents
import CoreSpotlight
import ScamKit

/// Something scammers say. Searching the phone for 「安全帳戶」 in the middle of a call finds the answer.
struct TrickEntity: IndexedEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "詐騙手法"
    static let defaultQuery = TrickQuery()

    let sign: Sign
    let situation: Situation

    var id: String { sign.rawValue }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(sign.info.heard)", subtitle: "\(sign.info.truth)", image: .init(systemName: sign.picture))
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = defaultAttributeSet
        attributes.contentDescription = sign.info.truth
        attributes.keywords = [sign.short, "詐騙"]
        return attributes
    }

    /// Weak signs are left out. Honest people say those things too.
    static let all = Sign.allCases.filter { $0.strength >= .strong }.compactMap { sign in
        Situation.allCases.first { $0.signs.contains(sign) }.map { TrickEntity(sign: sign, situation: $0) }
    }

    /// At every launch. A new iPhone restores what we remember but not its Spotlight index.
    static func index() async { try? await CSSearchableIndex(name: "tricks").indexAppEntities(all) }
}

struct TrickQuery: EnumerableEntityQuery {
    func allEntities() async throws -> [TrickEntity] { TrickEntity.all }
    func entities(for identifiers: [String]) async throws -> [TrickEntity] { TrickEntity.all.filter { identifiers.contains($0.id) } }
}

struct OpenTrickIntent: OpenIntent {
    static let title: LocalizedStringResource = "打開詐騙手法"

    @Parameter(title: "詐騙手法") var target: TrickEntity

    @MainActor func perform() async throws -> some IntentResult {
        Navigator.shared.show(.checklist(target.situation, heard: target.sign))
        return .result()
    }
}
