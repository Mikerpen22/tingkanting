import ScamKit
import SwiftUI

enum CheckPhase {
    case asking(String, detail: String? = nil)
    /// Nil while the words are still being found in a picture.
    case looking(at: CheckedMessage?)
    case answered(CheckedMessage)
}

/// Checking one message, from being handed it to answering. The same hand stays on screen throughout:
/// it listens, reads, then goes up.
struct CheckScreen<Input: View>: View {
    let phase: CheckPhase
    var typed = ""
    var showsHand = true
    /// Nil in the share extension, which can't open the rescue steps itself.
    var onAlreadyPaid: (() -> Void)?
    @ViewBuilder let input: Input

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var heard: Set<Sign> = []
    @State private var announced: Verdict?
    @State private var speaker = Speaker()
    @State private var position = ScrollPosition(edge: .top)

    private var message: CheckedMessage? {
        switch phase {
        case .asking: nil
        case .looking(let message): message
        case .answered(let message): message
        }
    }

    private var checked: Assessment? { if case .answered(let message) = phase { message.assessment } else { nil } }

    /// If the text shows nothing, what the sender asks for can still give it away.
    private var assessment: Assessment? {
        guard let checked else { return nil }
        return heard.isEmpty ? checked : Assessment(evidence: checked.evidence + heard.map { Evidence($0) }, claimed: checked.claimed)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                header
                if assessment?.verdict == .scam, !typeSize.isAccessibilitySize { Donts() }
                // Pinned at the bottom, except at accessibility text sizes, where they would cover the message.
                if let assessment, typeSize.isAccessibilitySize { VerdictActions(assessment: assessment, message: message?.text, canCall: onAlreadyPaid != nil) }
                if let message {
                    MessageBubble(message: message.text, evidence: message.assessment.evidence, verdict: assessment?.verdict)
                        .transition(.offset(y: 60).combined(with: .opacity))
                } else {
                    input.transition(.opacity.animation(.easeOut(duration: 0.12)))
                }
                if let assessment { answer(assessment) }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollPosition($position)
        // At large sizes the keyboard would cover the words being typed.
        .onChange(of: typed) { if !typed.isEmpty { position.scrollTo(edge: .bottom) } }
        .scrollDismissesKeyboard(.interactively)
        .paper()
        .animation(.snappy, value: heard)
        .buttonBar {
            if let assessment, !typeSize.isAccessibilitySize {
                VerdictActions(assessment: assessment, message: message?.text, canCall: onAlreadyPaid != nil)
            }
        }
        .toolbar {
            if let assessment {
                ToolbarItem(placement: .primaryAction) { ReadAloudButton(text: assessment.spoken, speaker: speaker) }
            }
        }
        .onChange(of: assessment?.verdict, initial: true) { _, verdict in
            announced = verdict
            if verdict != nil { withAnimation { position.scrollTo(edge: .top) } }
        }
        .onChange(of: said) { if let said { AccessibilityNotification.Announcement(said).post() } }
        .sensoryFeedback(trigger: announced) { _, verdict in
            switch verdict {
            case .scam: .error
            case .suspicious: .warning
            case .nothingFound, nil: nil
            }
        }
    }

    /// One view for every phase. A view per phase would swap the hand instead of moving it.
    private var header: some View {
        PalmHeader(
            pose: assessment?.verdict.pose ?? (isAsking ? .listening : .reading),
            title: assessment?.headline ?? question?.title ?? "我看看",
            detail: assessment.map { typeSize.isAccessibilitySize ? $0.advice : $0.caveat } ?? question?.detail,
            tint: assessment?.verdict.tint ?? Color(.ink),
            isAnswer: assessment.map { $0.verdict != .nothingFound } ?? false,
            beat: speaker.words + heard.count,
            showsHand: showsHand
        )
    }

    private var said: String? {
        if let assessment { return "\(assessment.headline)。\(assessment.advice)" }
        return question.map { "\($0.title)。\($0.detail ?? "")" }
    }
    private var question: (title: String, detail: String?)? { if case .asking(let title, let detail) = phase { (title, detail) } else { nil } }
    private var isAsking: Bool { question != nil }

    @ViewBuilder private func answer(_ assessment: Assessment) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            if !assessment.reasons.isEmpty { Reasons(reasons: assessment.reasons).rises(2) }
            if checked?.verdict == .nothingFound {
                VStack(alignment: .leading, spacing: 12) {
                    Text("他有要這些嗎？").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    TileGrid {
                        ForEach(Situation.commonAsks.indexed, id: \.element) { index, sign in
                            SignTile(sign: sign, isOn: $heard.contains(sign)).rises(index + 1)
                        }
                    }
                }
            }
            if let onAlreadyPaid {
                RescueLink(action: onAlreadyPaid)
            } else if assessment.verdict != .nothingFound {
                Text("已經付錢，或給了資料？\n打開「停看聽」，照著步驟做。").font(.title3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The strongest reason. The rest are there for anyone who wants them.
private struct Reasons: View {
    let reasons: [String]

    @State private var showsAll = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(showsAll ? reasons : Array(reasons.prefix(1)), id: \.self) {
                Text($0).transition(.offset(y: -8).combined(with: .opacity))
            }
            if reasons.count > 1, !showsAll {
                Button { withAnimation(.snappy) { showsAll = true } } label: {
                    Label("還有 \(reasons.count - 1) 個原因", systemImage: "chevron.down").frame(minHeight: 44)
                }
                .foregroundStyle(.tint)
            }
        }
        .font(.title3.weight(.medium))
    }
}

struct RescueLink: View {
    var title = "已經被騙了"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "bandage.fill")
                Text(title)
                Image(systemName: "chevron.right").font(.body.weight(.semibold))
            }
            .font(.title3.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(.rect)
        }
        .foregroundStyle(Color(.official))
    }
}

extension Binding where Value == Set<Sign> {
    fileprivate func contains(_ sign: Sign) -> Binding<Bool> {
        Binding<Bool>(
            get: { wrappedValue.contains(sign) },
            set: { wrappedValue = $0 ? wrappedValue.union([sign]) : wrappedValue.subtracting([sign]) }
        )
    }
}

extension Collection {
    /// Each element with its place in the row, for motion that runs down a list.
    var indexed: [(offset: Int, element: Element)] { Array(enumerated()) }
}
