import SwiftUI

/// One bubble for every person who reported a scam that day. Tap anywhere and a ripple runs through them.
struct PeopleField: View {
    let people: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = 0.0
    @State private var ripple = 1.0
    @State private var touch = CGPoint.zero
    @State private var taps = 0

    private static let across = 27
    /// A real day is a few hundred people; capping avoids a giant Metal texture if bad data slips through.
    private static let maxDrawn = 2_000
    fileprivate nonisolated static let headroom = 46.0

    private var drawn: Int { min(max(people, 0), Self.maxDrawn) }

    var body: some View {
        Crowd(people: drawn, across: Self.across, arrived: reduceMotion ? 1 : arrived, ripple: ripple, touch: touch)
            .fill(PalmPose.Dye.calm)
            // Drawn by the GPU. The CPU needed the main thread for most of every frame. The padding is room to fall from.
            .padding(Self.headroom)
            .drawingGroup()
            .padding(-Self.headroom)
            .aspectRatio(Double(Self.across) / Double(max(1, (drawn + Self.across - 1) / Self.across)), contentMode: .fit)
            .contentShape(.rect)
            .onTapGesture { point in
                touch = point
                taps += 1
                guard !reduceMotion else { return }
                ripple = 0
                withAnimation(.easeOut(duration: 0.9)) { ripple = 1 }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: taps)
            .onAppear { withAnimation(.easeOut(duration: 1.3)) { arrived = 1 } }
            .accessibilityHidden(true)
    }
}

/// All the bubbles as one shape, so SwiftUI lays out one view and not hundreds.
private struct Crowd: Shape {
    let people: Int
    let across: Int
    /// 0 is nobody, 1 everybody. They land from the bottom row up, like something filling.
    var arrived: Double
    /// How far the ripple has spread from `touch`. 1 is gone.
    var ripple: Double
    let touch: CGPoint

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(arrived, ripple) }
        set { (arrived, ripple) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let cell = rect.width / Double(across)
        let bubble = PalmShape(open: 0).path(in: CGRect(x: -cell * 0.52, y: -cell * 0.6, width: cell * 1.04, height: cell * 1.04))
        let reach = hypot(rect.width, rect.height)
        var crowd = Path()
        for person in 0..<people {
            let column = person % across, row = person / across
            // A fixed scatter, so they arrive like people rather than rank by rank.
            let turn = (Double(person / across) + Double((person * 7919) % 97) / 97 * 5) / (Double(people / across) + 6)
            let landed = min(1, max(0, (arrived * 1.35 - turn) / 0.35))
            guard landed > 0 else { continue }
            // Rows interlock and nobody stands quite in line, or a crowd looks like a pattern.
            let sway = Double((person * 5381) % 89) / 89 - 0.5, height = Double((person * 3557) % 83) / 83 - 0.5
            var place = CGPoint(
                x: rect.minX + (Double(column) + (row.isMultiple(of: 2) ? 0.3 : 0.7) + sway * 0.24) * cell,
                y: rect.maxY - (Double(row) + 0.5 + height * 0.3) * cell
            )
            place.y -= pow(1 - landed, 2) * PeopleField.headroom
            var size = landed * (0.94 + 0.3 * sway)
            if ripple < 1 {
                let away = CGPoint(x: place.x - touch.x, y: place.y - touch.y)
                let distance = max(1, hypot(away.x, away.y))
                let push = exp(-pow((distance - ripple * reach) / 26, 2)) * (1 - ripple) * 13
                place.x += away.x / distance * push
                place.y += away.y / distance * push
                size += push * 0.045
            }
            crowd.addPath(bubble, transform: CGAffineTransform(translationX: place.x, y: place.y).scaledBy(x: size, y: size))
        }
        return crowd
    }
}
