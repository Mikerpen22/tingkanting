import ScamKit
import SwiftUI

/// A company, and pictures of what got out. Opening it says what to watch for and who reported it.
struct BreachRow: View {
    let breach: Breach
    let isFollowed: Bool
    @Binding var isOpen: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { withAnimation(.spring(duration: 0.4, bounce: 0.2)) { isOpen.toggle() } } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(breach.company).font(.title2.weight(.semibold)).multilineTextAlignment(.leading)
                        if isFollowed { Image(systemName: "bell.fill").foregroundStyle(Color(.action)) }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down")
                            .fontWeight(.semibold)
                            .foregroundStyle(Color(.quiet))
                            .rotationEffect(.degrees(isOpen ? 180 : 0))
                    }
                    if breach.deniesLeak {
                        Text("公司說個資沒有外洩").foregroundStyle(Color(.quiet))
                    } else if !breach.exposed.isEmpty {
                        HStack(spacing: 18) {
                            ForEach(breach.exposed, id: \.self) { Image(systemName: $0.picture).frame(height: 28) }
                        }
                        .font(.title3)
                        .foregroundStyle(Color(.danger))
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(spoken)
            .accessibilityValue(isOpen ? "已展開" : "已收合")
            if isOpen { details.transition(.offset(y: -8).combined(with: .opacity)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(breach.expect).font(.title3)
            Text(breach.summary).foregroundStyle(Color(.quiet))
            Link(destination: breach.source) {
                Text("\(breach.date.spokenDay)，\(breach.sourceName)").fontWeight(.medium).frame(minHeight: 44)
            }
            .foregroundStyle(Color(.action))
        }
    }

    private var spoken: String {
        let leaked = breach.deniesLeak ? "公司說個資沒有外洩" : breach.exposed.map(\.title).joined(separator: "、")
        return [breach.company, isFollowed ? "你有在用" : "", leaked].filter { !$0.isEmpty }.joined(separator: "，")
    }
}
