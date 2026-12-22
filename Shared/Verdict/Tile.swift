import SwiftUI

/// A choice shown as a picture with a word or two under it. The full sentence is for VoiceOver, and for accessibility text
/// sizes, where every choice becomes a row and has room for it.
struct Tile<Picture: View>: View {
    let short: String
    var full: String?
    /// Where it stands, for people who can't go by the picture or colour.
    var note: String?
    var pictureHeight = 40.0
    @ViewBuilder let picture: Picture

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                HStack(spacing: 18) {
                    picture.frame(width: 60, height: 60).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(full ?? short)
                        if let note { Text(note).foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)
                }
                .padding(20)
            } else {
                VStack(spacing: 10) {
                    picture.frame(height: pictureHeight).accessibilityHidden(true)
                    Text(short).accessibilityLabel([full ?? short, note].compactMap(\.self).joined(separator: "，"))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// Soft until it's picked. Then colour spreads out from under the finger, and says how bad it is.
struct TileButtonStyle: ButtonStyle {
    var picked: PalmPose.Dye?
    var accent = AnyShapeStyle(.tint)
    var onPress: (Bool) -> Void = { _ in }

    func makeBody(configuration: Configuration) -> some View {
        let words = picked == nil ? Color(.ink) : picked == .wait ? PalmEye.ink : .white
        configuration.label
            .foregroundStyle(words, picked == nil ? accent : AnyShapeStyle(words))
            .background {
                ZStack {
                    Color(.soft)
                    if let picked { RoundedRectangle(cornerRadius: 26).fill(picked).transition(.scale(scale: 0.3).combined(with: .opacity)) }
                }
                .clipShape(.rect(cornerRadius: 26))
            }
            .contentShape(.rect(cornerRadius: 26))
            .pressed(configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, isPressed in onPress(isPressed) }
    }
}

/// As many tiles across as fit. Larger text means fewer, and at accessibility sizes one.
struct TileGrid<Content: View>: View {
    var columns: Int?
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var tileWidth = 100.0

    var body: some View {
        LazyVGrid(columns: layout, spacing: 12) { content }.font(.body.weight(.semibold))
    }

    private var layout: [GridItem] {
        if typeSize.isAccessibilitySize { return [GridItem(.flexible())] }
        if let columns { return Array(repeating: GridItem(.flexible(), spacing: 12), count: columns) }
        return [GridItem(.adaptive(minimum: tileWidth), spacing: 12)]
    }
}
