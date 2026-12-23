import ScamKit
import SwiftUI

/// Real cases from the police, one at a time, each said by the person it happened to.
struct StoryCards: View {
    let stories: [CaseStory]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(stories) { story in
                    NavigationLink(value: story) {
                        Text(story.title)
                            .font(.title2.weight(.semibold))
                            .lineSpacing(5)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .padding(24)
                            .padding(.bottom, 12)
                            .background(Color(.soft), in: BubbleShape())
                            .contentShape(BubbleShape())
                    }
                    .buttonStyle(PressStyle())
                    .containerRelativeFrame(.horizontal) { width, _ in width * 0.8 }
                    .scrollTransition { [reduceMotion] card, phase in
                        card.scaleEffect(phase.isIdentity || reduceMotion ? 1 : 0.94, anchor: .bottomLeading)
                            .rotationEffect(.degrees(reduceMotion ? 0 : phase.value * 2.5))
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 6)
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 24, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
}

private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.pressed(configuration.isPressed) }
}
