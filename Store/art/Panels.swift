import SwiftUI

/// The App Store images, in the order people see them. Each says one thing, and the screen in it is a real one.
enum Panel: String, CaseIterable {
    case ask = "1-ask", message = "2-message", call = "3-call", rescue = "4-rescue", risk = "5-risk", friends = "6-friends", yours = "7-yours"

    var index: Int { Self.allCases.firstIndex(of: self)! }

    var screen: String {
        switch self {
        case .ask: "home"
        case .message: "scam"
        case .call: "call"
        case .rescue: "rescue"
        case .risk: "risk"
        case .friends: "family"
        case .yours: "settings"
        }
    }

    /// From the left edge of the first image to the right edge of the last: edge, middle, join, middle, join and so on.
    static let glow: [Color] = [
        (0.62, 0.84, 1), (0.52, 0.72, 1), (0.8, 0.74, 1), (1, 0.6, 0.6), (1, 0.75, 0.62), (1, 0.82, 0.52), (0.93, 0.93, 0.68),
        (0.55, 0.88, 0.7), (0.6, 0.88, 0.94), (0.58, 0.68, 1), (0.8, 0.75, 1), (1, 0.7, 0.82), (1, 0.8, 0.74),
        (1, 0.87, 0.62), (1, 0.93, 0.76),
    ].map { Color(red: $0.0, green: $0.1, blue: $0.2) }

    private func icon(_ icon: AppIcon, _ width: Double) -> some View {
        IconArt(icon: icon).frame(width: width).clipShape(.rect(cornerRadius: width * 0.25, style: .continuous))
    }

    @MainActor @ViewBuilder var body: some View {
        switch self {
        case .ask:
            Poster(self, "這是詐騙嗎？\n停下來看看") {
                PalmPortrait(pose: .greeting).frame(width: 208).rotationEffect(.degrees(-7), anchor: .bottom).lifted().over(242, 104)
            }
        case .message:
            Poster(self, "簡訊怪怪的？\n貼上來") {
                Cutout(screen: "scam", area: CGRect(x: 25, y: 446.5, width: 390, height: 91), radius: 25, scale: 1).rotationEffect(.degrees(-2.5)).over(220, 492)
            }
        case .call:
            Poster(self, "他說什麼，\n就點什麼") {
                MoodView(mood: .ringing, nudge: 0).frame(width: 130, height: 136).rotationEffect(.degrees(12)).lifted().over(424, -25)
                Cutout(screen: "call", area: CGRect(x: 295, y: 347, width: 120, height: 103), radius: 27, scale: 1.14).rotationEffect(.degrees(5)).over(374, 422)
            }
        case .rescue:
            Poster(self, "被騙了，\n一步一步來") {
                MoodView(mood: .hurt, nudge: 0).frame(width: 178, height: 186).lifted().over(214, 148)
                Cutout(screen: "rescue", area: CGRect(x: 24, y: 440, width: 392, height: 60), radius: 30, scale: 0.95).over(220, 470)
            }
        case .risk:
            Poster(self, "騙子最近\n怎麼騙？") {
                Cutout(screen: "risk", area: CGRect(x: 24, y: 636, width: 313, height: 117), radius: 25, scale: 1.08).rotationEffect(.degrees(2)).over(214, 724)
            }
        case .friends:
            Poster(self, "不確定，\n先問親友") {
                PalmPortrait(open: 0, gaze: CGPoint(x: 6, y: 2), fill: PalmPose.Dye.calm).frame(width: 178).lifted().over(142, 126)
                PalmPortrait(open: 0, gaze: CGPoint(x: 6, y: -2), fill: PalmPose.Dye.help).scaleEffect(x: -1).frame(width: 132).lifted().over(326, 154)
            }
        case .yours:
            Poster(self, "換個顏色，\n換個圖示") {
                icon(.bear, 136).rotationEffect(.degrees(7)).lifted().over(374, 582)
                icon(.grandma, 150).rotationEffect(.degrees(-5)).lifted().over(219, 742)
            }
        }
    }
}
