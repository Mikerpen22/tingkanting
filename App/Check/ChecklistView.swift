import ScamKit
import SwiftUI

/// Tap what the other person said. The hand answers after every tap, so someone still on the phone
/// can stop as soon as it goes up.
struct ChecklistView: View {
    let situation: Situation
    let onAlreadyPaid: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var heard: [Sign]
    @State private var speaker = Speaker()
    @State private var position = ScrollPosition(edge: .top)

    /// - Parameter heard: What a Spotlight result was about, already tapped.
    init(situation: Situation, heard: Sign? = nil, onAlreadyPaid: @escaping () -> Void) {
        self.situation = situation
        self.onAlreadyPaid = onAlreadyPaid
        _heard = State(initialValue: heard.map { [$0] } ?? [])
    }

    private var assessment: Assessment { Assessment(heard: heard) }

    private var headline: String {
        if heard.isEmpty { return situation == .call ? "他說了什麼？" : "有這樣嗎？" }
        if assessment.verdict == .scam && situation == .call { return "現在就掛斷" }
        return assessment.verdict == .nothingFound ? "還有別的嗎？" : assessment.headline
    }

    /// It keeps listening until something matters. A grey hand here would look like the end of the questions.
    private var pose: PalmPose { assessment.verdict == .nothingFound ? .listening : assessment.verdict.pose }

    var body: some View {
        // The answer stays on screen while people scroll the list, unless text is too large to leave room.
        VStack(spacing: 0) {
            if !typeSize.isAccessibilitySize { answer }
            ScrollView {
                if typeSize.isAccessibilitySize {
                    answer
                    if !heard.isEmpty { actions.padding(.horizontal, 24).padding(.bottom, 16) }
                }
                VStack(spacing: 12) {
                    TileGrid {
                        ForEach(situation.signs.indexed, id: \.element) { index, sign in
                            SignTile(sign: sign, isOn: Binding(
                                get: { heard.contains(sign) },
                                set: { heard = $0 ? heard + [sign] : heard.filter { $0 != sign } }
                            ))
                            .rises(index)
                        }
                    }
                    if assessment.verdict != .nothingFound {
                        // Someone being blackmailed may not have paid yet, and still needs the steps.
                        RescueLink(title: situation == .threat ? "教我怎麼處理" : "已經被騙了", action: onAlreadyPaid).padding(.top, 12)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
            }
            .scrollPosition($position)
        }
        .animation(.snappy, value: heard)
        .onChange(of: assessment.verdict) {
            if typeSize.isAccessibilitySize { withAnimation { position.scrollTo(edge: .top) } }
        }
        .onChange(of: [headline] + reasons) { _, words in AccessibilityNotification.Announcement(words.joined(separator: "。")).post() }
        .buttonBar {
            if !heard.isEmpty && !typeSize.isAccessibilitySize {
                actions
            }
        }
        .toolbar {
            if !heard.isEmpty {
                ToolbarItem(placement: .primaryAction) { ReadAloudButton(text: ([headline] + reasons).joined(separator: "。"), speaker: speaker) }
            }
        }
        .sensoryFeedback(trigger: assessment.verdict) { _, verdict in
            switch verdict {
            case .scam: .error
            case .suspicious: .warning
            case .nothingFound: nil
            }
        }
    }

    private var actions: some View { VerdictActions(assessment: assessment, message: nil, canCall: true) }

    /// Explains the latest tap, because that's the one the person is wondering about.
    private var reasons: [String] { heard.last.map { [$0.info.truth] } ?? [] }

    private var answer: some View {
        PalmHeader(
            pose: pose, title: headline, detail: reasons.first, tint: assessment.verdict.tint,
            isAnswer: assessment.verdict == .scam, beat: heard.count + speaker.words, height: 108
        )
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }
}
