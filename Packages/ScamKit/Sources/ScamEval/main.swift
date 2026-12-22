import Foundation
import ScamKit

/// Scores the detector against labelled messages.
/// Usage: swift run -c release ScamEval messages.jsonl [--show-errors]
struct Labelled: Decodable {
    let id: String
    let label: String
    let category: String
    let sender: String?
    let text: String
    let hard: Bool
}

let path = CommandLine.arguments[1]
let showErrors = CommandLine.arguments.contains("--show-errors")
let messages = try String(contentsOfFile: path, encoding: .utf8)
    .split(separator: "\n")
    .map { try JSONDecoder().decode(Labelled.self, from: Data($0.utf8)) }
let analyzer = TextAnalyzer()
let results = messages.map { ($0, analyzer.assess($0.text, sender: $0.sender)) }

func report(_ title: String, _ rows: [(Labelled, Assessment)]) {
    func count(_ label: String, _ verdict: Verdict) -> Int { rows.count { $0.0.label == label && $0.1.verdict == verdict } }
    print(title)
    for label in ["scam", "legit"] {
        let total = rows.count { $0.0.label == label }
        guard total > 0 else { continue }
        let caught = count(label, .scam) + count(label, .suspicious)
        print("  \(label): \(total) messages, scam \(count(label, .scam)), suspicious \(count(label, .suspicious)), nothing \(count(label, .nothingFound)), flagged \(caught * 100 / total)%")
    }
}

report("All", results)
report("Hard only", results.filter { $0.0.hard })
report("Easy only", results.filter { !$0.0.hard })

if showErrors {
    for (message, assessment) in results where (message.label == "scam") == (assessment.verdict == .nothingFound) {
        let signs = assessment.evidence.map(\.sign.rawValue).joined(separator: ",")
        print("\n[\(message.id) \(message.label) \(message.category)] \(assessment.verdict.rawValue) \(signs)\n\(message.text)")
    }
}
