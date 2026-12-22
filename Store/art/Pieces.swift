import AppKit
import SwiftUI

/// Everything is laid out on a canvas 440 points wide, the width of the phone the screens came from.
enum Page {
    static let width = 440.0
    static let height = 956.0
}

/// One colour, one line of large type, and what the image is about.
struct Poster<Content: View>: View {
    private let title: String
    private let size: Double
    private let color: Color
    private let background: [Color]
    private let content: Content

    init(_ title: String, size: Double = 56, color: Color, background: [Color], @ViewBuilder content: () -> Content) {
        self.title = title
        self.size = size
        self.color = color
        self.background = background
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: background, startPoint: .topLeading, endPoint: .bottomTrailing)
            content
            Text(title)
                .font(.system(size: size, weight: .heavy))
                .lineSpacing(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(color)
                .padding(.top, 84)
        }
        .frame(width: Page.width, height: Page.height, alignment: .top)
        .clipped()
    }
}

struct Phone: View {
    let screen: String
    let width: Double

    var body: some View {
        let unit = width / Page.width
        Image(nsImage: Screens.image(screen))
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: width * Page.height / Page.width)
            .overlay(alignment: .top) { Capsule().fill(.black).frame(width: 124 * unit, height: 36 * unit).offset(y: 14 * unit) }
            .clipShape(.rect(cornerRadius: 62 * unit, style: .continuous))
            .padding(9 * unit)
            .background(.black, in: .rect(cornerRadius: 71 * unit, style: .continuous))
            .padding(2.5 * unit)
            .background(Color(white: 0.42), in: .rect(cornerRadius: 73.5 * unit, style: .continuous))
            .compositingGroup()
            .shadow(color: .black.opacity(0.28), radius: 34, y: 20)
    }
}

/// A piece of the screen lifted off it, still made of the screen's own pixels.
struct Cutout: View {
    let screen: String
    let area: CGRect
    let radius: Double

    var body: some View {
        let scale = 3.0
        let pixels = CGRect(x: area.minX * scale, y: area.minY * scale, width: area.width * scale, height: area.height * scale)
        Image(nsImage: Screens.crop(screen, to: pixels))
            .resizable()
            .interpolation(.high)
            .frame(width: area.width, height: area.height)
            .clipShape(.rect(cornerRadius: radius, style: .continuous))
            .shadow(color: .black.opacity(0.3), radius: 22, y: 12)
    }
}

struct Hand: View {
    let color: Color
    let gaze: CGPoint

    var body: some View { Creature(open: 1, fill: AnyShapeStyle(color), gaze: gaze) }
}

struct Bubble: View {
    let dye: PalmPose.Dye
    let gaze: CGPoint

    var body: some View { Creature(open: 0, fill: AnyShapeStyle(dye.gradient), gaze: gaze) }
}

private struct Creature: View {
    let open: Double
    let fill: AnyShapeStyle
    let gaze: CGPoint

    var body: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / PalmShape.box.width
            PalmShape(open: open).fill(fill)
            ForEach([68.0, 100], id: \.self) { x in PalmEye(gaze: gaze, unit: unit).position(x: x * unit, y: 115 * unit) }
        }
        .aspectRatio(PalmShape.box, contentMode: .fit)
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
