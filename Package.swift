// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MJournal",
    platforms: [.macOS(.v13), .iOS(.v17)],
    targets: [
        .target(name: "MJournalCore", path: "app", exclude: ["UI", "MJournalApp.swift", "Assets.xcassets"]),
        .testTarget(name: "CoreTests", dependencies: ["MJournalCore"], path: "tests/Core")
    ]
)
