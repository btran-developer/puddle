// swift-tools-version: 6.2
import PackageDescription

var targets: [Target] = [
    // The rules. Nothing from macOS goes in, so they can be tested anywhere.
    .target(name: "PuddleCore"),
    // What agents run, inside the app as Contents/Helpers/puddle. Not called that here, because a Mac takes "puddle" and "Puddle" for one name.
    .executableTarget(name: "PuddleCommand", dependencies: ["PuddleCore"]),
    .testTarget(name: "PuddleCoreTests", dependencies: ["PuddleCore"]),
]
var dependencies: [Package.Dependency] = []
#if os(macOS)
// The only outside code: it keeps the app up to date. This is 2.11.1, named by its commit, so that a build can never pick up anything else.
dependencies.append(.package(url: "https://github.com/sparkle-project/Sparkle", revision: "7653e0fd5fedeac1951de8059ca891396f8b808c"))
targets.append(.executableTarget(
    name: "Puddle", dependencies: ["PuddleCore", .product(name: "Sparkle", package: "Sparkle")], swiftSettings: [.defaultIsolation(MainActor.self)],
    // Where scripts/build.sh puts Sparkle.
    linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@loader_path/../Frameworks"])]))
#endif

let package = Package(name: "Puddle", platforms: [.macOS(.v26)], dependencies: dependencies, targets: targets, swiftLanguageModes: [.v6])
