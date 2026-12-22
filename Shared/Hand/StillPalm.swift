import SwiftUI

/// The hand in one colour with its eyes cut out, for the icon and widgets, which can't move.
struct StillPalm: View {
    var body: some View {
        GeometryReader { proxy in
            let unit = min(proxy.size.width / PalmShape.box.width, proxy.size.height / PalmShape.box.height)
            ZStack {
                PalmShape(open: 1)
                ForEach([68.0, 100], id: \.self) { x in
                    Ellipse()
                        .frame(width: 17 * unit, height: 30 * unit)
                        .position(x: x * unit, y: 115 * unit)
                        .blendMode(.destinationOut)
                }
            }
            .frame(width: PalmShape.box.width * unit, height: PalmShape.box.height * unit)
            .compositingGroup()
            .rotationEffect(.degrees(-11))
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(PalmShape.box, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
