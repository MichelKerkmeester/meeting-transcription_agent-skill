// swift-tools-version: 5.9
// ───────────────────────────────────────────────────────────────
// MODULE: Package
// ───────────────────────────────────────────────────────────────
import PackageDescription

let package = Package(
    name: "AIElementsSwift",
    platforms: [.macOS("14.2"), .iOS(.v17)],
    products: [.library(name: "AIElementsSwift", targets: ["AIElementsSwift"])],
    targets: [
        .target(name: "AIElementsSwift", path: "sources/ai-elements-swift", exclude: ["README.md"], resources: [.copy("resources")]),
        .testTarget(name: "AIElementsSwiftTests", dependencies: ["AIElementsSwift"], path: "tests/ai-elements-swift-tests", exclude: ["README.md"])
    ]
)
