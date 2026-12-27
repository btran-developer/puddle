// swift-tools-version: 6.2
import PackageDescription

var targets: [Target] = [
    // The rules. Nothing from macOS goes in, so they can be tested anywhere.
    .target(name: "PuddleCore"),
    // What agents run, inside the app as Contents/Helpers/puddle. Not called that here, because a Mac takes "puddle" and "Puddle" for one name.
    .executableTarget(name: "PuddleCommand", dependencies: ["PuddleCore"]),
    .testTarget(name: "PuddleCoreTests", dependencies: ["PuddleCore"]),
]
#if os(macOS)
targets.append(.executableTarget(name: "Puddle", dependencies: ["PuddleCore"], swiftSettings: [.defaultIsolation(MainActor.self)]))
#endif

let package = Package(name: "Puddle", platforms: [.macOS(.v26)], targets: targets, swiftLanguageModes: [.v6])
