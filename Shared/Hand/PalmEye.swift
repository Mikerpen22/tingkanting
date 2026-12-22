import SwiftUI

/// The eye every character shares. Sizes are in the character's own units, so it scales with whoever wears it.
struct PalmEye: View {
    let gaze: CGPoint
    let unit: Double
    /// 1 is wide open, 0.1 shut.
    var open = 1.0

    /// Also for words on amber, where white is too faint.
    static let ink = Color(red: 0.07, green: 0.09, blue: 0.17)

    var body: some View {
        Ellipse()
            .fill(.white)
            .overlay { Ellipse().fill(Self.ink).frame(width: 14 * unit, height: 24 * unit).offset(x: gaze.x * unit, y: gaze.y * unit) }
            .clipShape(.ellipse)
            .frame(width: 27 * unit, height: 36 * unit)
            .scaleEffect(y: open)
    }
}
