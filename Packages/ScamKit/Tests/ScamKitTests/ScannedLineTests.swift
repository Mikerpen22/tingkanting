import Testing
@testable import ScamKit

struct ScannedLineTests {
    private func line(_ text: String, left: Double = 0.1, right: Double) -> ScannedLine {
        ScannedLine(text: text, left: left, right: right, characterWidth: 0.045)
    }

    @Test func aLinkThatWrapsIsReadAsOneAddress() {
        let lines = [
            line("簡訊", left: 0.45, right: 0.55),
            line("【遠通電收】您的通行費逾期未繳", right: 0.74),
            line("請繳費：https://fetc-", right: 0.72),
            line("tw.top/pay", right: 0.35),
            line("謝謝", right: 0.2),
        ]
        #expect(lines.unwrapped == "簡訊\n【遠通電收】您的通行費逾期未繳請繳費：https://fetc-tw.top/pay\n謝謝")
        #expect(TextAnalyzer().assess(lines.unwrapped).evidence.contains { $0.sign == .impostorLink })
    }
}
