import ScamKit
import SwiftUI

struct PatternsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                PalmHeader(pose: .listening, title: "是哪一種？")
                TileGrid {
                    ForEach(Situation.patterns.indexed, id: \.element) { index, situation in
                        NavigationLink(value: CheckRoute.checklist(situation)) {
                            Tile(short: situation.short, full: situation.title) { Symbol(situation.picture) }
                        }
                        .buttonStyle(TileButtonStyle())
                        .rises(index)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }
}
