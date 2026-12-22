import ScamKit
import UIKit
import UserNotifications

/// Tells the person when a company they use has had a breach.
@MainActor
final class Alerts: NSObject, @MainActor UNUserNotificationCenterDelegate {
    static let shared = Alerts()

    func send(_ breach: Breach) async {
        let content = UNMutableNotificationContent()
        content.title = "\(breach.company)出事了"
        content.body = breach.expect + (breach.deniesLeak ? "公司說個資沒有外洩。" : "")
        content.sound = .default
        // Throws only when notifications are off. The tab's badge still shows it.
        try? await UNUserNotificationCenter.current().add(.init(identifier: breach.id, content: content, trigger: nil))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        await UIApplication.shared.open(URL(string: "tingkanting://risk")!)
    }
}
