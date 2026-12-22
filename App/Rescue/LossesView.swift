import ScamKit
import SwiftUI

struct LossesView: View {
    let onStart: () -> Void

    @Environment(RescueStore.self) private var rescue

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                PalmHeader(pose: .helping, title: "發生什麼事？")
                TileGrid {
                    ForEach(tiles.indexed, id: \.element.loss) { index, tile in
                        Button {
                            rescue.start(tile.loss)
                            onStart()
                        } label: {
                            Tile(short: tile.loss.short, full: tile.loss.title, note: tile.note) { Symbol(tile.loss.picture) }
                        }
                        .buttonStyle(TileButtonStyle(picked: tile.note == nil ? nil : .help, accent: AnyShapeStyle(Color(.official))))
                        .rises(index)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    /// Anything already started comes first.
    private var tiles: [(loss: Loss, note: String?)] {
        let started = rescue.unfinished
        return started.map { ($0.loss, "剩 \($0.stepsLeft) 步") }
            + Loss.allCases.filter { loss in !started.contains { $0.loss == loss } }.map { ($0, nil) }
    }
}
