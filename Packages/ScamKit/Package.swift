// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ScamKit",
    defaultLocalization: "zh-Hant",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "ScamKit", targets: ["ScamKit"])],
    targets: [
        .target(name: "ScamKit", resources: [.process("Resources")]),
        .executableTarget(name: "ScamEval", dependencies: ["ScamKit"]),
        .executableTarget(name: "ScamTrain", dependencies: ["ScamKit"]),
        .testTarget(name: "ScamKitTests", dependencies: ["ScamKit"], resources: [.copy("messages.jsonl"), .copy("twse.json"), .copy("daily.json"), .copy("feed.json")]),
    ]
)
