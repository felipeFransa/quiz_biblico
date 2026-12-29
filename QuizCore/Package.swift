// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "QuizCore",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "QuizCore", targets: ["QuizCore"])],
    targets: [
        .target(name: "QuizCore", resources: [.process("Resources")]),
        .testTarget(name: "QuizCoreTests", dependencies: ["QuizCore"]),
    ]
)
