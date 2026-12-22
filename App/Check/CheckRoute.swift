import Foundation
import ScamKit

enum CheckRoute: Hashable {
    // Each visit gets its own id. Without one, asking Siri about a second call would reopen the first call's answer.
    /// Text from Siri or a screenshot is checked at once.
    case message(String? = nil, id: UUID = UUID())
    case checklist(Situation, heard: Sign? = nil, id: UUID = UUID())
    case patterns
    case losses
    case rescue
}
