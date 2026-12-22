import SwiftUI

/// The calm colour the app wears, which the person can change. Red, amber and green aren't offered, because they say how
/// bad it is and which numbers are real. Pink and brown aren't either: colour-blind people can take them for those.
/// White words sit on these colours in a picked tile, so each is at least as dark as the red one.
enum Paint: String, CaseIterable, Sendable {
    case ocean, sky, violet, orchid

    static let key = "paint"

    var colors: [Color] {
        switch self {
        case .ocean: [Color(red: 0.28, green: 0.5, blue: 1), Color(red: 0.09, green: 0.25, blue: 0.84)]
        case .sky: [Color(red: 0.14, green: 0.62, blue: 0.9), Color(red: 0.01, green: 0.4, blue: 0.7)]
        case .violet: [Color(red: 0.64, green: 0.47, blue: 1), Color(red: 0.4, green: 0.21, blue: 0.84)]
        case .orchid: [Color(red: 0.82, green: 0.46, blue: 0.96), Color(red: 0.56, green: 0.17, blue: 0.74)]
        }
    }
}

extension EnvironmentValues {
    @Entry var paint = Paint.ocean
}
