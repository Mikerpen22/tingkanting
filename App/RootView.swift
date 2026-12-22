import SwiftUI

struct RootView: View {
    enum Section: Hashable { case check, risk, family }

    @Environment(RiskStore.self) private var risk
    @Environment(\.scenePhase) private var scenePhase
    @State private var section = Section.check
    @State private var checkPath: [CheckRoute] = []

    var body: some View {
        TabView(selection: $section) {
            Tab("檢查", systemImage: "hand.raised.fill", value: .check) { HomeView(path: $checkPath) }
            Tab("風險", systemImage: "chart.bar.fill", value: .risk) { RiskView() }
                .badge(risk.unseenAlerts)
            Tab("家人", systemImage: "person.2.fill", value: .family) { FamilyView() }
        }
        .onOpenURL { url in
            guard url.host() == "message" else { return section = .risk }
            section = .check
            checkPath = [.message()]
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return BackgroundRefresh.schedule() }
            async let blocklist: Void = BackgroundRefresh.refreshBlocklist()
            await risk.refresh()
            await blocklist
        }
    }
}
