import SwiftUI

/// What the hand is doing, which is always about the person's situation and never decoration.
struct PalmPose: Equatable, Sendable {
    /// Red and amber mean stop. Green means calling a real number or fixing the damage. It's never used for a message
    /// the app has checked, because the app can't prove one is safe.
    enum Dye: ShapeStyle {
        /// Whichever colour the person chose for the app.
        case calm
        case stop, wait, quiet, help

        func resolve(in environment: EnvironmentValues) -> LinearGradient { Self.gradient(colors ?? environment.paint.colors) }

        private var colors: [Color]? {
            switch self {
            case .calm: nil
            case .stop: [Color(red: 1, green: 0.38, blue: 0.32), Color(red: 0.84, green: 0.13, blue: 0.15)]
            case .wait: [Color(red: 1, green: 0.74, blue: 0.27), Color(red: 0.93, green: 0.47, blue: 0.04)]
            case .quiet: [Color(red: 0.51, green: 0.53, blue: 0.58), Color(red: 0.32, green: 0.33, blue: 0.38)]
            case .help: [Color(red: 0.16, green: 0.66, blue: 0.46), Color(red: 0, green: 0.44, blue: 0.29)]
            }
        }

        static func gradient(_ colors: [Color]) -> LinearGradient {
            LinearGradient(colors: colors, startPoint: UnitPoint(x: 0.19, y: 0.15), endPoint: UnitPoint(x: 0.63, y: 0.9))
        }
    }

    /// 0 is a listening bubble, 1 a raised hand.
    let open: Double
    let tilt: Double
    /// How far the pupils sit from the middle of the eyes.
    var gaze: CGPoint
    let dye: Dye
    var waves = false

    static let greeting = PalmPose(open: 1, tilt: -11, gaze: CGPoint(x: 1, y: 3), dye: .calm, waves: true)
    static let listening = PalmPose(open: 0, tilt: -6, gaze: CGPoint(x: 1, y: 4), dye: .calm)
    /// The eyes go back and forth along the lines.
    static let reading = PalmPose(open: 0, tilt: -3, gaze: CGPoint(x: -5, y: 5), dye: .calm)
    static let stop = PalmPose(open: 1, tilt: 0, gaze: .zero, dye: .stop)
    static let wait = PalmPose(open: 1, tilt: -9, gaze: CGPoint(x: 2, y: 4), dye: .wait)
    static let unsure = PalmPose(open: 0, tilt: 0, gaze: CGPoint(x: 1, y: 3), dye: .quiet)
    static let helping = PalmPose(open: 0, tilt: -7, gaze: CGPoint(x: 1, y: 4), dye: .help)
    static let done = PalmPose(open: 1, tilt: -11, gaze: .zero, dye: .help, waves: true)

    func looking(_ x: Double, _ y: Double) -> PalmPose {
        var result = self
        result.gaze = CGPoint(x: x, y: y)
        return result
    }
}
