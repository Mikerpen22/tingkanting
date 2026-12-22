import ScamKit
import SwiftUI

struct BankPicker: View {
    let canCall: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var search = ""

    /// 中華郵政 handles savings too, and many older people bank there.
    private var banks: [Organisation] {
        Directory.shared.organisations
            .filter { ($0.category == .bank || $0.id == "post") && $0.phoneURL != nil }
            .filter { bank in search.isEmpty || ([bank.name] + bank.aliases).contains { $0.localizedStandardContains(search) } }
            .sorted { ($0.id == "post" ? 0 : 1) < ($1.id == "post" ? 0 : 1) }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(banks) { row($0.name, phone: $0.phone!, url: $0.phoneURL!) }
                row("找不到你的銀行？", phone: "165", url: Directory.shared["165"]!.phoneURL!)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .paper()
            .searchable(text: $search, prompt: "找銀行")
            .navigationTitle("你的銀行")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("關閉", systemImage: "xmark") { dismiss() } } }
        }
    }

    private func row(_ name: String, phone: String, url: URL) -> some View {
        Button { if canCall { openURL(url) } } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(.title3.weight(.semibold)).foregroundStyle(Color(.ink))
                    Text(phone)
                        .font((canCall ? Font.title3 : .title.weight(.semibold)).monospacedDigit())
                        .foregroundStyle(Color(canCall ? .quiet : .ink))
                }
                Spacer()
                if canCall { Image(systemName: "phone.fill").font(.title3).foregroundStyle(Color(.official)) }
            }
            .padding(.vertical, 6)
        }
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }
}
