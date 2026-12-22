import SwiftUI

/// Removing a profile a scammer had them install. A profile can redirect what the phone opens, and it stays when the app goes.
/// The steps and labels are Apple's own: https://support.apple.com/zh-tw/guide/personal-safety/ips327569a75/web
struct ProfileDemo: View {
    var body: some View {
        HowTo(
            steps: [
                HowToStep("打開「設定」"),
                HowToStep("點「一般」"),
                HowToStep("點「VPN 與裝置管理」", spoken: "往下滑，點「VPN 與裝置管理」"),
                HowToStep("點不認識的那個"),
                HowToStep("點「刪除描述檔」"),
            ],
            ending: "刪掉了",
            height: 372
        ) { done in
            DrawnPhone {
                ZStack(alignment: .top) {
                    switch done {
                    case 0:
                        DrawnHome { Image(systemName: "gear").frame(width: 56, height: 56).background(.gray.gradient) }.transition(.opacity)
                    case 1:
                        DrawnSettings(title: "設定", above: [[128]]) { Text("一般").spot(1) }
                            .transition(.asymmetric(insertion: .scale(scale: 0.2, anchor: .init(x: 0.62, y: 0.4)).combined(with: .opacity), removal: .move(edge: .leading)))
                    case 2:
                        DrawnSettings(title: "一般", above: [[92], [128, 76, 110]], scroll: 120) { Text("VPN 與裝置管理").spot(2) }.transition(.push(from: .trailing))
                    case 3:
                        DrawnSettings(title: "VPN 與裝置管理", above: [[64]]) { Label("？？？", systemImage: "gear").spot(3) }.transition(.push(from: .trailing))
                    default:
                        DrawnSettings(title: "？？？", above: [[92, 128]]) {
                            Text("刪除描述檔").foregroundStyle(Color(.danger)).opacity(done > 4 ? 0 : 1).frame(maxWidth: .infinity).spot(4)
                        }
                        .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .opacity))
                    }
                }
            }
        }
    }
}

#Preview { ProfileDemo().padding(24).paper() }
