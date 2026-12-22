import SwiftUI

/// The wide picture above the product page. The phone crops it differently each way up, so the hand and its
/// nearest friends stay inside Apple's safe area: 1646 × 661 pixels, starting at 1097, 493.
struct Header: View {
    static let size = CGSize(width: 1280, height: 1646 / 3.0)

    var body: some View {
        ZStack {
            Backdrop(colors: [0, 1, 2, 4].map { Panel.glow[$0] })
            friend(.reading, width: 196, tilt: -9).scaleEffect(x: -1).offset(x: -432, y: 52)
            friend(.hurt, width: 166, tilt: -6).offset(x: -208, y: 26)
            PalmPortrait(pose: .greeting.looking(0, 3)).frame(width: 212)
            friend(.doubting, width: 166, tilt: 7).offset(x: 206, y: 26)
            friend(.ringing, width: 206, tilt: -14).scaleEffect(x: -1).offset(x: 432, y: 34)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    private func friend(_ mood: MoodView.Mood, width: Double, tilt: Double) -> some View {
        MoodView(mood: mood, nudge: 0).frame(width: width, height: width * PalmShape.box.height / PalmShape.box.width).rotationEffect(.degrees(tilt))
    }
}
