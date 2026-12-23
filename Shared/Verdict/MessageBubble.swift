import ScamKit
import SwiftUI

/// The message as it arrived. A marker runs under the words that gave it away.
struct MessageBubble: View {
    let message: String
    let evidence: [Evidence]
    /// Nil until the answer is in. The telling words are already heavier by then, so marking them never re-wraps the text.
    let verdict: Verdict?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var marked = 0.0

    var body: some View {
        text
            .font(.title3)
            .lineSpacing(6)
            .textRenderer(Marker(progress: marked, color: Color(verdict == .scam ? .dangerMark : .cautionMark)))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(Color(.soft), in: BubbleShape())
            .onChange(of: verdict, initial: true) {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.45).delay(0.18)) { marked = verdict == nil ? 0 : 1 }
            }
    }

    /// A hundred marks say enough. A message made of links would nest thousands of texts, and freeze.
    private var text: Text {
        message.pieces(marking: Array(evidence.flatMap(\.ranges).prefix(100))).reduce(Text(verbatim: "")) { text, piece in
            let words = Text(verbatim: String(piece.text))
            return Text("\(text)\(piece.isMarked ? words.fontWeight(.semibold).foregroundStyle(verdict?.tint ?? Color(.ink)).customAttribute(Marked()) : words)")
        }
    }
}

extension String {
    /// Cut wherever marking starts or stops. The ranges may overlap and come in any order.
    fileprivate func pieces(marking ranges: [Range<Index>]) -> [(text: Substring, isMarked: Bool)] {
        let cuts = Set(ranges.flatMap { [$0.lowerBound, $0.upperBound] } + [startIndex, endIndex]).sorted()
        return zip(cuts, cuts.dropFirst()).map { start, end in (self[start..<end], ranges.contains { $0.contains(start) }) }
    }
}

private struct Marked: TextAttribute {}

/// Draws the marker behind the text, one line after another, the way a hand would.
private struct Marker: TextRenderer {
    var progress: Double
    let color: Color

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var displayPadding: EdgeInsets { EdgeInsets(top: 0, leading: 8, bottom: 8, trailing: 8) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let marks = layout.flatMap(\.marks)
        for (index, mark) in marks.enumerated() {
            let drawn = min(1, max(0, progress * Double(marks.count) - Double(index)))
            var layer = context
            layer.clip(to: Path(CGRect(x: mark.minX - 6, y: mark.minY, width: (mark.width + 12) * drawn, height: mark.height * 2)))
            layer.fill(Self.stroke(under: mark), with: .color(color))
        }
        layout.forEach { context.draw($0) }
    }

    /// A stroke with a little wobble. The proportions are the designer's, drawn for a 23.5 point line.
    private static func stroke(under mark: CGRect) -> Path {
        let unit = mark.height / 23.5, width = mark.width / unit
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: mark.minX + x * unit, y: mark.maxY + (y - 5) * unit) }
        return Path {
            $0.move(to: point(-3, -0.4))
            $0.addCurve(to: point(width + 4, -2.4), control1: point(width * 0.3, -3.4), control2: point(width * 0.7, -3.4))
            $0.addCurve(to: point(width + 2, 5.6), control1: point(width + 3, 0.6), control2: point(width + 3, 4.6))
            $0.addCurve(to: point(-4, 7.6), control1: point(width * 0.6, 4.6), control2: point(width * 0.4, 5.6))
            $0.addCurve(to: point(-3, -0.4), control1: point(-3, 3.6), control2: point(-3, 1.6))
        }
    }
}

extension Text.Layout.Line {
    /// Where the marked words sit on this line, with neighbours joined up.
    fileprivate var marks: [CGRect] {
        filter { $0[Marked.self] != nil }.map(\.typographicBounds.rect).reduce(into: []) { marks, next in
            if let last = marks.last, next.minX - last.maxX < 1 { marks[marks.count - 1] = last.union(next) } else { marks.append(next) }
        }
    }
}

/// A received message, with the tail on the sender's side.
struct BubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: rect.minX + x, y: rect.maxY + y) }
        var tail = Path()
        tail.move(to: point(9, -37))
        tail.addCurve(to: point(-3, 2), control1: point(12, -14), control2: point(10, -7))
        tail.addCurve(to: point(33, -7), control1: point(7, 3), control2: point(21, 1))
        tail.closeSubpath()
        return Path(roundedRect: rect, cornerRadius: 26).union(tail)
    }
}
