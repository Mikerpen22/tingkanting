import SwiftUI

/// Teaches a few taps by doing them: a drawn screen, the app's own hand pressing each spot, and the words for it.
/// It plays by itself three times. A tap on the picture moves it along, and starts it again.
struct HowTo<Screen: View>: View {
    let steps: [HowToStep]
    /// Said once every step is done.
    let ending: String
    /// What the hand does then. Nil keeps it where it last pressed.
    var endingPose: PalmPose?
    let height: Double
    /// The screen as it looks once this many steps are done.
    @ViewBuilder let screen: (Int) -> Screen

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var done = 0
    @State private var isPressing = false
    @State private var skips = 0
    @State private var cheers = 0

    var body: some View {
        VStack(spacing: 20) {
            screen(done)
                .frame(height: height)
                .frame(maxWidth: .infinity)
                .environment(\.pressedSpot, isPressing ? done : nil)
                // It's a picture, so its words stay the size it was drawn at. The words under it grow.
                .dynamicTypeSize(.large)
                .allowsHitTesting(false)
                .overlayPreferenceValue(SpotKey.self) { spots in
                    GeometryReader { proxy in
                        if let spot = spots[min(done, steps.count - 1)] {
                            PressingHand(
                                spot: proxy[spot],
                                stage: proxy.size,
                                lean: steps[min(done, steps.count - 1)].isAtEdge ? 14 : -30,
                                isPressing: isPressing,
                                resting: done < steps.count ? nil : endingPose,
                                cheers: cheers
                            )
                            // Tapping the hand counts as tapping what it points at.
                            .allowsHitTesting(false)
                        }
                    }
                }
                .contentShape(.rect)
                .onTapGesture(perform: skip)
            // Room for the longest, so what's below stays put while the words swap.
            ZStack {
                ForEach(steps.indices, id: \.self) { steps[$0].words.hidden() }
                (done < steps.count ? steps[done].words : Text(ending)).id(done).transition(.said)
            }
            .font(.title.weight(.semibold))
            .multilineTextAlignment(.center)
            StepDots(done: done, total: steps.count, color: Color(.ink))
        }
        .task(id: skips) { await play() }
        .accessibilityRepresentation {
            VStack { ForEach(steps.indices, id: \.self) { Text("\($0 + 1)，\(steps[$0].spoken)") } }
        }
    }

    /// Three times is enough to learn it. A picture that never stopped would cost battery for as long as it's open.
    private func play() async {
        var rounds = 0
        while rounds < 3 {
            try? await Task.sleep(for: .seconds(done < steps.count ? 1.9 : 3))
            guard !Task.isCancelled else { return }
            if done < steps.count {
                let hold = steps[done].holds ? 0.9 : 0.16
                withAnimation(reduceMotion ? nil : .easeOut(duration: hold)) { isPressing = true }
                try? await Task.sleep(for: .seconds(hold))
                guard !Task.isCancelled else { return }
            }
            advance()
            if done == steps.count { rounds += 1 }
        }
    }

    private func skip() {
        advance()
        skips += 1
    }

    private func advance() {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.16)) {
            isPressing = false
            done = done < steps.count ? done + 1 : 0
        }
        if done == steps.count { cheers += 1 }
    }
}

struct HowToStep {
    let words: Text
    /// For VoiceOver, which can't see the picture.
    let spoken: String
    var holds = false
    /// The hand comes from the right, unless there's no room for it there.
    var isAtEdge = false

    init(_ words: String, spoken: String? = nil, holds: Bool = false, isAtEdge: Bool = false) {
        self.init(Text(words), spoken: spoken ?? words, holds: holds, isAtEdge: isAtEdge)
    }

    init(_ words: Text, spoken: String, holds: Bool = false, isAtEdge: Bool = false) {
        self.words = words
        self.spoken = spoken
        self.holds = holds
        self.isAtEdge = isAtEdge
    }
}

/// The app's hand, small, with a fingertip on the spot. It waits inside the picture for one that's still scrolling into view.
private struct PressingHand: View {
    let spot: CGRect
    let stage: CGSize
    let lean: Double
    let isPressing: Bool
    let resting: PalmPose?
    let cheers: Int

    private static let unit = 0.52

    var body: some View {
        let lean = Angle.degrees(lean)
        // Drawn back along the finger until it presses.
        let reach = isPressing ? 0 : 18.0
        let tip = Self.tip(lean), y = min(spot.midY, stage.height - 88)
        ZStack {
            Circle()
                .fill(.tint.opacity(0.28))
                .frame(width: 60, height: 60)
                .scaleEffect(isPressing ? 1 : 0.3)
                .opacity(isPressing ? 1 : 0)
                .position(x: spot.midX, y: y)
            PalmView(pose: resting ?? PalmPose(open: 1, tilt: lean.degrees, gaze: CGPoint(x: 0, y: -5), dye: .calm), cheers: cheers)
                .frame(width: PalmShape.box.width * Self.unit, height: PalmShape.box.height * Self.unit)
                .position(x: spot.midX - tip.x - sin(lean.radians) * reach, y: y - tip.y + cos(lean.radians) * reach)
        }
    }

    /// The top of the middle finger, measured from the centre of the hand, once it has turned on its wrist.
    private static func tip(_ lean: Angle) -> CGPoint {
        let wrist = CGPoint(x: -17.6, y: 73.6), finger = CGPoint(x: 13.6, y: -157)
        return CGPoint(
            x: (wrist.x + finger.x * cos(lean.radians) - finger.y * sin(lean.radians)) * unit,
            y: (wrist.y + finger.x * sin(lean.radians) + finger.y * cos(lean.radians)) * unit
        )
    }
}

extension View {
    /// Marks where the hand presses for this step. It gives under the finger like the real one.
    func spot(_ step: Int) -> some View { modifier(Spot(step: step)) }
}

private struct Spot: ViewModifier {
    let step: Int

    @Environment(\.pressedSpot) private var pressed

    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed == step ? 0.92 : 1)
            .anchorPreference(key: SpotKey.self, value: .bounds) { [step: $0] }
    }
}

private struct SpotKey: PreferenceKey {
    static let defaultValue: [Int: Anchor<CGRect>] = [:]

    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension EnvironmentValues {
    @Entry fileprivate var pressedSpot: Int?
}
