import SwiftUI

/// The app's character. The raised hand is 停, the eyes are 看, the speech bubble is 聽.
/// It moves when something happens and rests in between, apart from a blink now and then.
struct PalmView: View {
    let pose: PalmPose
    /// Nods each time this changes: once per word when reading aloud, once per answer on a list.
    var beat = 0
    /// Hops and grins each time this goes up.
    var cheers = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nil until it's on screen, so it always arrives as a bubble and opens in front of the person.
    @State private var shown: PalmPose?
    /// Changes at once. Fading from blue to red passes through purple, which means nothing.
    @State private var dye: PalmPose.Dye?
    @State private var glance: CGPoint?
    @State private var eyes = Eyes.open
    @State private var waves = 0
    @State private var highFives = 0

    private enum Eyes { case open, shut, beaming }

    var body: some View {
        let now = shown ?? (reduceMotion ? pose : PalmPose(open: 0, tilt: 0, gaze: pose.gaze, dye: pose.dye))
        GeometryReader { proxy in
            let unit = min(proxy.size.width / PalmShape.box.width, proxy.size.height / PalmShape.box.height)
            ZStack {
                PalmShape(open: now.open).fill(dye ?? pose.dye)
                ForEach([68.0, 100], id: \.self) { x in
                    eye(gaze: glance ?? now.gaze, unit: unit)
                        .position(x: x * unit, y: (110 + 5 * now.open) * unit)
                }
            }
            .frame(width: PalmShape.box.width * unit, height: PalmShape.box.height * unit)
            .rotationEffect(.degrees(now.tilt), anchor: Self.wrist)
            .modifier(Moves(pose: pose, beat: beat, cheers: cheers, waves: waves, highFives: highFives, isOff: reduceMotion))
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .onTapGesture(perform: highFive)
        .sensoryFeedback(.impact, trigger: highFives)
        .accessibilityHidden(true)
        .onAppear { settle(into: pose) }
        .onChange(of: pose) { _, pose in settle(into: pose) }
        .onChange(of: cheers) { old, new in if new > old { grin() } }
        .task(id: pose) { await live() }
    }

    fileprivate nonisolated static let wrist = UnitPoint(x: 0.4, y: 0.9)

    @ViewBuilder private func eye(gaze: CGPoint, unit: Double) -> some View {
        if eyes == .beaming {
            Smile()
                .stroke(.white, style: StrokeStyle(lineWidth: 6 * unit, lineCap: .round))
                .frame(width: 22 * unit, height: 11 * unit)
        } else {
            PalmEye(gaze: gaze, unit: unit, open: eyes == .shut ? 0.1 : 1)
        }
    }

    private func settle(into pose: PalmPose) {
        dye = pose.dye
        withAnimation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.36)) {
            shown = pose
            glance = nil
        }
        eyes = .open
        if pose.waves { waves += 1 }
    }

    private func highFive() {
        highFives += 1
        grin()
    }

    private func grin() {
        Task {
            // Nobody grins next to a scam.
            eyes = [.calm, .help].contains(pose.dye) ? .beaming : .shut
            try? await Task.sleep(for: .seconds(eyes == .beaming ? 0.8 : 0.12))
            guard pose != .done else { return }
            // Straight to open. A smile fading into eyes leaves a moment with neither.
            eyes = .open
        }
    }

    /// Reads while reading. Otherwise blinks, and now and then looks around.
    private func live() async {
        guard !reduceMotion else { return }
        if pose == .done {
            try? await Task.sleep(for: .seconds(0.25))
            eyes = .beaming
            return
        }
        while !Task.isCancelled {
            if pose == .reading {
                withAnimation(.easeInOut(duration: 0.24)) { glance = CGPoint(x: 5, y: 5) }
                try? await Task.sleep(for: .seconds(0.26))
                withAnimation(.easeOut(duration: 0.1)) { glance = CGPoint(x: -5, y: 5) }
                try? await Task.sleep(for: .seconds(0.12))
                continue
            }
            try? await Task.sleep(for: .seconds(.random(in: 2.4...5.5)))
            guard !Task.isCancelled, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
            withAnimation(.easeIn(duration: 0.07)) { eyes = .shut }
            try? await Task.sleep(for: .seconds(0.1))
            withAnimation(.easeOut(duration: 0.12)) {
                eyes = .open
                glance = glance == nil && Bool.random() ? CGPoint(x: Bool.random() ? -5 : 5, y: 0) : nil
            }
        }
    }
}

