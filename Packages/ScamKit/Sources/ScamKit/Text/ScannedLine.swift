/// A line of text read from a screenshot, with its horizontal extent as a share of the image's width.
public struct ScannedLine: Sendable {
    let text: String
    let left: Double
    let right: Double
    let characterWidth: Double

    public init(text: String, left: Double, right: Double, characterWidth: Double) {
        self.text = text
        self.left = left
        self.right = right
        self.characterWidth = characterWidth
    }
}

extension [ScannedLine] {
    /// Rejoins lines that only broke because they reached the edge of their bubble. Otherwise a link that wraps
    /// is read as a different address.
    public var unwrapped: String {
        indices.reduce(into: "") { text, index in
            text += self[index].text
            guard index + 1 < endIndex else { return }
            text += wraps(at: index) ? "" : "\n"
        }
    }

    private func wraps(at index: Int) -> Bool {
        let line = self[index]
        let edge = filter { abs($0.left - line.left) < line.characterWidth }.map(\.right).max() ?? line.right
        return abs(self[index + 1].left - line.left) < line.characterWidth && line.right > edge - 2 * line.characterWidth
    }
}
