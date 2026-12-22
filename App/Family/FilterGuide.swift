import SwiftUI

/// Turning on the message filter: how, and what it can and can't do.
struct FilterGuide: View {
    var body: some View {
        HowToSheet(title: "擋掉詐騙簡訊") {
            FilterDemo()
            Text("只擋得掉一部分。沒擋掉的，不代表安全。\n\n只看陌生人傳來的簡訊。在你的手機裡檢查，不會傳出去。").font(.title3).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
