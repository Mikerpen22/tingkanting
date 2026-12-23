import Foundation
import ScamKit

/// Learns the weights behind `Wording`.
/// Usage: swift run -c release ScamTrain check FILE.jsonl...
///        swift run -c release ScamTrain LIMIT FILE.jsonl... > Sources/ScamKit/Resources/wording.bin
///
/// Messages with a `source_url` were really sent to someone, so each counts five times as much as one written for us, unless its
/// `weight` says otherwise. `check` says how well the rules and the words do together on real messages from pages the words
/// haven't been learned from, and at which limit. Given a limit, it learns from everything and writes the weights.
struct Labelled: Decodable {
    let label: String
    let text: String
    let sender: String?
    let source_url: String?
    let weight: Float?
}

struct Example {
    let runs: [Int]
    /// Counts the runs too rare to learn from as well, because the app does.
    let scale: Float
    let isScam: Bool
    let page: String?
    let caughtByRules: Bool
    let weight: Float
}

/// Logistic regression by gradient descent with momentum. The data is small, so the plain way takes a second.
func learn(_ examples: [Example], count: Int) -> (weights: [Float], start: Float) {
    var weights = [Float](repeating: 0, count: count), speed = weights, start: Float = 0, startSpeed: Float = 0
    let total = examples.reduce(0) { $0 + $1.weight }
    for _ in 0..<300 {
        var slope = weights.map { $0 * 3e-4 }, startSlope: Float = 0
        for example in examples {
            let score = start + example.scale * example.runs.reduce(0) { $0 + weights[$1] }
            let error = (1 / (1 + exp(-score)) - (example.isScam ? 1 : 0)) * example.weight / total
            for run in example.runs { slope[run] += error * example.scale }
            startSlope += error
        }
        for run in weights.indices {
            speed[run] = 0.9 * speed[run] + slope[run]
            weights[run] -= 6 * speed[run]
        }
        startSpeed = 0.9 * startSpeed + startSlope
        start -= 6 * startSpeed
    }
    return (weights, start)
}

let analyzer = TextAnalyzer(wording: nil)
let messages = try CommandLine.arguments.dropFirst(2).flatMap { path in
    try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n").map { try JSONDecoder().decode(Labelled.self, from: Data($0.utf8)) }
}
let features = messages.map { analyzer.features(of: $0.text, sender: $0.sender) }
let caughtByRules = messages.map { analyzer.assess($0.text, sender: $0.sender).verdict != .nothingFound }
let seen = features.reduce(into: [UInt32: Int]()) { counts, runs in for run in runs { counts[run, default: 0] += 1 } }
let numbers = Dictionary(uniqueKeysWithValues: seen.filter { $0.value >= 3 }.keys.sorted().enumerated().map { ($1, $0) })
let examples = zip(zip(messages, features), caughtByRules).map { pair, caught in
    Example(runs: pair.1.compactMap { numbers[$0] }, scale: 1 / Float(max(pair.1.count, 1)).squareRoot(), isScam: pair.0.label == "scam", page: pair.0.source_url, caughtByRules: caught,
            weight: pair.0.weight ?? (pair.0.source_url == nil ? 1 : 5))
}

func score(_ example: Example, _ learned: (weights: [Float], start: Float)) -> Float {
    learned.start + example.scale * example.runs.reduce(0) { $0 + learned.weights[$1] }
}

/// Scores each real message with weights learned from the other pages. A page's messages stay together, because they're alike.
func scoresOnUnseenPages(_ examples: [Example], count: Int) async -> [(example: Example, score: Float)] {
    let pages = Set(examples.compactMap(\.page)).sorted()
    let turns = Dictionary(uniqueKeysWithValues: pages.enumerated().map { ($1, ($0 &* 7919) % 5) })
    return await withTaskGroup(of: [(example: Example, score: Float)].self) { group in
        for turn in 0..<5 {
            group.addTask {
                let held = { (example: Example) in example.page.map { turns[$0] == turn } ?? false }
                let learned = learn(examples.filter { !held($0) }, count: count)
                return examples.filter(held).map { ($0, score($0, learned)) }
            }
        }
        var scores: [(example: Example, score: Float)] = []
        for await part in group { scores += part }
        return scores
    }
}

if let limit = Float(CommandLine.arguments[1]) {
    let learned = learn(examples, count: numbers.count)
    let wording = Wording(weights: numbers.mapValues { learned.weights[$0] }, start: learned.start - limit)
    FileHandle.standardOutput.write(wording.data)
    exit(0)
}

let scores = await scoresOnUnseenPages(examples, count: numbers.count)
let honest = scores.filter { !$0.example.isScam }, scams = scores.filter(\.example.isScam)
let flagged = { (group: [(example: Example, score: Float)], limit: Float) in
    100 * Double(group.count { $0.example.caughtByRules || $0.score > limit }) / Double(group.count)
}
print("\(messages.count) messages, \(numbers.count) runs, \(honest.count) honest and \(scams.count) scams from real pages")
for share in [10.0, 15, 20, 25, 30] {
    guard let limit = honest.map(\.score).sorted().first(where: { flagged(honest, $0) <= share }) else { continue }
    print("honest \(Int(share))% flagged: scams \(Int(flagged(scams, limit).rounded()))% caught, limit \(limit)")
}
