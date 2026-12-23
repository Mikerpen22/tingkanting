import ScamKit
import SwiftUI

/// The message as it arrived. A marker runs under the words that gave it away.
struct MessageBubble: View {
    let message: String
    let evidence: [Evidence]
    /// Nil until the answer is in. The telling words are already heavier by then, so marking them never re-wraps the text.
    let verdict: Verdict?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isPrivateCovered) private var isCovered
    @State private var marked = 0.0

    var body: some View {
        text
            .font(.title3)
            .lineSpacing(6)
            .backgroundPreferenceValue(Text.LayoutKey.self) { texts in
                GeometryReader { space in
                    if let drawn = texts.first {
                        Marker(marks: drawn.layout.flatMap(\.marks), animatableData: marked).offset(x: space[drawn.origin].x, y: space[drawn.origin].y)
                    }
                }
                .foregroundStyle(Color(verdict == .scam ? .dangerMark : .cautionMark))
            }
            .opacity(isCovered ? 0 : 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(Color(.soft), in: BubbleShape())
            // Without it, the words slide ahead of the bubble when the answer pushes both down.
            .geometryGroup()
            .onChange(of: verdict, initial: true) {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.45).delay(0.18)) { marked = verdict == nil ? 0 : 1 }
            }
    }

    /// A hundred marks say enough. A message made of links would nest thousands of texts, and freeze.
    private var text: Text {
        // One for every sign first, so a long chat that repeats one of them still shows the others.
        let marks = Array((evidence.compactMap(\.ranges.first) + evidence.flatMap(\.ranges)).prefix(100))
        return message.excerpts(around: marks).reduce(Text(verbatim: "")) { text, excerpt in
            let shown = message.pieces(of: excerpt, marking: marks).reduce(Text("\(text)\(excerpt.lowerBound > message.startIndex ? "⋯" : "")")) { text, piece in
                let words = Text(verbatim: String(piece.text))
                return Text("\(text)\(piece.isMarked ? words.fontWeight(.semibold).foregroundStyle(verdict?.tint ?? Color(.ink)).customAttribute(Marked()) : words)")
            }
            return excerpt.upperBound < message.endIndex ? Text("\(shown)⋯\n") : shown
        }
    }
}

extension String {
    /// All of it, unless it's a long chat. Drawing one takes more memory than the share sheet may use, so then it's the
    /// strongest evidence with the words around it, or the beginning.
    fileprivate func excerpts(around ranges: [Range<Index>]) -> [Range<Index>] {
        guard index(startIndex, offsetBy: 3_000, limitedBy: endIndex) != nil else { return [startIndex..<endIndex] }
        return (ranges.isEmpty ? [startIndex..<index(startIndex, offsetBy: 500)] : ranges.prefix(10)).map { range in
            let start = index(range.lowerBound, offsetBy: -100, limitedBy: startIndex) ?? startIndex
            let end = index(range.upperBound, offsetBy: 100, limitedBy: endIndex) ?? endIndex
            return start..<min(end, index(start, offsetBy: 600, limitedBy: endIndex) ?? endIndex)
        }
        .sorted { $0.lowerBound < $1.lowerBound }
        .reduce(into: []) { excerpts, next in
            if let last = excerpts.last, next.lowerBound <= last.upperBound {
                excerpts[excerpts.count - 1] = last.lowerBound..<max(last.upperBound, next.upperBound)
            } else {
                excerpts.append(next)
            }
        }
    }

    /// Cut wherever marking starts or stops. The ranges may overlap and come in any order.
    fileprivate func pieces(of part: Range<Index>, marking ranges: [Range<Index>]) -> [(text: Substring, isMarked: Bool)] {
        let cuts = Set(ranges.flatMap { [$0.lowerBound, $0.upperBound] }.filter(part.contains) + [part.lowerBound, part.upperBound]).sorted()
        return zip(cuts, cuts.dropFirst()).map { start, end in (self[start..<end], ranges.contains { $0.contains(start) }) }
    }
}

private struct Marked: TextAttribute {}

/// The marker behind the text, one line after another, the way a hand would. Each stroke is its own small drawing: with a
/// text renderer the whole message is one, and a long message in large text is too tall for the phone to draw at all.
private struct Marker: View, Animatable {
    let marks: [CGRect]
    var animatableData: Double

    var body: some View {
        ForEach(marks.indexed, id: \.offset) { index, mark in
            Stroke(drawn: min(1, max(0, animatableData * Double(marks.count) - Double(index))))
                .frame(width: mark.width, height: mark.height)
                .offset(x: mark.minX, y: mark.minY)
        }
    }
}

/// A stroke with a little wobble, under one line. The proportions are the designer's, drawn for a 23.5 point line.
private struct Stroke: Shape {
    /// How far the hand has got, from 0 to 1.
    let drawn: Double

    func path(in line: CGRect) -> Path {
        let unit = line.height / 23.5, width = line.width / unit
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: line.minX + x * unit, y: line.maxY + (y - 5) * unit) }
        let whole = Path {
            $0.move(to: point(-3, -0.4))
            $0.addCurve(to: point(width + 4, -2.4), control1: point(width * 0.3, -3.4), control2: point(width * 0.7, -3.4))
            $0.addCurve(to: point(width + 2, 5.6), control1: point(width + 3, 0.6), control2: point(width + 3, 4.6))
            $0.addCurve(to: point(-4, 7.6), control1: point(width * 0.6, 4.6), control2: point(width * 0.4, 5.6))
            $0.addCurve(to: point(-3, -0.4), control1: point(-3, 3.6), control2: point(-3, 1.6))
        }
        let bounds = whole.boundingRect
        return drawn < 1 ? whole.intersection(Path(CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width * drawn, height: bounds.height))) : whole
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

extension EnvironmentValues {
    /// True while the app is inactive or in the switcher, so private words stay out of the switcher snapshot.
    /// Defaults to false so extensions without a SwiftUI scene still show their message bubbles.
    @Entry var isPrivateCovered = false
}
