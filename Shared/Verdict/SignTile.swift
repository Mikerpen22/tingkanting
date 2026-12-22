import ScamKit
import SwiftUI

/// A sign the person can say they've seen or heard.
struct SignTile: View {
    let sign: Sign
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            Tile(short: sign.short, full: sign.info.heard) { Symbol(sign.picture).symbolEffect(.bounce, value: isOn) }
        }
        .buttonStyle(TileButtonStyle(picked: isOn ? dye : nil))
        .animation(.spring(duration: 0.36, bounce: 0.24), value: isOn)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var dye: PalmPose.Dye {
        switch sign.strength {
        case .proof: .stop
        case .strong: .wait
        case .weak: .ocean
        }
    }
}

/// A picture in the tile's own colour.
struct Symbol: View {
    let name: String

    init(_ name: String) { self.name = name }

    var body: some View { Image(systemName: name).font(.system(size: 32, weight: .semibold)).foregroundStyle(.secondary) }
}
