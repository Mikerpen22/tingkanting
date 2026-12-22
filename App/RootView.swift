import SwiftUI

struct RootView: View {
    @Environment(RiskStore.self) private var risk
    @Environment(\.scenePhase) private var scenePhase
    @Bindable private var navigator = Navigator.shared

    var body: some View {
        TabView(selection: $navigator.section) {
            Tab("檢查", systemImage: "hand.raised.fill", value: .check) { HomeView(path: $navigator.checkPath) }
            Tab("風險", systemImage: "chart.bar.fill", value: .risk) { RiskView() }
                .badge(risk.unseenAlerts)
            Tab("親友", systemImage: "person.2.fill", value: .family) { FamilyView() }
            Tab("設定", systemImage: "gearshape.fill", value: .settings) { SettingsView() }
        }
        .chosenPaint()
        .onOpenURL { url in
            guard url.host() == "message" else { return navigator.showRisk() }
            navigator.show(.message())
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return BackgroundRefresh.schedule() }
            async let blocklist: Void = BackgroundRefresh.refreshBlocklist()
            await risk.refreshIfStale()
            await blocklist
        }
    }
}
