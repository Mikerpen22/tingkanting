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
        let assessment = request.messageBody.map { AppGroup.analyzer().assess($0, sender: request.sender) }
        response.action = assessment?.hasBadLink == true ? .junk : .none
        completion(response)
    }
}
