import ScamKit
import SwiftUI

/// One step at a time, with the hand counting down what's left.
struct RescueView: View {
    let onClose: () -> Void

    @Environment(RescueStore.self) private var rescue
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var isPickingBank = false
    @State private var isSettling = false

    var body: some View {
        if let progress = rescue.progress {
            ScrollView {
                VStack(spacing: 20) {
                    PalmView(pose: progress.isFinished ? .done : .helping, cheers: progress.step)
                        .containerRelativeFrame(.vertical) { available, _ in min(progress.isFinished ? 156 : 124, available * 0.21) }
                    if !progress.isFinished {
                        StepDots(done: progress.step, total: progress.loss.steps.count, color: Color(.official))
                            .accessibilityElement()
                            .accessibilityLabel("還剩 \(progress.stepsLeft) 步")
                    }
                    ZStack { instructions(progress).id(progress.step).transition(.step) }
                    // Pinned below, except at accessibility text sizes, where they would cover the call button.
                    if typeSize.isAccessibilitySize { controls(progress) }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .animation(.spring(duration: 0.42, bounce: 0.22), value: progress)
            .buttonBar { if !typeSize.isAccessibilitySize { controls(progress) } }
            .onChange(of: progress.step) {
                let words = progress.isFinished ? "都做好了" : "還剩 \(progress.stepsLeft) 步。\(step(progress).title)。\(step(progress).detail)"
                AccessibilityNotification.Announcement(words).post()
            }
            // The next step's button lands under the same finger, so a double tap would skip a step.
            .task(id: progress.step) {
                isSettling = true
                try? await Task.sleep(for: .seconds(0.8))
                isSettling = false
            }
            .sensoryFeedback(trigger: progress.step) { old, new in progress.isFinished ? .success : new > old ? .impact : nil }
            .sheet(isPresented: $isPickingBank) { BankPicker(canCall: !progress.loss.needsAnotherPhone) }
        }
    }

    private func instructions(_ progress: RescueStore.Progress) -> some View {
        VStack(spacing: 16) {
            Text(progress.isFinished ? "都做好了" : step(progress).title)
                .font(.largeTitle.scaled(by: 1.1).weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(progress.isFinished ? "之後有人說能幫你追回錢，\n那是第二次詐騙。" : step(progress).detail)
                .font(.title2)
                .lineSpacing(6)
            if !progress.isFinished, let action = step(progress).action {
                RescueActionButton(action: action, needsAnotherPhone: progress.loss.needsAnotherPhone, isPickingBank: $isPickingBank).padding(.top, 12)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private func step(_ progress: RescueStore.Progress) -> RescueStep { progress.loss.steps[progress.step] }

    @ViewBuilder private func controls(_ progress: RescueStore.Progress) -> some View {
        let forward = Button(progress.isFinished ? "回到首頁" : "做好了") {
            guard progress.isFinished else { return rescue.move(by: 1) }
            rescue.close()
            onClose()
        }
        .buttonStyle(.bigConfirm)
        let back = Button("上一步") { rescue.move(by: -1) }.buttonStyle(.bigSecondary)
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    forward
                    if progress.step > 0 { back }
                }
            } else {
                HStack(spacing: 10) {
                    if progress.step > 0 { back.frame(maxWidth: 136).transition(.scale(scale: 0.8, anchor: .leading).combined(with: .opacity)) }
                    forward
                }
            }
        }
        .allowsHitTesting(!isSettling)
    }
}

extension AnyTransition {
    /// A finished step flies up and away. The next one comes in from below.
    fileprivate static var step: AnyTransition {
        .asymmetric(
            insertion: .offset(y: 60).combined(with: .opacity).animation(.spring(duration: 0.42, bounce: 0.3).delay(0.1)),
            removal: .offset(y: -30).combined(with: .opacity).animation(.easeIn(duration: 0.1))
        )
    }
}

private struct RescueActionButton: View {
    let action: RescueStep.Action
    let needsAnotherPhone: Bool
    @Binding var isPickingBank: Bool

    @Environment(\.openURL) private var openURL
    @State private var isShowingHow = false

    var body: some View {
        switch action {
        case .call(let id):
            if let hotline = Directory.shared[id], let phone = hotline.phone, let url = hotline.phoneURL {
                if needsAnotherPhone {
                    Text(phone).font(.system(.largeTitle, weight: .semibold).monospacedDigit().scaled(by: 2))
                } else {
                    CallLink(label: "打 \(phone)", url: url)
                }
            }
        case .dial(let number):
            if let url = URL(string: "tel:\(number.filter(\.isNumber))") { CallLink(label: "打 \(number)", url: url) }
        case .callBank:
            Button("找銀行電話", systemImage: "phone.fill") { isPickingBank = true }.buttonStyle(.call)
        case .findPolice:
            Button("找附近的派出所", systemImage: "map.fill") { openURL(URL(string: "https://maps.apple.com/?q=%E6%B4%BE%E5%87%BA%E6%89%80")!) }
                .buttonStyle(.bigSecondary)
        case .open(let url):
            Button("看 165 的說明", systemImage: "safari.fill") { openURL(url) }.buttonStyle(.bigSecondary)
        case .removeProfile:
            Button("看怎麼刪描述檔", systemImage: "play.fill") { isShowingHow = true }
                .buttonStyle(.bigSecondary)
                .sheet(isPresented: $isShowingHow) {
                    HowToSheet(title: "刪掉描述檔") {
                        ProfileDemo()
                        Text("沒看到描述檔，就不用刪。").font(.title3)
                    }
                }
        }
    }
}
