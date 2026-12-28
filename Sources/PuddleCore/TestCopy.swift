import Foundation

/// A Puddle that shares nothing with a person's own one, so that a real agent can try it. `scripts/build.sh --test` makes it.
/// The app and the `puddle` command both know it by the identifier of the app they are in. Nothing an agent sets can change that.
public struct TestCopy: Equatable, Sendable {
    public static let identifier = "dev.btran.puddle.test"

    /// Everything that it keeps, in a folder beside the app.
    public let data: String

    public var desk: String { data + "/desk" }
    public var pond: String { data + "/Puddle" }
    /// Stands in for the folder that macOS saves captures in.
    public var desktop: String { data + "/Desktop" }
    public var bin: String { data + "/Bin" }
    public var scratch: String { data + "/scratch" }
    /// For what goes into a home folder.
    public var home: String { data + "/home" }
    public var words: String { data + "/words.json" }

    /// Nothing in a person's own Puddle.
    public static let current = Bundle.main.executablePath.flatMap(TestCopy.init(executable:))

    /// - Parameter executable: `Puddle.app/Contents/MacOS/Puddle` or `Puddle.app/Contents/Helpers/puddle`.
    public init?(executable: String) {
        let contents = URL(fileURLWithPath: executable).resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent()
        guard contents.lastPathComponent == "Contents", let info = FileManager.default.contents(atPath: contents.path + "/Info.plist"),
            let about = try? PropertyListSerialization.propertyList(from: info, format: nil) as? [String: Any],
            about["CFBundleIdentifier"] as? String == Self.identifier
        else { return nil }
        data = contents.deletingLastPathComponent().deletingLastPathComponent().path + "/data"
    }

    /// Made before the first look, because the desk alone would not make the folder around it.
    public func prepare() throws {
        for folder in [desktop, bin, home] { try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true) }
    }
}
