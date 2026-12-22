import AppIntents

/// 「用停看聽查一下這個網址」 with Siri AI. In a published app it only acts through Apple's own schemas, and this one
/// fits: what the person said goes in, and the app opens on the answer.
@available(iOS 27.0, *)
@AppIntent(schema: .system.searchInApp)
struct SearchIntent: ShowInAppSearchResultsIntent {
    static let searchScopes: [StringSearchScope] = [.general]

    var criteria: StringSearchCriteria

    @MainActor func perform() async throws -> some IntentResult {
        // Siri may pass on 「這個網址」 rather than the address. A clean answer would then be about the wrong words,
        // so the app asks for the message instead.
        let checked = await AppGroup.check(criteria.term)
        Navigator.shared.show(.message(checked.assessment.evidence.isEmpty ? nil : criteria.term))
        return .result()
    }
}

#if canImport(VisualIntelligence)
import VisualIntelligence

/// Circle a message on screen, or point the camera at a letter, and the verdict appears among the results.
struct SeenMessageQuery: IntentValueQuery {
    func values(for input: SemanticContentDescriptor) async throws -> [CheckedMessageEntity] {
        guard let picture = input.pixelBuffer else { return [] }
        let text = try await ScreenshotReader.text(in: picture)
        return text.isEmpty ? [] : [CheckedMessageEntity(message: await AppGroup.check(text))]
    }
}
#endif
