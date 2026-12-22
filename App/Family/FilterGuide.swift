import SwiftUI

/// iOS only lets the person turn a message filter on themselves, so this shows where.
/// The steps and labels are Apple's own: https://support.apple.com/zh-tw/125068
struct FilterGuide: View {
    @Environment(\.dismiss) private var dismiss

    private let steps = [
        Text("打開「訊息」"),
        Text("點「過濾條件」\(Image(systemName: "line.3.horizontal.decrease"))"),
        Text("點「管理過濾」"),
        Text("點「文字訊息過濾」"),
        Text("打開「文字訊息過濾」和「停看聽」"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(steps.indices, id: \.self) { index in
                        HStack(alignment: .firstTextBaseline, spacing: 16) {
                            Text("\(index + 1)").monospacedDigit().foregroundStyle(Color(.quiet))
                            steps[index]
                        }
                        .font(.title.weight(.semibold))
                        .rises(index)
                    }
                    Text("只擋得掉一部分。沒擋掉的，不代表安全。\n\n只看陌生人傳來的簡訊。在你的手機裡檢查，不會傳出去。").font(.title3).padding(.top, 8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .navigationTitle("擋掉詐騙簡訊")
            .paper()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("關閉", systemImage: "xmark") { dismiss() } } }
        }
    }
}
