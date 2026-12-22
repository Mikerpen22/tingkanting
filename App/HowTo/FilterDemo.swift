import SwiftUI

/// Turning on the message filter, which iOS only lets the person do themselves.
/// The steps and labels are Apple's own: https://support.apple.com/zh-tw/125068
struct FilterDemo: View {
    var body: some View {
        HowTo(
            steps: [
                HowToStep("打開「訊息」"),
                HowToStep(Text("點右上角的 \(Image(systemName: "line.3.horizontal.decrease"))"), spoken: "點右上角的「過濾條件」", isAtEdge: true),
                HowToStep("點「管理過濾」"),
                HowToStep("點「文字訊息過濾」", spoken: "往下滑，點「文字訊息過濾」"),
                HowToStep("打開「文字訊息過濾」", isAtEdge: true),
                HowToStep("再打開「停看聽」", isAtEdge: true),
            ],
            ending: "好了",
            height: 372
        ) { done in
            DrawnPhone {
                ZStack(alignment: .top) {
                    switch done {
                    case 0:
                        // The one green thing here is Apple's own icon, because that's how people find it.
                        DrawnHome { Image(systemName: "message.fill").frame(width: 56, height: 56).background(.green.gradient) }.transition(.opacity)
                    case 1, 2: MessageList(showsMenu: done == 2).transition(.asymmetric(insertion: .scale(scale: 0.2, anchor: .init(x: 0.62, y: 0.4)).combined(with: .opacity), removal: .move(edge: .leading)))
                    case 3:
                        DrawnSettings(title: "訊息", above: [[92, 128, 76], [110, 84]], scroll: 190) { Text("文字訊息過濾").spot(3) }.transition(.push(from: .trailing))
                    default: FilterSwitches(on: done - 4).transition(.asymmetric(insertion: .move(edge: .trailing), removal: .opacity))
                    }
                }
            }
        }
    }
}

private struct MessageList: View {
    let showsMenu: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("訊息").font(.title.weight(.bold))
                Spacer()
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.title3.weight(.semibold))
                    .frame(width: 48, height: 48)
                    .background(Color(.paper), in: .circle)
                    .spot(1)
            }
            ForEach([120.0, 88, 104, 96], id: \.self) { name in
                HStack(spacing: 14) {
                    Circle().fill(Color(.quiet).opacity(0.22)).frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 9) {
                        Ghost(width: name)
                        Ghost(width: 178, height: 9)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 22)
        .overlay(alignment: .topTrailing) {
            if showsMenu {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach([64.0, 112, 84], id: \.self) { Ghost(width: $0) }
                    Text("管理過濾").font(.title3.weight(.semibold)).spot(2)
                }
                .padding(24)
                .frame(width: 204, alignment: .leading)
                .background(Color(.paper), in: .rect(cornerRadius: 30))
                .shadow(color: .black.opacity(0.14), radius: 24, y: 8)
                .padding(.trailing, 16)
                .transition(.scale(scale: 0.2, anchor: .topTrailing).combined(with: .opacity))
            }
        }
    }
}

private struct FilterSwitches: View {
    /// How many are on, from the top.
    let on: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("文字訊息過濾").font(.title.weight(.bold))
            row(0) { Text("文字訊息過濾") }
            row(1) {
                IconArt(icon: .palm).frame(width: 34).clipShape(.rect(cornerRadius: 9))
                Text("停看聽")
            }
        }
        .padding(.horizontal, 18)
    }

    private func row(_ index: Int, @ViewBuilder label: () -> some View) -> some View {
        HStack(spacing: 12) {
            label()
            Spacer()
            Toggle("", isOn: .constant(on > index)).labelsHidden().spot(index + 4)
        }
        .font(.title3.weight(.semibold))
        .padding(.horizontal, 20)
        .frame(height: 68)
        .background(Color(.paper), in: .rect(cornerRadius: 26))
    }
}

#Preview { FilterDemo().padding(24).paper() }
