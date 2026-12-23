import IdentityLookup
import ScamKit

/// Moves texts from strangers to Junk, but only for a link known to be bad. Hiding an honest message costs more
/// than letting a doubtful one through, because nobody checks Junk.
final class MessageFilterExtension: ILMessageFilterExtension {}

extension MessageFilterExtension: ILMessageFilterQueryHandling {
    func handle(
        _ request: ILMessageFilterQueryRequest,
        context: ILMessageFilterExtensionContext,
        completion: @escaping (ILMessageFilterQueryResponse) -> Void
    ) {
        let response = ILMessageFilterQueryResponse()
        // Most texts have no link, and this runs for each one in very little memory. How a text is worded never hides it.
        if let message = request.messageBody, TextAnalyzer.hasLink(message) {
            response.action = AppGroup.analyzer(wording: nil).assess(message, sender: request.sender).hasBadLink ? .junk : .none
        }
        completion(response)
    }
}
