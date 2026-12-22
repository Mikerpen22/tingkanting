import ScamKit
import SwiftUI

/// One person's story in their own words, then what the police say to watch for.
struct CaseStoryView: View {
    let story: CaseStory

    @State private var speaker = Speaker()

    private static let source = URL(string: "https://165dashboard.tw/")!

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Text(story.title).font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(story.story, id: \.self) { Text($0) }
                }
                VStack(alignment: .leading, spacing: 16) {
                    Text("怎麼防").font(.title.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    ForEach(story.tips, id: \.self) { Text($0) }
                }
                ShareLink("傳給親友", item: shared).buttonStyle(.bigPrimary)
                Link(destination: Self.source) { Text("來源：警政署 165 打詐儀錶板").font(.body).frame(minHeight: 44) }
            }
            .font(.title3)
            .lineSpacing(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .paper()
        .toolbar {
            ToolbarItem(placement: .primaryAction) { ReadAloudButton(text: ([story.title] + story.story + ["怎麼防"] + story.tips).joined(separator: "\n"), speaker: speaker) }
        }
        .toolbarVisibility(.hidden, for: .tabBar)
    }

    private var shared: String {
        ([story.title] + story.tips.map { "・\($0)" } + ["來源：警政署 165 打詐儀錶板 \(Self.source.absoluteString)"]).joined(separator: "\n")
    }
}
