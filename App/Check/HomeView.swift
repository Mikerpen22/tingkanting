import ScamKit
import SwiftUI

struct HomeView: View {
    @Binding var path: [CheckRoute]

    @Environment(RescueStore.self) private var rescue
    /// The tile under the finger. The hand glances at it.
    @State private var watched: Choice?
    /// Each character acts once when it arrives, and again when it's touched.
    @State private var nudges: [Choice: Int] = [:]

    private enum Choice: Int, CaseIterable { case message, call, odd, hurt }

    private var unfinished: RescueStore.Progress? { rescue.unfinished.first }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 24) {
                    PalmHeader(pose: watched.map(glance) ?? .greeting, title: "怎麼了？", height: 168)
                    VStack(spacing: 12) {
                        if let unfinished { resume(unfinished) }
                        TileGrid(columns: 2) { ForEach(Choice.allCases, id: \.self, content: tile) }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
            }
            .paper()
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: CheckRoute.self, destination: destination)
        }
        .task {
            for choice in Choice.allCases {
                try? await Task.sleep(for: .seconds(choice == .message ? 0.7 : 0.22))
                nudge(choice)
            }
        }
    }

    private func tile(_ choice: Choice) -> some View {
        NavigationLink(value: route(choice)) {
            Tile(short: title(choice), pictureHeight: 92) { MoodView(mood: mood(choice), nudge: nudges[choice, default: 0]) }
        }
        .buttonStyle(TileButtonStyle { isPressed in
            watched = isPressed ? choice : nil
            if isPressed { nudge(choice) }
        })
        .font(.title3.weight(.semibold))
        .rises(choice.rawValue)
    }

    /// Someone called away halfway through comes back to the exact step.
    private func resume(_ unfinished: RescueStore.Progress) -> some View {
        Button {
            rescue.start(unfinished.loss)
            path.append(.rescue)
        } label: {
            HStack(spacing: 14) {
                Text("繼續處理")
                StepDots(done: unfinished.step, total: unfinished.loss.steps.count, color: .white)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
        .buttonStyle(TileButtonStyle(picked: .help))
        .font(.title3.weight(.semibold))
        .accessibilityLabel("繼續處理，剩 \(unfinished.stepsLeft) 步")
        .rises(0)
    }

    private func nudge(_ choice: Choice) { nudges = nudges.merging([choice: 1], uniquingKeysWith: +) }

    private func glance(_ choice: Choice) -> PalmPose {
        PalmPose.greeting.looking(choice.rawValue.isMultiple(of: 2) ? -5 : 5, choice.rawValue < 2 ? 5 : 8)
    }

    private func title(_ choice: Choice) -> String {
        switch choice {
        case .message: "收到訊息"
        case .call: "接到電話"
        case .odd: "覺得怪怪的"
        case .hurt: "已經被騙了"
        }
    }

    private func mood(_ choice: Choice) -> MoodView.Mood {
        switch choice {
        case .message: .reading
        case .call: .ringing
        case .odd: .doubting
        case .hurt: .hurt
        }
    }

    private func route(_ choice: Choice) -> CheckRoute {
        switch choice {
        case .message: .message()
        case .call: .checklist(.call)
        case .odd: .patterns
        case .hurt: .losses
        }
    }

    @ViewBuilder private func destination(_ route: CheckRoute) -> some View {
        Group {
            switch route {
            case .message(let text, let id): MessageCheckView(text) { path.append(.losses) }.id(id)
            case .checklist(let situation, let heard, let id): ChecklistView(situation: situation, heard: heard) { path.append(.losses) }.id(id)
            case .patterns: PatternsView()
            case .losses: LossesView { path = [.rescue] }
            case .rescue: RescueView { path = [] }
            }
        }
        .toolbarVisibility(.hidden, for: .tabBar)
        .paper()
    }
}
