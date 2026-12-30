import Foundation

/// A file as it is right now in the folder where macOS saves captures.
public struct Found: Equatable, Sendable {
    public let path: String
    public let kind: Capture.Kind
    public let made: Date
    public let modified: Date
    public let size: Int64

    public init(path: String, kind: Capture.Kind, made: Date, modified: Date, size: Int64) {
        self.path = path
        self.kind = kind
        self.made = made
        self.modified = modified
        self.size = size
    }
}

/// Decides which captures to pick up now. Those from before Puddle was turned on wait until somebody asks for them.
public struct Collector: Sendable {
    /// A file has to stay as it is for this long, so that a recording isn't moved while it is still being written.
    public static let settling: TimeInterval = 2
    /// An empty file that stays empty for this long is left to the ordinary looks, or Puddle would look every second for good.
    static let patience: TimeInterval = 60

    private struct Sighting: Equatable { let size: Int64, modified: Date }
    private var last: [String: (sighting: Sighting, since: Date)] = [:]

    public init() {}

    public struct Answer: Equatable, Sendable {
        public var ready: [Found] = []
        /// Look again soon.
        public var isWaiting = false
        /// From before Puddle was turned on.
        public var older: [Found] = []
    }

    public mutating func look(at found: [Found], turnedOn: Date, now: Date) -> Answer {
        var answer = Answer(), seen: [String: (sighting: Sighting, since: Date)] = [:]
        for file in found.sorted(by: { ($0.made, $0.path) < ($1.made, $1.path) }) {
            guard file.made >= turnedOn else { answer.older.append(file); continue }
            let sighting = Sighting(size: file.size, modified: file.modified)
            let before = last[file.path]
            let since = before?.sighting == sighting ? min(before!.since, now) : now
            if file.size > 0, before != nil, now.timeIntervalSince(since) >= Self.settling {
                answer.ready.append(file)
            } else if file.size > 0 || now.timeIntervalSince(since) < Self.patience {
                answer.isWaiting = true
            }
            seen[file.path] = (sighting, since)
        }
        last = seen
        return answer
    }
}

/// Where macOS saves captures.
public enum SaveFolder {
    /// - Parameter setting: `location` of `com.apple.screencapture`. Without a folder there, macOS uses the Desktop.
    public static func path(setting: String?, home: String) -> String {
        if let setting, !setting.isEmpty {
            let path = setting.hasPrefix("~/") ? home + setting.dropFirst() : setting
            var isFolder: ObjCBool = false
            if path.hasPrefix("/"), FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue {
                return URL(fileURLWithPath: path).standardizedFileURL.path
            }
        }
        return home + "/Desktop"
    }
}
