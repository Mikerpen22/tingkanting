import SwiftUI

/// A speech bubble that opens into a raised hand. Only the fingers and thumb move. The palm and its tail stay put,
/// so it reads as one creature changing its mind rather than two pictures swapping.
struct PalmShape: Shape {
    /// 0 is a bubble, 1 a hand. A spring may carry it past 1, which stretches the fingers a little.
    var open: Double

    var animatableData: Double {
        get { open }
        set { open = newValue }
    }

    /// The outline is drawn in this box, then scaled to fit.
    static let box = CGSize(width: 176, height: 184)

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / Self.box.width, rect.height / Self.box.height)
        let origin = CGPoint(x: rect.midX - Self.box.width * scale / 2, y: rect.midY - Self.box.height * scale / 2)
        func place(_ point: CGPoint) -> CGPoint { CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale) }

        var path = Path()
        path.move(to: place(Self.start))
        for (bubble, finger) in zip(Self.bubble, Self.hand) {
            // The middle finger leads and the outer ones follow, all arriving together.
            let progress = open + finger.lead * open * (1 - open)
            path.add(bubble.mixed(with: finger.curve, by: progress), place)
        }
        Self.tail.forEach { path.add($0, place) }
        path.closeSubpath()
        return path
    }

    fileprivate struct Curve {
        let control1, control2, end: CGPoint

        init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ x: Double, _ y: Double) {
            control1 = CGPoint(x: x1, y: y1)
            control2 = CGPoint(x: x2, y: y2)
            end = CGPoint(x: x, y: y)
        }

        func mixed(with other: Curve, by amount: Double) -> Curve {
            func mix(_ a: CGFloat, _ b: CGFloat) -> Double { a + (b - a) * amount }
            return Curve(
                mix(control1.x, other.control1.x), mix(control1.y, other.control1.y),
                mix(control2.x, other.control2.x), mix(control2.y, other.control2.y),
                mix(end.x, other.end.x), mix(end.y, other.end.y)
            )
        }
    }

    private static let start = CGPoint(x: 22, y: 135)

    /// Little finger to thumb: up one side, over the tip, down into the gap. Then down the side to the heel.
    private static let hand: [(lead: Double, curve: Curve)] = [
        (-0.3, Curve(15, 118, 6, 82, 3, 66)),
        (-0.3, Curve(0, 48, 22, 44, 28, 61)),
        (-0.1, Curve(31, 69.5, 34.8, 85.8, 38.5, 85)),
        (0.1, Curve(42.4, 84.1, 36.6, 58, 33, 35)),
        (0.2, Curve(30.2, 16, 57.8, 13, 60, 32)),
        (0.3, Curve(62.6, 54, 62.7, 78.2, 66.5, 78)),
        (0.4, Curve(70.6, 77.8, 70, 48, 70, 23)),
        (0.4, Curve(70, 3.6, 98, 3.6, 98, 23)),
        (0.4, Curve(98, 48, 97.4, 77.9, 101.5, 78)),
        (0.2, Curve(105.5, 78.1, 106.4, 62, 111, 38)),
        (0.1, Curve(114.4, 20.4, 140.4, 24, 137, 42)),
        (-0.1, Curve(132.6, 67, 126.4, 100, 131.5, 100.3)),
        (-0.3, Curve(136, 100.5, 141, 90.6, 147, 85)),
        (-0.3, Curve(161.4, 71.6, 178, 87.4, 168, 105)),
        (0, Curve(157, 124.4, 147, 142, 134, 154)),
        (0, Curve(120, 167, 101, 176, 81, 174)),
    ]

    /// The same number of pieces along an ellipse, so every part of the hand has a place to grow from.
    private static let bubble = arc(from: 157, to: 364, pieces: 14) + arc(from: 364, to: 457, pieces: 2)

    private static let tail = [
        Curve(74.5, 173.4, 71.5, 174.6, 67, 176.4),
        Curve(56, 181, 42, 183.6, 31, 181),
        Curve(27, 180, 27, 178, 30, 175),
        Curve(35.6, 169.8, 38.6, 165, 39.6, 160),
        Curve(40.2, 157, 38.8, 156, 36.4, 154),
        Curve(30, 148.4, 25.4, 143, 22, 135),
    ]

    private static func arc(from start: Double, to end: Double, pieces: Int) -> [Curve] {
        let sweep = (end - start) / Double(pieces) * .pi / 180
        let handle = 4.0 / 3 * tan(sweep / 4)
        func point(_ angle: Double, _ along: Double) -> CGPoint {
            CGPoint(x: 89 + 73 * (cos(angle) - along * sin(angle)), y: 111 + 62.5 * (sin(angle) + along * cos(angle)))
        }
        return (0..<pieces).map { piece in
            let a = start * .pi / 180 + Double(piece) * sweep, b = a + sweep
            let control1 = point(a, handle), control2 = point(b, -handle), end = point(b, 0)
            return Curve(control1.x, control1.y, control2.x, control2.y, end.x, end.y)
        }
    }
}

private extension Path {
    mutating func add(_ curve: PalmShape.Curve, _ place: (CGPoint) -> CGPoint) {
        addCurve(to: place(curve.end), control1: place(curve.control1), control2: place(curve.control2))
    }
}
