import Darwin
import Testing
@testable import ScamKit

/// The SMS filter has a few seconds to answer, so no message may make the rules slow.
struct HostileInputTests {
    @Test(.timeLimit(.minutes(1)), arguments: ["驗證碼", "先匯", "加賴投資", "請操作atm", "「帳戶", "小心。帳戶「", "，", "a", "a-", "1", "a.a", "a.", "http://", "-", "中-", " "])
    func longRepetitiveMessagesStayFast(_ unit: String) {
        let message = String(repeating: unit, count: 10_000 / unit.count)
        // Processor time, because on a busy Mac the wall clock measures everything else that's running.
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        _ = TextAnalyzer().assess(message)
        let milliseconds = (clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1_000_000
        #expect(milliseconds < 2_000, "\(unit) took \(milliseconds) ms")
    }
}
