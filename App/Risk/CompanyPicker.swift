import ScamKit
import SwiftUI
import UserNotifications

struct CompanyPicker: View {
    @Environment(RiskStore.self) private var risk
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var areNotificationsOff = false

    /// The kinds of company people deal with most come first.
    private static let all = [Organisation.Category.bank, .telecom, .shopping, .insurance, .delivery, .toll, .utility, .government]
        .flatMap { category in Directory.shared.organisations.filter { $0.category == category } }

    private var companies: [Organisation] {
        search.isEmpty ? Self.all : Self.all.filter { ([$0.name] + $0.aliases).contains { $0.localizedStandardContains(search) } }
    }

    var body: some View {
        let companies = companies
        NavigationStack {
            // A List sizes every switch before it opens.
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(companies) { company in
                        Toggle(company.name, isOn: Binding(
                            get: { risk.followed.contains(company.id) },
                            set: { isOn in
                                risk.setFollowing(company.id, isOn)
                                if isOn { Task { await askForNotifications() } }
                            }
                        ))
                        .font(.title3)
                        .padding(.vertical, 12)
                    }
                }
                .padding(.horizontal, 24)
            }
            .scrollDismissesKeyboard(.immediately)
            .paper()
            // Pinned, because the switch that brings it up may be far down the list.
            .safeAreaInset(edge: .top) {
                if areNotificationsOff {
                    Button("打開通知，出事才能告訴你") { UIApplication.shared.open(URL(string: UIApplication.openNotificationSettingsURLString)!) }
                        .buttonStyle(.bigPrimary)
                        .padding(.horizontal, 24)
                }
            }
            .task {
                let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                areNotificationsOff = status == .denied && !risk.followed.isEmpty
            }
            .overlay { if companies.isEmpty { ContentUnavailableView.search(text: search) } }
            .searchable(text: $search, prompt: "找公司")
            .navigationTitle("出事就通知我")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成", systemImage: "checkmark") { dismiss() } } }
        }
    }

    /// Asked at the first company turned on, when the reason is obvious.
    private func askForNotifications() async {
        let allowed = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        areNotificationsOff = allowed == false
    }
}
