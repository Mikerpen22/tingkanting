import AppIntents
import ScamKit

/// A checked message, as the system sees it. Its words are its identity: checking them again gives the same answer,
/// so opening it later needs nothing to be stored.
struct CheckedMessageEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "檢查結果"
    static let defaultQuery = CheckedMessageQuery()

    let message: CheckedMessage

    var id: String { message.text }

    var displayRepresentation: DisplayRepresentation {
        let assessment = message.assessment
        return DisplayRepresentation(
            title: "\(assessment.headline)", subtitle: "\(assessment.reasons.first ?? assessment.openQuestion ?? assessment.advice)",
            image: .init(systemName: "hand.raised.fill")
        )
    }
}

struct CheckedMessageQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [CheckedMessageEntity] {
        var found: [CheckedMessageEntity] = []
        for text in identifiers { found.append(CheckedMessageEntity(message: await AppGroup.check(text))) }
        return found
    }
}

struct OpenCheckIntent: OpenIntent {
    static let title: LocalizedStringResource = "打開檢查結果"
    static let isDiscoverable = false

    @Parameter(title: "檢查結果") var target: CheckedMessageEntity

    init() {}
    init(_ message: CheckedMessage) { target = CheckedMessageEntity(message: message) }

    @MainActor func perform() async throws -> some IntentResult {
        Navigator.shared.show(.message(target.id))
        return .result()
    }
}
