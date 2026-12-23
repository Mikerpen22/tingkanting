import ScamKit
import SwiftUI

/// Who to talk to next: the real organisation, or the police when there isn't one to call.
struct VerdictActions: View {
    let assessment: Assessment
    /// What to pass on, with its codes hidden.
    let masked: String?
    /// The share sheet can't be counted on to start a call, so there the number is shown to dial by hand.
    let canCall: Bool

    @Environment(\.openURL) private var openURL

    private var hotline: Organisation {
        if let claimed = assessment.claimed, claimed.phoneURL != nil { return claimed }
        return Directory.shared["165"]!
    }

    var body: some View {
        // Out here, because both layouts below are built each time.
        let words = assessment.shareText(masked: masked)
        // Side by side only when both names fit in full.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                call
                ask(words).frame(maxWidth: 150)
            }
            VStack(spacing: 10) {
                call
                ask(words)
            }
        }
    }

    @ViewBuilder private var call: some View {
        let label = hotline.id == "165" ? "打 165 問" : "打給\(hotline.name)"
        if canCall {
            CallLink(label: label, url: hotline.phoneURL!)
        } else {
            Text(hotline.id == "165" ? label : "\(label)\n\(hotline.phone!)")
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundStyle(Color(.official))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 60)
        }
    }

    /// The person they chose, if there is one. Otherwise anyone, through the share sheet. The button never names them,
    /// so it looks the same to someone with a daughter, a neighbour or nobody saved.
    private func ask(_ words: String) -> some View {
        Group {
            if canCall, let trusted = TrustedPerson.saved, let url = trusted.callURL {
                Menu {
                    Button("打給\(trusted.name)", systemImage: "phone.fill") { openURL(url) }
                    ShareLink(item: words) { Label("傳訊息問", systemImage: "message.fill") }
                } label: { Label("問親友", systemImage: "person.2.fill") }
                    .menuStyle(.button)
            } else {
                ShareLink(item: words) { Label("問親友", systemImage: "person.2.fill") }
            }
        }
        .buttonStyle(.bigSecondary)
        .lineLimit(1)
    }
}

struct CallLink: View {
    let label: String
    let url: URL

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button { openURL(url) } label: {
            Label(label, systemImage: "phone.fill")
        }
        .buttonStyle(.call)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
    }
}

struct ReadAloudButton: View {
    let text: String
    let speaker: Speaker

    var body: some View {
        Button { speaker.toggle(text) } label: {
            // Toolbars drop a Label's title, and the icon alone means nothing to many older people.
            HStack(spacing: 6) {
                Image(systemName: speaker.isSpeaking ? "stop.fill" : "speaker.wave.2.fill").contentTransition(.symbolEffect(.replace))
                Text(speaker.isSpeaking ? "停止" : "唸給我聽").contentTransition(.identity)
            }
            .fontWeight(.medium)
            .padding(.horizontal, 6)
        }
        .tint(Color(.ink))
        .onDisappear { speaker.stop() }
        .onChange(of: text) { speaker.stop() }
    }
}
