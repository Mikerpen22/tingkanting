import SwiftUI

/// Copying a message, shown where the paste button will be, for as long as there's nothing to paste.
struct CopyDemo: View {
    var body: some View {
        HowTo(
            // 「拷貝」 in Messages, 「複製」 in LINE.
            steps: [HowToStep("按住那則訊息", holds: true), HowToStep("點「拷貝」或「複製」"), HowToStep("回來「停看聽」")],
            ending: "我幫你看",
            endingPose: .reading.looking(-5, -4),
            height: 216
        ) { done in
            ZStack(alignment: .topLeading) {
                if done == 2 {
                    IconArt(icon: .current)
                        .frame(width: 104)
                        .clipShape(IconMask())
                        // On its lower edge, so the hand doesn't cover the picture.
                        .overlay(alignment: .bottom) { Color.clear.frame(width: 1, height: 1).spot(2) }
                        .frame(maxWidth: .infinity)
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("恭喜中獎！快點連結")
                            .font(.title3)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 16)
                            .background(Color(.soft), in: BubbleShape())
                            .spot(done == 3 ? 2 : 0)
                        if done == 1 {
                            VStack(alignment: .leading, spacing: 22) {
                                Label("拷貝", systemImage: "document.on.document").font(.title3.weight(.semibold)).spot(1)
                                ForEach([84.0, 60], id: \.self) { Ghost(width: $0) }
                            }
                            .padding(24)
                            .frame(width: 210, alignment: .leading)
                            .background(Color(.soft), in: .rect(cornerRadius: 28))
                            .transition(.scale(scale: 0.2, anchor: .topLeading).combined(with: .opacity))
                        }
                    }
                    .transition(.offset(x: -40).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

#Preview { CopyDemo().padding(24).paper() }
