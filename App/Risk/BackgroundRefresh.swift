import BackgroundTasks
import Foundation
import ScamKit

/// Checks for breaches and newly blocked domains a few times a day.
enum BackgroundRefresh {
    static let id = "com.mikerpen22.tingkanting.refresh"

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: id)
        request.earliestBeginDate = .now.addingTimeInterval(6 * 3600)
        // Fails only when the person has turned background refresh off, which is their choice.
        try? BGTaskScheduler.shared.submit(request)
    }

    static func run() async {
        schedule()
        await updateBlocklist(from: RiskStore.shared.refreshIfStale())
    }

    /// The police list changes about once a month, so it's downloaded only when our copy names a different one.
    static func updateBlocklist(from feed: HostedFeed?) async {
        let key = "blocklist"
        guard let feed, let url = AppGroup.blocklistURL,
              feed.blocklist != AppGroup.load(key, as: String.self) ?? Blocklist.bundledVersion,
              let list = await Feed.blocklist(feed.blocklist),
              (try? Blocklist.bundled.adding(list).data.write(to: url, options: .atomic)) != nil else { return }
        AppGroup.save(feed.blocklist, as: key)
    }
}
