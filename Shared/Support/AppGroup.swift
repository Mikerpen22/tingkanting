import Foundation

/// Storage the app shares with its extensions and widget.
enum AppGroup {
    static let id = "group.com.mikerpen22.tingkanting"
    // UserDefaults is thread-safe but not marked Sendable.
    nonisolated(unsafe) static let defaults = UserDefaults(suiteName: id)!

    static func load<T: Decodable>(_ key: String, as type: T.Type) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    static func save(_ value: some Encodable, as key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
