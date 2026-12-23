import Darwin
import Foundation
import Testing
@testable import ScamKit

/// The SMS filter has a few seconds to answer, so no message may make the rules slow.
struct HostileInputTests {
    @Test(.timeLimit(.minutes(1)), arguments: ["驗證碼", "先匯", "加賴投資", "請操作atm", "「帳戶", "小心。帳戶「", "，", "a", "a-", "1", "a.a", "a.", "http://", "-", "中-", " "])
    func longRepetitiveMessagesStayFast(_ unit: String) { expectFast(String(repeating: unit, count: 10_000 / unit.count)) }

    @Test func oneWarningDoesNotSlowTheRest() { expectFast("小心。" + String(repeating: "免費領", count: 8_000)) }

    @Test(.timeLimit(.minutes(1))) func repetitiveChannelsInDisclosureStayFast() throws {
        let row = [
            "主旨": "公告本公司發生會員資料外洩事件",
            "說明": "會員資料外洩，" + String(repeating: "手機", count: 4_000),
            "公司代號": "2412",
            "公司名稱": "中華電",
            "發言日期": "1151221",
        ]
        let data = try JSONEncoder().encode([row])
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        _ = try DisclosureParser().breaches(in: data)
        let milliseconds = (clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1_000_000
        #expect(milliseconds < 2_000, "repetitive disclosure took \(milliseconds) ms")
    }

    private func expectFast(_ message: String) {
        // Processor time, because on a busy Mac the wall clock measures everything else that's running.
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        _ = TextAnalyzer().assess(message)
        let milliseconds = (clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1_000_000
        #expect(milliseconds < 2_000, "\(message.prefix(12)) took \(milliseconds) ms")
    }
}
