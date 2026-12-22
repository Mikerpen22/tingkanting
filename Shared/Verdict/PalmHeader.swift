import SwiftUI

/// The top of a screen: the hand, then what it says.
struct PalmHeader: View {
    let pose: PalmPose
    let title: String
    var detail: String?
    var tint = Color(.ink)
    /// Answers are said louder than questions.
    var isAnswer = false
    var beat = 0
    var cheers = 0
    var height = 124.0
    /// Not while the hand is busy further down.
    var showsHand = true

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 14) {
            if showsHand {
                PalmView(pose: pose, beat: beat, cheers: cheers)
                    .containerRelativeFrame(.vertical) { available, _ in
                        // Large text and short phones (iPhone SE) need the room more than the picture does. The floor keeps it
                        // from shrinking when the keyboard comes up.
                        min(height, typeSize.isAccessibilitySize ? 84 : max(124, available * 0.21))
                    }
                    .transition(.scale(scale: 0.3).combined(with: .opacity))
            }
            VStack(spacing: 8) {
                // Old and new words share a place, so nothing jumps while they swap.
                ZStack {
                    Text(title)
                        .font(.largeTitle.scaled(by: isAnswer ? 1.25 : 1).weight(.semibold))
                        .foregroundStyle(tint)
                        .offset(x: title.hasSuffix("？") ? 7 : 0)
                        .accessibilityAddTraits(.isHeader)
                        .id(title)
                        .transition(.said)
                }
                if let detail {
                    ZStack {
                        Text(detail)
                            .font(.title3.weight(.medium))
                            .offset(x: detail.hasSuffix("。") ? 5 : 0)
                            .id(detail)
                            .transition(.said)
                    }
                }
            }
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}

extension AnyTransition {
    /// The old words are gone before the new ones land.
    static var said: AnyTransition {
        .asymmetric(
            insertion: .scale(scale: 0.8).animation(.spring(duration: 0.36, bounce: 0.42))
                .combined(with: .opacity.animation(.easeOut(duration: 0.08).delay(0.04))),
            removal: .opacity.animation(.easeOut(duration: 0.04))
        )
    }
}

extension View {
    /// Warm paper behind everything. Here too because every screen has it, and pushed screens don't take this from the root:
    /// with Reduce Motion on, everything changes in place.
    func paper() -> some View {
        modifier(StillWhenAsked())
            .foregroundStyle(Color(.ink))
            .background(Color(.paper), ignoresSafeAreaEdges: .all)
            .scrollEdgeEffectStyle(.soft, for: .all)
            .navigationBarTitleDisplayMode(.inline)
    }

    /// Buttons that stay within reach at the bottom. The page fades out behind them.
    func buttonBar(@ViewBuilder _ buttons: () -> some View) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Group(subviews: buttons()) { buttons in
                if !buttons.isEmpty {
                    VStack(spacing: 10) { buttons }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 24)
                        .padding(.top, 20)
                        .padding(.bottom, 8)
                        .background {
                            LinearGradient(stops: [.init(color: Color(.paper).opacity(0), location: 0), .init(color: Color(.paper), location: 0.22)], startPoint: .top, endPoint: .bottom)
                                .ignoresSafeArea()
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    /// Rises into place, one row after another, the first time it's shown. Rows can be tapped the whole time.
    func rises(_ index: Int) -> some View { modifier(Rises(index: index)) }
}

private struct StillWhenAsked: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transaction {
            guard reduceMotion else { return }
            $0.animation = nil
            $0.disablesAnimations = true
        }
    }
}

private struct Rises: ViewModifier {
    let index: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isUp = false

    func body(content: Content) -> some View {
        content
            .opacity(isUp || reduceMotion ? 1 : 0)
            .offset(y: isUp || reduceMotion ? 0 : 26)
            .onAppear {
                withAnimation(.spring(duration: 0.42, bounce: 0.28).delay(0.04 * Double(min(index, 7)))) { isUp = true }
            }
    }
}
