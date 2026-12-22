import SwiftUI
import WidgetKit

@main
struct CheckWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "check", provider: Provider()) { _ in
            CheckWidgetView().widgetURL(URL(string: "tingkanting://message"))
        }
        .configurationDisplayName("查詐騙")
        .description("收到奇怪的訊息，點一下就能查。")
        .supportedFamilies([.systemSmall, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

private struct Provider: TimelineProvider {
    struct Entry: TimelineEntry { let date: Date }

    func placeholder(in context: Context) -> Entry { Entry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Entry(date: .now)], policy: .never))
    }
}

private struct CheckWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @AppStorage(Paint.key, store: AppGroup.defaults) private var paint = Paint.ocean

    var body: some View {
        switch family {
        case .accessoryCircular:
            StillPalm()
                .padding(4)
                .widgetAccentable()
                .containerBackground(.clear, for: .widget)
                .accessibilityLabel("查詐騙")
        default:
            VStack(spacing: 8) {
                StillPalm().foregroundStyle(.white).widgetAccentable()
                Text("這是詐騙嗎？").font(.headline).foregroundStyle(.white).offset(x: 4)
            }
            .padding(.vertical, 16)
            .containerBackground(PalmPose.Dye.gradient(paint.colors), for: .widget)
        }
    }
}
