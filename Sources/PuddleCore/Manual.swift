import Foundation

/// The user manual, `docs/manual.md`, for people and for agents that answer their questions. Each app carries the one for its own version.
public enum Manual {
    /// The newest one, as plain text. It can be ahead of the version somebody has.
    public static let page = "https://raw.githubusercontent.com/btran-developer/puddle/main/docs/manual.md"

    /// For the browser. - Parameter release: the version that somebody has. Nothing for a copy that was built, which has no page of its own.
    public static func page(release: String?) -> URL {
        URL(string: "https://github.com/btran-developer/puddle/blob/\(release.map { "v" + $0 } ?? "main")/docs/manual.md")!
    }

    /// Read from the app itself, so it needs neither an open Puddle nor anybody's permission.
    /// - Parameter executable: `Puddle.app/Contents/Helpers/puddle`, or a link to it.
    public static func text(beside executable: String) -> String? {
        let contents = URL(fileURLWithPath: executable).resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent()
        return FileManager.default.contents(atPath: contents.path + "/Resources/Manual.md").map { String(decoding: $0, as: UTF8.self) }
    }
}
