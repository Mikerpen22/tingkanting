import ScamKit
import SwiftUI
import UserNotifications

@main
struct TingKanTingApp: App {
    @State private var risk = RiskStore.shared
    @State private var rescue = RescueStore()
    @State private var family = FamilyStore()

    init() {
        UNUserNotificationCenter.current().delegate = Alerts.shared
        // Read ahead of time. Doing it at the first answer would freeze the hand halfway up.
        Task.detached {
            _ = Directory.shared
            await TrickEntity.index()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(risk)
                .environment(rescue)
                .environment(family)
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.id)) { await BackgroundRefresh.run() }
    }
}