/// The quick physical reactions, laid over whichever pose the hand is in.
private struct Moves: ViewModifier {
    let pose: PalmPose
    let beat: Int
    let cheers: Int
    let waves: Int
    let highFives: Int
    let isOff: Bool

    func body(content: Content) -> some View {
        if isOff {
            content
        } else {
            content
                .keyframeAnimator(initialValue: 0.0, trigger: waves) { view, angle in
                    view.rotationEffect(.degrees(angle), anchor: PalmView.wrist)
                } keyframes: { _ in
                    CubicKeyframe(0, duration: 0.28)
                    CubicKeyframe(16, duration: 0.16)
                    CubicKeyframe(-12, duration: 0.2)
                    CubicKeyframe(13, duration: 0.2)
                    CubicKeyframe(-6, duration: 0.18)
                    CubicKeyframe(0, duration: 0.2)
                }
                .keyframeAnimator(initialValue: 1.0, trigger: pose) { view, scale in
                    view.scaleEffect(scale, anchor: .bottom)
                } keyframes: { _ in
                    CubicKeyframe(0.88, duration: 0.07)
                    SpringKeyframe(1, duration: 0.5, spring: .bouncy(duration: 0.38, extraBounce: 0.12))
                }
                .keyframeAnimator(initialValue: 0.0, trigger: beat) { view, squash in
                    view.scaleEffect(x: 1 + squash, y: 1 - squash, anchor: .bottom)
                } keyframes: { _ in
                    CubicKeyframe(0.06, duration: 0.07)
                    CubicKeyframe(-0.03, duration: 0.1)
                    CubicKeyframe(0, duration: 0.1)
                }
                .keyframeAnimator(initialValue: Hop(), trigger: cheers) { view, hop in
                    view.scaleEffect(x: 1 - hop.stretch, y: 1 + hop.stretch, anchor: .bottom).offset(y: hop.height)
                } keyframes: { _ in
                    KeyframeTrack(\.stretch) {
                        CubicKeyframe(-0.14, duration: 0.09)
                        CubicKeyframe(0.1, duration: 0.12)
                        CubicKeyframe(0, duration: 0.14)
                        CubicKeyframe(-0.1, duration: 0.07)
                        SpringKeyframe(0, duration: 0.4, spring: .bouncy)
                    }
                    KeyframeTrack(\.height) {
                        LinearKeyframe(0, duration: 0.09)
                        CubicKeyframe(-26, duration: 0.15)
                        CubicKeyframe(0, duration: 0.15)
                    }
                }
                .keyframeAnimator(initialValue: 0.0, trigger: highFives) { view, push in
                    view.scaleEffect(1 - push).rotationEffect(.degrees(push * -40), anchor: PalmView.wrist)
                } keyframes: { _ in
                    CubicKeyframe(0.16, duration: 0.08)
                    SpringKeyframe(0, duration: 0.6, spring: .bouncy(duration: 0.4, extraBounce: 0.2))
                }
        }
    }
}

private struct Hop {
    var stretch = 0.0
    var height = 0.0
}

/// An eye squeezed up in a grin. Upside down it's asleep.
struct Smile: Shape {
    func path(in rect: CGRect) -> Path {
        Path {
            $0.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            $0.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY - rect.height))
        }
    }
}

#Preview {
    @Previewable @State var pose = PalmPose.greeting
    VStack(spacing: 40) {
        PalmView(pose: pose).frame(width: 200, height: 200)
        Button("聽") { pose = .listening }
        Button("看") { pose = .reading }
        Button("停") { pose = .stop }
        Button("好") { pose = .done }
    }
}
