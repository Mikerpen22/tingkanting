import AppKit
import SwiftUI

/// Everything is laid out on a canvas 440 points wide, the width of the phone the screens came from.
enum Page {
    static let width = 440.0
    static let height = 956.0
}

/// Two short lines above a phone that never moves, so swiping through feels like using one app. Whatever matters
/// in the picture steps out of the screen.
struct Poster<Content: View>: View {
    private let panel: Panel
    private let title: String
    private let content: Content

    init(_ panel: Panel, _ title: String, @ViewBuilder content: () -> Content) {
        self.panel = panel
        self.title = title
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Backdrop(colors: Panel.glow)
                .frame(width: Page.width * Double(Panel.allCases.count), height: Page.height)
                .offset(x: -Page.width * Double(panel.index))
            Text(title)
                .font(.system(size: 46, weight: .semibold))
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .foregroundStyle(PalmEye.ink)
                .frame(width: Page.width)
                .offset(y: 58)
            Phone(screen: panel.screen)
            content
        }
        .frame(width: Page.width, height: Page.height, alignment: .topLeading)
        .clipped()
    }
}

/// One gradient behind all six images. Each picks up where the last one stopped.
struct Backdrop: View {
    /// A colour for each image's middle and each join, from the first edge to the last. The joins get their own,
    /// because blending straight from orange to green passes through mud.
    let colors: [Color]

    var body: some View {
        let paper = Color(red: 0.995, green: 0.99, blue: 0.98)
        let last = colors.count - 1
        let rows: [(y: Double, strength: Double)] = [(0, 0), (0.17, 0.06), (0.58, 0.72), (1, 1)]
        MeshGradient(
            width: colors.count, height: rows.count,
            points: rows.flatMap { row in
                colors.indices.map { column in
                    // The colour climbs higher at the joins, so it rolls like hills behind the phones.
                    let lift = row.y > 0 && row.y < 1 ? (column.isMultiple(of: 2) ? -0.06 : 0.06) : 0
                    return SIMD2(Float(column) / Float(last), Float(row.y + lift))
                }
            },
            colors: rows.flatMap { row in colors.map { paper.mix(with: $0, by: row.strength) } }
        )
    }
}

/// A real screen in a pale, see-through frame.
struct Phone: View {
    static let left = 63.0, top = 226.0, width = 314.0
    static let unit = width / Page.width

    let screen: String

    var body: some View {
        Image(nsImage: Screens.image(screen))
            .resizable()
            .interpolation(.high)
            .frame(width: Self.width, height: Page.height * Self.unit)
            .clipShape(.rect(cornerRadius: 42, style: .continuous))
            .padding(10)
            .background(.white.opacity(0.5), in: .rect(cornerRadius: 52, style: .continuous))
            .background {
                RoundedRectangle(cornerRadius: 52, style: .continuous)
                    .fill(PalmEye.ink)
                    .blur(radius: 26)
                    .opacity(0.2)
                    .offset(y: 16)
                    .mask { Rectangle().padding(-120).overlay { RoundedRectangle(cornerRadius: 52, style: .continuous).blendMode(.destinationOut) }.compositingGroup() }
            }
            .offset(x: Self.left - 10, y: Self.top - 10)
    }
}

extension View {
    /// Puts something over a point of the phone's screen, given in the screen's own points.
    func over(_ x: Double, _ y: Double) -> some View {
        position(x: Phone.left + x * Phone.unit, y: Phone.top + y * Phone.unit)
    }

    /// Lifts something off the screen.
    func lifted() -> some View { shadow(color: PalmEye.ink.opacity(0.22), radius: 20, y: 14) }
}

/// A piece of the screen, still made of the screen's own pixels.
struct Cutout: View {
    let screen: String
    let area: CGRect
    let radius: Double
    let scale: Double

    var body: some View {
        let pixels = area.applying(CGAffineTransform(scaleX: 3, y: 3))
        Image(nsImage: Screens.crop(screen, to: pixels))
            .resizable()
            .interpolation(.high)
            .frame(width: area.width * scale, height: area.height * scale)
            .clipShape(.rect(cornerRadius: radius * scale, style: .continuous))
            .lifted()
    }
}

enum Screens {
    nonisolated(unsafe) static var folder = URL(filePath: ".")

    static func image(_ name: String) -> NSImage { NSImage(contentsOf: folder.appending(path: "\(name).png"))! }

    static func crop(_ name: String, to pixels: CGRect) -> NSImage {
        let whole = image(name).cgImage(forProposedRect: nil, context: nil, hints: nil)!
        return NSImage(cgImage: whole.cropping(to: pixels)!, size: pixels.size)
    }
}
