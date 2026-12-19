// swift-tools-version:6.0
import PackageDescription

// A consumer of Glamor (GL86): a small Mac app that depends on the library by path, the way an app that adopts Glamor does,
// and uses only its public API. scripts/release-gate.sh builds it on the release candidate and runs its self-check.
// It sits outside the root package's targets, so `swift test` at the root never sees it.
// Swift 6 language mode on purpose: a real consumer is not on the library's own Swift 5 mode.
let package = Package(
    name: "GlamorConsumer",
    platforms: [.macOS(.v15)],
    dependencies: [
        // Named, because SwiftPM names a path package after its folder, and a checkout or a worktree can have any folder name.
        .package(name: "Glamor", path: "../.."),
    ],
    targets: [
        .executableTarget(name: "GlamorConsumer", dependencies: [.product(name: "Glamor", package: "Glamor")]),
    ]
)
