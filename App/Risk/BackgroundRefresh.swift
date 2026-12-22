import BackgroundTasks
import Foundation
import ScamKit

/// Checks for breaches and newly blocked domains a few times a day.
enum BackgroundRefresh {
    static let id = "com.mikerpen22.tingkanting.refresh"
    private static let day: TimeInterval = 24 * 3600

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: id)
        request.earliestBeginDate = .now.addingTimeInterval(6 * 3600)
        // Fails only when the person has turned background refresh off, which is their choice.
        try? BGTaskScheduler.shared.submit(request)
    }

    static func run() async {
        schedule()
        await RiskStore.shared.refresh()
        await refreshBlocklist()
    }

    /// Daily from our copy. If that has been failing for a week, from the police's own much larger files, on Wi-Fi.
    static func refreshBlocklist() async {
        guard let url = AppGroup.blocklistURL else { return }
        let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        let age = modified.map { -$0.timeIntervalSinceNow } ?? .infinity
        guard age > day else { return }
        var list = try? await Feed.blocklist()
        if list == nil, age > 7 * day { list = try? await Feed.blocklistFromPolice() }
        let current = (try? Data(contentsOf: url)).map(Blocklist.init(data:)) ?? .bundled
        // The police list only grows. A smaller one means it came back cut short, so the old one stays.
        guard let list, list.count > current.count * 95 / 100 else { return }
        try? Blocklist.bundled.adding(list).data.write(to: url, options: .atomic)
    }
}
