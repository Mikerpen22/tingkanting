import SwiftUI

/// The character holding still, for places that can't animate: Siri's answers and the App Store images.
struct PalmPortrait<Fill: ShapeStyle>: View {
    let open: Double
    let gaze: CGPoint
    let fill: Fill

    var body: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / PalmShape.box.width
            PalmShape(open: open).fill(fill)
            ForEach([68.0, 100], id: \.self) { x in PalmEye(gaze: gaze, unit: unit).position(x: x * unit, y: (110 + 5 * open) * unit) }
        }
        .aspectRatio(PalmShape.box, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

extension PalmPortrait where Fill == LinearGradient {
    init(pose: PalmPose) { self.init(open: pose.open, gaze: pose.gaze, fill: pose.dye.gradient) }
}
