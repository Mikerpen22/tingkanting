import AppIntents
import Foundation
import os
import ScamKit

/// A checked message, as the system sees it. Its id is a random token kept only in memory for this session,
/// so the message's words never enter Siri's or the system's records.
struct CheckedMessageEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "檢查結果"
    static let defaultQuery = CheckedMessageQuery()

    let id: String
    let message: CheckedMessage

    init(message: CheckedMessage) {
        self.id = CheckedMessageSession.store(message)
        self.message = message
    }

    fileprivate init(id: String, message: CheckedMessage) {
        self.id = id
        self.message = message
    }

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
        identifiers.compactMap { id in
            CheckedMessageSession.message(for: id).map { CheckedMessageEntity(id: id, message: $0) }
        }
    }
}

struct OpenCheckIntent: OpenIntent {
    static let title: LocalizedStringResource = "打開檢查結果"
    static let isDiscoverable = false

    @Parameter(title: "檢查結果") var target: CheckedMessageEntity

    init() {}
    init(_ message: CheckedMessage) { target = CheckedMessageEntity(message: message) }

    @MainActor func perform() async throws -> some IntentResult {
        Navigator.shared.show(.message(target.message.text))
        return .result()
    }
}

/// Maps opaque session tokens back to checked messages in memory only, so Siri can open them without storing text.
private enum CheckedMessageSession {
    private static let limit = 20
    private static let entries = OSAllocatedUnfairLock(initialState: [(id: String, message: CheckedMessage)]())

    static func store(_ message: CheckedMessage) -> String {
        entries.withLock { list in
            if let index = list.firstIndex(where: { $0.message.text == message.text }) {
                let entry = list.remove(at: index)
                list.append(entry)
                return entry.id
            }
            let id = UUID().uuidString
            list.append((id, message))
            if list.count > limit { list.removeFirst(list.count - limit) }
            return id
        }
    }

    static func message(for id: String) -> CheckedMessage? {
        entries.withLock { list in list.first { $0.id == id }?.message }
    }
}
