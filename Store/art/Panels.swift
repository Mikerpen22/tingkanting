import SwiftUI

/// The six App Store images, in the order people see them. Each says one thing, and the screen in it is a real one.
enum Panel: String, CaseIterable {
    case ask = "1-ask", message = "2-message", call = "3-call", rescue = "4-rescue", risk = "5-risk", family = "6-family"

    @MainActor @ViewBuilder var body: some View {
        switch self {
        case .ask: Ask()
        case .message: Message()
        case .call: Call()
        case .rescue: Rescue()
        case .risk: Risk()
        case .family: Family()
        }
    }
}

private struct Ask: View {
    var body: some View {
        Poster("這是詐騙嗎？", size: 66, color: .white, background: PalmPose.Dye.ocean.colors) {
            Hand(color: .white, gaze: CGPoint(x: 1, y: 6)).frame(width: 330).rotationEffect(.degrees(-6)).offset(y: 194)
            Phone(screen: "home", width: 336).offset(y: 470)
        }
    }
}

private struct Message: View {
    var body: some View {
        Poster("簡訊怪怪的？\n貼上來", color: .white, background: PalmPose.Dye.stop.colors) {
            Phone(screen: "scam", width: 372).offset(y: 268)
            Cutout(screen: "scam", area: CGRect(x: 25, y: 446.5, width: 390, height: 91), radius: 25).scaleEffect(1.08).rotationEffect(.degrees(-2.5)).offset(y: 644)
        }
    }
}

private struct Call: View {
    var body: some View {
        Poster("他說什麼，\n就點什麼", color: PalmEye.ink, background: [Color(red: 1, green: 0.99, blue: 0.97), Color(red: 0.86, green: 0.91, blue: 1)]) {
            Phone(screen: "call", width: 350).offset(x: -18, y: 312)
            MoodView(mood: .ringing, nudge: 0).frame(width: 178, height: 186).rotationEffect(.degrees(16)).offset(x: 122, y: 224)
            Cutout(screen: "call", area: CGRect(x: 296.5, y: 346, width: 116, height: 104), radius: 25).scaleEffect(1.3).rotationEffect(.degrees(5)).offset(x: 106, y: 604)
        }
    }
}

private struct Rescue: View {
    var body: some View {
        Poster("被騙了，\n一步一步來", color: .white, background: PalmPose.Dye.help.colors) {
            Phone(screen: "rescue", width: 350).offset(x: 22, y: 292)
            MoodView(mood: .hurt, nudge: 0)
                .frame(width: 236, height: 247)
                .shadow(color: .black.opacity(0.25), radius: 24, y: 12)
                .rotationEffect(.degrees(9))
                .offset(x: -106, y: 690)
        }
    }
}

private struct Risk: View {
    var body: some View {
        Poster("騙子最近\n怎麼騙？", color: .white, background: [Color(red: 0.05, green: 0.06, blue: 0.11), Color(red: 0.06, green: 0.12, blue: 0.36)]) {
            Rain()
            Phone(screen: "risk-dark", width: 350).offset(y: 292)
        }
    }
}

private struct Family: View {
    var body: some View {
        Poster("不確定，\n先問家人", color: PalmEye.ink, background: [Color(red: 1, green: 0.99, blue: 0.97), Color(red: 0.84, green: 0.93, blue: 0.89)]) {
            Bubble(dye: .ocean, gaze: CGPoint(x: 6, y: 3)).frame(width: 232).rotationEffect(.degrees(-5)).offset(x: -88, y: 226)
            Bubble(dye: .help, gaze: CGPoint(x: 6, y: 2)).scaleEffect(x: -1).frame(width: 176).rotationEffect(.degrees(6)).offset(x: 112, y: 276)
            Phone(screen: "family", width: 336).offset(y: 452)
        }
    }
}

/// Bubbles like the ones on the risk screen, one for each person, falling behind the phone.
private struct Rain: View {
    var body: some View {
        Canvas { context, size in
            var random = Steady()
            for row in 0..<18 {
                for column in 0..<9 {
                    let depth = random.next()
                    let width = 14 + depth * 24
                    let x = (Double(column) + 0.15 + random.next() * 0.7) * size.width / 9
                    let y = (Double(row) + random.next()) * size.height / 18
                    let shape = PalmShape(open: 0).path(in: CGRect(x: x - width / 2, y: y, width: width, height: width * 1.05))
                    context.fill(shape, with: .color(Color(red: 0.28, green: 0.5, blue: 1).opacity(0.12 + depth * 0.5)))
                }
            }
        }
        // The words stay easy to read.
        .mask(LinearGradient(stops: [.init(color: .black.opacity(0.25), location: 0.05), .init(color: .black.opacity(0.25), location: 0.24), .init(color: .black, location: 0.36)], startPoint: .top, endPoint: .bottom))
    }
}

/// The same scatter every time, so an image only changes when its design does.
private struct Steady {
    private var state: UInt64 = 165

    mutating func next() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(state >> 40) / Double(1 << 24)
    }
}
