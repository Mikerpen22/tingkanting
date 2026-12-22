import SwiftUI

/// The government's open data licence only holds while its notice is shown in this form: https://data.gov.tw/license
struct SourcesView: View {
    private var year: String { "\(Calendar(identifier: .gregorian).component(.year, from: .now))" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                source("內政部警政署", [("165打詐儀錶板", "https://165dashboard.tw/")])
                source("內政部警政署 \(year)", [
                    ("165反詐騙諮詢專線_遭停止解析涉詐網站", "https://data.gov.tw/dataset/176455"),
                    ("165反詐騙諮詢專線_假投資(博弈)網站", "https://data.gov.tw/dataset/160055"),
                ])
                source("金融監督管理委員會證券期貨局 \(year)", [
                    ("上市公司每日重大訊息", "https://data.gov.tw/dataset/18415"),
                    ("上櫃公司每日重大訊息", "https://data.gov.tw/dataset/18418"),
                ])
                VStack(alignment: .leading, spacing: 12) {
                    Text("上面四份開放資料依政府資料開放授權條款 (Open Government Data License) 進行公眾釋出，使用者於遵守本條款各項規定之前提下，得利用之。")
                    link("政府資料開放授權條款", "https://data.gov.tw/license")
                }
                Text("有些公司的消息來自新聞報導，點開就看得到原文。")
            }
            .font(.title3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .navigationTitle("資料來源")
        .toolbarVisibility(.visible, for: .navigationBar)
        .paper()
    }

    private func source(_ agency: String, _ pages: [(name: String, address: String)]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(agency).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
            ForEach(pages, id: \.address) { link($0.name, $0.address) }
        }
    }

    private func link(_ name: String, _ address: String) -> some View {
        Link(destination: URL(string: address)!) {
            Text(name).foregroundStyle(.tint).multilineTextAlignment(.leading).padding(.vertical, 10)
        }
    }
}
