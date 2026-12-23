import SwiftUI

/// The app's character in the four situations the home screen offers, so each can be told apart without reading.
struct MoodView: View {
    enum Mood { case reading, ringing, doubting, hurt }

    let mood: Mood
    /// Acts out its situation each time this changes.
    let nudge: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var gaze: CGPoint?
    @State private var isBlinking = false

    var body: some View {
        GeometryReader { proxy in
            let unit = min(proxy.size.width / PalmShape.box.width, proxy.size.height / PalmShape.box.height)
            // The bubble leaves room above it for the fingers, which nobody here raises.
            ZStack { character(unit) }
                .offset(y: -17 * unit)
                .frame(width: PalmShape.box.width * unit, height: PalmShape.box.height * unit)
                .modifier(Act(mood: mood, nudge: reduceMotion ? 0 : nudge))
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityHidden(true)
        .onChange(of: nudge) { if mood == .reading { Task { await readAlong() } } }
        .task { await blink() }
    }

    @ViewBuilder private func character(_ unit: Double) -> some View {
        switch mood {
        case .reading:
            PalmShape(open: 0).fill(PalmPose.Dye.calm)
            eyes(CGPoint(x: -4, y: 7), y: 95, unit)
            Lines().stroke(.white, style: StrokeStyle(lineWidth: 8 * unit, lineCap: .round))
        case .ringing:
            ZStack {
                Handset().fill(PalmPose.Dye.calm)
                eyes(CGPoint(x: 2, y: 4), y: 82, unit)
            }
            .rotationEffect(.degrees(-11))
        case .doubting:
            PalmShape(open: 0).fill(PalmPose.Dye.wait).scaleEffect(x: -1)
            eyes(CGPoint(x: -6, y: 2), y: 112, unit, left: 0.62)
            Brows().stroke(PalmEye.ink, style: StrokeStyle(lineWidth: 7 * unit, lineCap: .round))
        case .hurt:
            PalmShape(open: 0).fill(PalmPose.Dye.help)
            eyes(CGPoint(x: 1, y: -5), y: 116, unit)
            Plaster(unit: unit).rotationEffect(.degrees(-32)).position(x: 128 * unit, y: 66 * unit)
        }
    }

    private func eyes(_ rest: CGPoint, y: Double, _ unit: Double, left: Double = 1) -> some View {
        ForEach([72.0, 104], id: \.self) { x in
            PalmEye(gaze: gaze ?? rest, unit: unit, open: isBlinking ? 0.1 : x < 88 ? left : 1).position(x: x * unit, y: y * unit)
        }
    }

    private func readAlong() async {
        guard !reduceMotion else { return }
        for x in [-6.0, 6, -6, 6] {
            withAnimation(.easeInOut(duration: 0.16)) { gaze = CGPoint(x: x, y: 7) }
            try? await Task.sleep(for: .seconds(0.18))
        }
        withAnimation(.snappy) { gaze = nil }
    }

    /// Each keeps its own time, so the four never blink together like a machine.
    private func blink() async {
        guard !reduceMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(.random(in: 6...14)))
            guard !Task.isCancelled, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
            withAnimation(.easeIn(duration: 0.07)) { isBlinking = true }
            try? await Task.sleep(for: .seconds(0.1))
            withAnimation(.easeOut(duration: 0.12)) { isBlinking = false }
        }
    }
}

/// The phone rings, the doubter cocks its head, the hurt one winces.
private struct Act: ViewModifier {
    let mood: MoodView.Mood
    let nudge: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: nudge) { view, amount in
            switch mood {
            case .reading: view.scaleEffect(1 + amount * 0.08, anchor: .bottom)
            case .ringing: view.rotationEffect(.degrees(amount * 13))
            case .doubting: view.rotationEffect(.degrees(amount * 12), anchor: .bottom)
            case .hurt: view.scaleEffect(x: 1 + amount * 0.09, y: 1 - amount * 0.09, anchor: .bottom)
            }
        } keyframes: { _ in
            switch mood {
            case .ringing:
                for turn in [1.0, -1, 1, -1, 0.8, -0.8, 0.4] { CubicKeyframe(turn, duration: 0.07) }
                SpringKeyframe(0, duration: 0.3, spring: .bouncy)
            case .reading, .doubting, .hurt:
                CubicKeyframe(1, duration: 0.14)
                CubicKeyframe(0.8, duration: mood == .doubting ? 0.4 : 0.08)
                SpringKeyframe(0, duration: 0.5, spring: .bouncy(duration: 0.4, extraBounce: 0.2))
            }
        }
    }
}

extension Shape {
    /// Draws in the character's own box, so pieces from different shapes line up.
    fileprivate func inBox(_ rect: CGRect, _ draw: (inout Path) -> Void) -> Path {
        var path = Path()
        draw(&path)
        let scale = rect.width / PalmShape.box.width
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale))
    }
}

/// The words of a message.
private struct Lines: Shape {
    func path(in rect: CGRect) -> Path {
        inBox(rect) {
            $0.move(to: CGPoint(x: 62, y: 128))
            $0.addLine(to: CGPoint(x: 116, y: 128))
            $0.move(to: CGPoint(x: 62, y: 146))
            $0.addLine(to: CGPoint(x: 94, y: 146))
        }
    }
}

/// One brow up, one down.
private struct Brows: Shape {
    func path(in rect: CGRect) -> Path {
        inBox(rect) {
            $0.move(to: CGPoint(x: 58, y: 92))
            $0.addLine(to: CGPoint(x: 82, y: 97))
            $0.move(to: CGPoint(x: 93, y: 82))
            $0.addQuadCurve(to: CGPoint(x: 121, y: 80), control: CGPoint(x: 108, y: 68))
        }
    }
}

/// An old telephone's receiver, which people of every age read as a call.
private struct Handset: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        return inBox(rect) {
            $0.move(to: point(0, 122))
            $0.addCurve(to: point(88, 54), control1: point(0, 84), control2: point(36, 54))
            $0.addCurve(to: point(176, 122), control1: point(140, 54), control2: point(176, 84))
            $0.addCurve(to: point(148, 154), control1: point(176, 147), control2: point(169, 154))
            $0.addCurve(to: point(119, 128), control1: point(126, 154), control2: point(120, 147))
            $0.addCurve(to: point(88, 110), control1: point(118, 113), control2: point(108, 110))
            $0.addCurve(to: point(57, 128), control1: point(68, 110), control2: point(58, 113))
            $0.addCurve(to: point(28, 154), control1: point(56, 147), control2: point(50, 154))
            $0.addCurve(to: point(0, 122), control1: point(7, 154), control2: point(0, 147))
            $0.closeSubpath()
        }
    }
}

private struct Plaster: View {
    let unit: Double

    var body: some View {
        Capsule()
            .fill(Color(red: 1, green: 0.87, blue: 0.7))
            .frame(width: 62 * unit, height: 25 * unit)
            .overlay {
                HStack(spacing: 5 * unit) { ForEach(0..<2, id: \.self) { _ in Circle().frame(width: 4.5 * unit) } }
                    .foregroundStyle(Color(red: 0.86, green: 0.6, blue: 0.36))
            }
    }
}
