import Foundation
import ScamKit

enum CheckRoute: Hashable {
    /// Each visit is a new check, so the widget never reopens an old result.
    case message(id: UUID = UUID())
    case checklist(Situation)
    case patterns
    case losses
    case rescue
}
