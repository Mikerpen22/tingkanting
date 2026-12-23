import Foundation

/// How much a message reads like the scams people in Taiwan really got. It knows no rules. It has seen which short runs of
/// characters turn up in scams and which in honest messages, and adds up what it learned about each. That catches new
/// stories, which a rule can't, and it can be wrong, so it only ever says 「先不要照做」.
///
/// Made by `ScamTrain`. The file holds a weight for each run, and nothing of the messages it learned from.
public struct Wording: Sendable {
    /// What's learned about one run of characters, kept as a hash.
    public typealias Weights = [UInt32: Float]

    private let weights: Weights
    private let start: Float

    public init(weights: Weights, start: Float) {
        self.weights = weights
        self.start = start
    }

    public static let bundled = Wording(data: try! Data(contentsOf: Resource.url("wording", "bin")))

    /// Where to start and the size of a step, then every hash, then how many steps each one weighs.
    init(data: Data) {
        let count = (data.count - 8) / 5
        func value<T: BitwiseCopyable>(_ offset: Int, as: T.Type) -> T { data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: T.self) } }
        let step = value(4, as: Float.self)
        self.init(
            weights: Dictionary(uniqueKeysWithValues: (0..<count).map {
                (value(8 + $0 * 4, as: UInt32.self), step * Float(value(8 + count * 4 + $0, as: Int8.self)))
            }),
            start: value(0, as: Float.self)
        )
    }

    public var data: Data {
        let step = (weights.values.map(abs).max() ?? 1) / 127
        let kept = weights.mapValues { Int8(($0 / step).rounded()) }.filter { $0.value != 0 }.sorted { $0.key < $1.key }
        return [start, step].withUnsafeBytes { Data($0) } + kept.map(\.key).withUnsafeBytes { Data($0) } + kept.map(\.value).withUnsafeBytes { Data($0) }
    }

    /// Above zero means that it reads like a scam.
    public func score(_ features: Set<UInt32>) -> Float {
        start + sum(features) / Float(max(features.count, 1)).squareRoot()
    }

    private func sum(_ features: Set<UInt32>) -> Float { features.reduce(0) { $0 + weights[$1, default: 0] } }

    /// The clause that gives a message away, to show the person what to look at.
    func clause(of text: NormalizedText, links: [LinkMark]) -> Range<String.Index>? {
        Self.letters(of: text.string, links: links)
            .split { "。!?;,\n".contains(text.string[$0.place.lowerBound]) }
            .map { (place: $0.first!.place.lowerBound..<$0.last!.place.upperBound, sum: sum(Self.runs(of: $0))) }
            .max { $0.sum < $1.sum }?.place
    }

    /// What it learns from: every run of one to three characters, once, and what the rest of the check found.
    static func features(of text: NormalizedText, links: [LinkMark], signs: some Sequence<Sign>) -> Set<UInt32> {
        runs(of: letters(of: text.string, links: links)[...]).union(signs.map { hash(("sign:" + $0.rawValue).unicodeScalars.map(\.value)) })
    }

    /// Where a link is, and a letter that no text has, standing for who runs the site.
    typealias LinkMark = (place: Range<String.Index>, letter: UInt32)
    private typealias Letter = (value: UInt32, place: Range<String.Index>)

    private static func runs(of letters: ArraySlice<Letter>) -> Set<UInt32> {
        var runs: Set<UInt32> = []
        for index in letters.indices {
            for start in max(index - 2, letters.startIndex)...index { runs.insert(hash(letters[start...index].lazy.map(\.value))) }
        }
        return runs
    }

    /// Digits count as the same digit, and links to the same kind of site as the same link, because the number and the address
    /// are different every time.
    private static func letters(of text: String, links: [LinkMark]) -> [Letter] {
        var letters: [Letter] = [], links = links.sorted { $0.place.lowerBound < $1.place.lowerBound }[...], index = text.startIndex
        while index < text.endIndex {
            links = links.drop { $0.place.upperBound <= index }
            let link = links.first.flatMap { $0.place.lowerBound <= index ? $0 : nil }
            let scalar = text.unicodeScalars[index], next = link?.place.upperBound ?? text.unicodeScalars.index(after: index)
            let value = link?.letter ?? (scalar.properties.numericType == .decimal ? 0x30 : scalar.properties.isWhitespace ? 0x20 : scalar.value)
            if value == letters.last?.value, value == 0x30 || value == 0x20 {
                letters[letters.count - 1].place = letters[letters.count - 1].place.lowerBound..<next
            } else {
                letters.append((value, index..<next))
            }
            index = next
        }
        return letters
    }

    /// FNV-1a.
    private static func hash(_ scalars: some Sequence<UInt32>) -> UInt32 {
        scalars.reduce(0x811c_9dc5) { ($0 ^ $1) &* 0x0100_0193 }
    }
}
