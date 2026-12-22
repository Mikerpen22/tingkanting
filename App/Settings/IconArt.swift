import SwiftUI

/// The pictures for the Home Screen. Each is the app's character with one joke, drawn here for both the settings
/// screen and `Scripts/render_icon.swift`, so the choice always looks like what lands on the Home Screen.
struct IconArt: View {
    let icon: AppIcon
    /// 0 is the plain ground, 1 black.
    var night = 0.0

    var body: some View {
        Canvas { context, size in
            var context = context
            context.scaleBy(x: size.width / 1024, y: size.height / 1024)
            context.fill(Path(CGRect(x: 0, y: 0, width: 1024, height: 1024)), with: fall(ground.map { $0.mix(with: .black, by: night) }, from: .zero, to: CGPoint(x: 1024, y: 1024)))
            draw(icon, in: context)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func draw(_ icon: AppIcon, in context: GraphicsContext) {
        switch icon {
        case .palm: palm(context)
        case .tea: tea(context)
        case .bear: bear(context)
        case .pineapple: pineapple(context)
        case .grandma: grandma(context)
        case .slipper: slipper(context)
        }
    }

    // MARK: The six

    private func palm(_ context: GraphicsContext) {
        var context = context
        context.turn(-11, about: CGPoint(x: 518, y: 518))
        let box = CGRect(x: 128, y: 110, width: 780, height: 815)
        context.fill(PalmShape(open: 1).path(in: box), with: .color(.white))
        for x in [68.0, 100] { context.fill(oval(box.minX + x * 4.43, box.minY + 115 * 4.43, 75, 133), with: .color(Self.ink)) }
    }

    /// 珍奶. The eyes are two of its pearls.
    private func tea(_ context: GraphicsContext) {
        var straw = context
        straw.turn(16, about: CGPoint(x: 640, y: 420))
        let tube = Path(roundedRect: CGRect(x: 566, y: -60, width: 172, height: 520), cornerRadius: 20)
        straw.fill(tube, with: fall([rgb(1, 0.97, 0.94), rgb(1, 0.88, 0.86)], from: CGPoint(x: 566, y: 0), to: CGPoint(x: 738, y: 0)))
        pearl(straw, 652, 200, 66)
        pearl(straw, 652, 52, 66)
        context.fill(PalmShape(open: 0).path(in: bubble.offsetBy(dx: 0, dy: 30)), with: fall([rgb(0.95, 0.78, 0.6), rgb(0.76, 0.5, 0.33)], from: CGPoint(x: 300, y: 280), to: CGPoint(x: 700, y: 930)))
        pearl(context, 392, 548, 98)
        pearl(context, 632, 548, 98)
        smile(context, y: 700, width: 128)
    }

    /// 台灣黑熊. The white V on its chest is how you know it.
    private func bear(_ context: GraphicsContext) {
        var context = context
        let body = PalmShape(open: 0).path(in: bubble)
        let coat = fall([rgb(0.27, 0.27, 0.33), rgb(0.07, 0.07, 0.11)], from: CGPoint(x: 300, y: 200), to: CGPoint(x: 700, y: 900))
        for x in [262.0, 762] {
            context.fill(oval(x, 292, 230, 230), with: coat)
            context.fill(oval(x, 300, 116, 116), with: .color(rgb(0.52, 0.42, 0.4)))
        }
        context.fill(body, with: coat)
        eyes(context, y: 418, apart: 116, gaze: CGPoint(x: 0, y: 6))
        context.fill(oval(512, 542, 190, 136), with: .color(rgb(0.93, 0.8, 0.66)))
        context.fill(oval(512, 512, 84, 56), with: .color(Self.ink))
        var chest = Path()
        chest.move(to: CGPoint(x: 300, y: 660))
        chest.addQuadCurve(to: CGPoint(x: 512, y: 786), control: CGPoint(x: 420, y: 700))
        chest.addQuadCurve(to: CGPoint(x: 724, y: 660), control: CGPoint(x: 604, y: 700))
        chest.addQuadCurve(to: CGPoint(x: 512, y: 884), control: CGPoint(x: 650, y: 830))
        chest.addQuadCurve(to: CGPoint(x: 300, y: 660), control: CGPoint(x: 374, y: 830))
        context.clip(to: body)
        context.fill(chest, with: .color(rgb(1, 0.97, 0.9)))
    }

    /// 鳳梨, 旺來. The fingers are its leaves.
    private func pineapple(_ context: GraphicsContext) {
        var context = context
        context.turn(-6, about: CGPoint(x: 512, y: 512))
        let box = CGRect(x: 122, y: 60, width: 780, height: 815)
        var leaves = context
        // The hand's own tail would peek out from behind the fruit's.
        leaves.clip(to: Path(CGRect(x: 0, y: 0, width: 1024, height: 600)))
        leaves.fill(PalmShape(open: 1).path(in: box), with: fall([rgb(0.42, 0.82, 0.42), rgb(0.05, 0.5, 0.3)], from: CGPoint(x: 300, y: 100), to: CGPoint(x: 600, y: 700)))
        let fruit = PalmShape(open: 0).path(in: CGRect(x: 132, y: 168, width: 760, height: 794))
        context.fill(fruit, with: fall([rgb(1, 0.86, 0.32), rgb(0.96, 0.6, 0.06)], from: CGPoint(x: 300, y: 380), to: CGPoint(x: 680, y: 920)))
        var skin = context
        skin.clip(to: fruit)
        var lines = Path()
        for start in stride(from: -600.0, to: 1600, by: 150) {
            lines.move(to: CGPoint(x: start, y: 300))
            lines.addLine(to: CGPoint(x: start + 700, y: 1000))
            lines.move(to: CGPoint(x: start + 700, y: 300))
            lines.addLine(to: CGPoint(x: start, y: 1000))
        }
        skin.stroke(lines, with: .color(rgb(0.86, 0.47, 0.02).opacity(0.5)), lineWidth: 12)
        eyes(context, y: 620, apart: 84, gaze: CGPoint(x: 0, y: -8))
    }

    /// 阿嬤, fresh from the salon.
    private func grandma(_ context: GraphicsContext) {
        let hair = fall([rgb(0.97, 0.96, 1), rgb(0.72, 0.7, 0.86)], from: CGPoint(x: 300, y: 100), to: CGPoint(x: 700, y: 600))
        for curl in [(196, 470, 210), (236, 330, 230), (350, 222, 240), (512, 180, 250), (674, 222, 240), (788, 330, 230), (828, 470, 210), (420, 300, 260), (604, 300, 260)] {
            context.fill(oval(Double(curl.0), Double(curl.1), Double(curl.2), Double(curl.2)), with: hair)
        }
        context.fill(PalmShape(open: 0).path(in: bubble.offsetBy(dx: 0, dy: 26)), with: fall([rgb(1, 0.87, 0.74), rgb(0.95, 0.68, 0.52)], from: CGPoint(x: 300, y: 250), to: CGPoint(x: 700, y: 900)))
        for curl in [(330, 330, 170), (452, 296, 180), (582, 296, 180), (704, 330, 170)] {
            context.fill(oval(Double(curl.0), Double(curl.1), Double(curl.2), Double(curl.2)), with: hair)
        }
        eyes(context, y: 560, apart: 116, gaze: CGPoint(x: 0, y: 6))
        for x in [396.0, 628] { context.stroke(oval(x, 560, 206, 206), with: .color(Self.ink), lineWidth: 22) }
        var bridge = Path()
        bridge.move(to: CGPoint(x: 498, y: 548))
        bridge.addQuadCurve(to: CGPoint(x: 526, y: 548), control: CGPoint(x: 512, y: 534))
        context.stroke(bridge, with: .color(Self.ink), style: StrokeStyle(lineWidth: 22, lineCap: .round))
        for x in [296.0, 728] { context.fill(oval(x, 706, 110, 66), with: .color(rgb(0.98, 0.5, 0.42).opacity(0.55))) }
        smile(context, y: 728, width: 112)
    }

    /// 藍白拖. Tucked in under the strap.
    private func slipper(_ context: GraphicsContext) {
        var context = context
        context.turn(14, about: CGPoint(x: 512, y: 512))
        context.translateBy(x: 46, y: 36)
        context.scaleBy(x: 0.9, y: 0.9)
        // Toe, arch, heel.
        var sole = Path()
        sole.move(to: CGPoint(x: 520, y: 40))
        sole.addCurve(to: CGPoint(x: 800, y: 330), control1: CGPoint(x: 700, y: 40), control2: CGPoint(x: 800, y: 160))
        sole.addCurve(to: CGPoint(x: 716, y: 730), control1: CGPoint(x: 800, y: 500), control2: CGPoint(x: 706, y: 590))
        sole.addCurve(to: CGPoint(x: 500, y: 1000), control1: CGPoint(x: 726, y: 900), control2: CGPoint(x: 640, y: 1000))
        sole.addCurve(to: CGPoint(x: 296, y: 740), control1: CGPoint(x: 360, y: 1000), control2: CGPoint(x: 284, y: 900))
        sole.addCurve(to: CGPoint(x: 236, y: 330), control1: CGPoint(x: 306, y: 600), control2: CGPoint(x: 236, y: 500))
        sole.addCurve(to: CGPoint(x: 520, y: 40), control1: CGPoint(x: 236, y: 160), control2: CGPoint(x: 340, y: 40))
        let blue = fall([rgb(0.3, 0.56, 1), rgb(0.08, 0.27, 0.84)], from: CGPoint(x: 250, y: 300), to: CGPoint(x: 780, y: 800))
        var under = context
        under.translateBy(x: 26, y: 30)
        under.fill(sole, with: .color(rgb(0.07, 0.24, 0.74)))
        context.fill(sole, with: fall([.white, rgb(0.86, 0.91, 1)], from: CGPoint(x: 300, y: 100), to: CGPoint(x: 700, y: 950)))
        for x in [418.0, 622] { context.fill(oval(x, 262, 88, 148), with: .color(Self.ink)) }
        var strap = Path()
        strap.move(to: CGPoint(x: 196, y: 452))
        strap.addQuadCurve(to: CGPoint(x: 838, y: 452), control: CGPoint(x: 517, y: 340))
        strap.addQuadCurve(to: CGPoint(x: 800, y: 660), control: CGPoint(x: 856, y: 570))
        strap.addQuadCurve(to: CGPoint(x: 236, y: 660), control: CGPoint(x: 517, y: 560))
        strap.addQuadCurve(to: CGPoint(x: 196, y: 452), control: CGPoint(x: 182, y: 570))
        context.fill(strap, with: blue)
        for y in [506.0, 576] {
            var ridge = Path()
            ridge.move(to: CGPoint(x: 250, y: y))
            ridge.addQuadCurve(to: CGPoint(x: 786, y: y), control: CGPoint(x: 517, y: y - 102))
            context.stroke(ridge, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 22, lineCap: .round))
        }
    }

    // MARK: Pieces

    private var ground: [Color] {
        switch icon {
        case .palm: [rgb(0.32, 0.53, 1), rgb(0.08, 0.21, 0.81)]
        case .tea: [rgb(1, 0.72, 0.78), rgb(0.96, 0.42, 0.56)]
        case .bear: [rgb(1, 0.87, 0.35), rgb(0.98, 0.65, 0.08)]
        case .pineapple: [rgb(0.63, 0.5, 1), rgb(0.36, 0.2, 0.84)]
        case .grandma: [rgb(0.35, 0.83, 0.82), rgb(0.03, 0.52, 0.6)]
        case .slipper: [rgb(1, 0.62, 0.4), rgb(0.95, 0.32, 0.2)]
        }
    }

    private static let ink = Color(red: 0.07, green: 0.09, blue: 0.17)

    /// The bubble's own shape sits low in its box, so the box rides high.
    private var bubble: CGRect { CGRect(x: 92, y: 10, width: 860, height: 899) }

    private func eyes(_ context: GraphicsContext, y: Double, apart: Double, gaze: CGPoint) {
        for x in [512 - apart, 512 + apart] {
            context.fill(oval(x, y, 128, 170), with: .color(.white))
            context.fill(oval(x + gaze.x, y + gaze.y, 68, 114), with: .color(Self.ink))
        }
    }

    private func smile(_ context: GraphicsContext, y: Double, width: Double) {
        var path = Path()
        path.move(to: CGPoint(x: 512 - width / 2, y: y))
        path.addQuadCurve(to: CGPoint(x: 512 + width / 2, y: y), control: CGPoint(x: 512, y: y + width / 2))
        context.stroke(path, with: .color(Self.ink), style: StrokeStyle(lineWidth: 22, lineCap: .round))
    }

    private func pearl(_ context: GraphicsContext, _ x: Double, _ y: Double, _ radius: Double) {
        context.fill(oval(x, y, radius * 2, radius * 2), with: fall([rgb(0.42, 0.25, 0.18), rgb(0.13, 0.06, 0.05)], from: CGPoint(x: x - radius, y: y - radius), to: CGPoint(x: x + radius * 0.6, y: y + radius)))
        context.fill(oval(x - radius * 0.34, y - radius * 0.38, radius * 0.5, radius * 0.5), with: .color(.white.opacity(0.92)))
    }

    private func oval(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height))
    }

    private func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color { Color(red: red, green: green, blue: blue) }

    private func fall(_ colors: [Color], from start: CGPoint, to end: CGPoint) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: colors), startPoint: start, endPoint: end)
    }
}

extension GraphicsContext {
    fileprivate mutating func turn(_ degrees: Double, about point: CGPoint) {
        translateBy(x: point.x, y: point.y)
        rotate(by: .degrees(degrees))
        translateBy(x: -point.x, y: -point.y)
    }
}
