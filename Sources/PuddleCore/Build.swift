import Foundation

/// Which Puddle this is, so that somebody with a release and test builds on one Mac can tell which one is running.
public struct Build: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// Made by `scripts/ship.sh` to be shared. Also a draft that isn't published yet: it is the very same app.
        case release
        /// Made by `scripts/build.sh` or for a rehearsal, to try something.
        case test
        /// The same with `--test`, which shares nothing with a person's own Puddle.
        case apart
    }

    public let version: String
    public let kind: Kind
    /// The commit it was made from. Nothing in builds from before 0.5.0, or without git.
    public let commit: String?
    /// Whether something wasn't committed when it was made.
    public let hasChanges: Bool
    public let made: Date?

    /// - Parameter info: the app's `Info.plist`, where `scripts/build.sh` writes these.
    public init(info: [String: Any]) {
        version = info["CFBundleShortVersionString"] as? String ?? "?"
        commit = info["PuddleCommit"] as? String
        hasChanges = info["PuddleHasChanges"] as? Bool ?? false
        made = info["PuddleMade"] as? Date
        if info["CFBundleIdentifier"] as? String == TestCopy.identifier {
            kind = .apart
        } else {
            // Only a release knows where to look for the next one. A rehearsal looks on this Mac.
            kind = (info["SUFeedURL"] as? String)?.hasPrefix("https://") == true ? .release : .test
        }
    }

    public var isRelease: Bool { kind == .release }

    /// "0.4.0", or "0.4.0, Test Build". Short enough for a menu.
    public var name: String { isRelease ? version : version + ", Test Build" }

    /// What that means for somebody who uses it.
    public var meaning: String {
        switch kind {
        case .release: "Made to be shared. Puddle can update it."
        case .test: "Made to try something. It is never updated, and uses the same captures and settings as your own Puddle."
        case .apart: "Made to try something. It is never updated, and has captures and settings of its own."
        }
    }

    public var source: String? { commit.map { hasChanges ? "\($0), with changes" : $0 } }
}
