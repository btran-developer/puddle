import Foundation

public struct Capture: Equatable, Identifiable, Sendable {
    public enum Kind: Equatable, Sendable { case screenshot, recording }

    public let path: String
    public let kind: Kind
    public let isKept: Bool
    /// When the file was made.
    public let taken: Date
    /// Nothing for a kept one, and for one that Puddle couldn't mark. Neither ever dries up.
    public let stamp: Stamp?
    /// The name of the pack it is in. There it stays.
    public let pack: String?
    public let pins: Pins?
    public let tie: Tie?

    public init(path: String, kind: Kind, isKept: Bool, taken: Date, stamp: Stamp?, pack: String? = nil, pins: Pins? = nil, tie: Tie? = nil) {
        self.path = path
        self.kind = kind
        self.isKept = isKept
        self.taken = taken
        self.stamp = stamp
        self.pack = pack
        self.pins = pins
        self.tie = tie
    }

    public var id: String { path }
    public var isInPuddle: Bool { !isKept && pack == nil }
    public var url: URL { URL(fileURLWithPath: path) }
    public var name: String { url.lastPathComponent }

    /// Whether it still has the name that macOS gave it, which says little more than the time. Only for what the list shows, so English is enough.
    public var hasDefaultName: Bool {
        ["Screenshot ", "Screen Recording ", "Screen Shot "].contains { start in
            guard name.hasPrefix(start) else { return false }
            let rest = name.dropFirst(start.count), date = rest.prefix(10).split(separator: "-", omittingEmptySubsequences: false)
            return date.map(\.count) == [4, 2, 2] && date.joined().allSatisfy(\.isNumber) && rest.dropFirst(10).hasPrefix(" at ")
        }
    }

    /// Whether it goes within a day.
    public func isOnLastDay(now: Date) -> Bool { daysLeft(now: now).map(Drying.stage) == .nearlyDry }

    /// In the middle of a sentence. macOS's own names say little more than the time, and are long.
    public var inWords: String {
        guard hasDefaultName else { return "“\(name)”" }
        return "the \(kind == .screenshot ? "screenshot" : "recording") from \(taken.formatted(.dateTime.month(.abbreviated).day().hour().minute()))"
    }

    public func daysLeft(now: Date) -> Int? { stamp.map { Drying.daysLeft($0, now: now) } }
}

/// Tells a capture from any other file.
public enum CaptureSign {
    static let pictures: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff", "tif", "gif", "bmp", "pdf"]
    static let movies: Set<String> = ["mov", "mp4", "m4v"]

    static func fileExtension(_ name: String) -> String { (name as NSString).pathExtension.lowercased() }

    /// What kind it could be, for files that somebody put into Puddle's own folders.
    public static func kind(name: String) -> Capture.Kind? {
        let type = fileExtension(name)
        return pictures.contains(type) ? .screenshot : movies.contains(type) ? .recording : nil
    }

    /// Whether macOS made it as a capture, for files anywhere else. Puddle moves nothing that this doesn't know.
    /// - Parameter isMarked: macOS notes on each capture that it is one, whatever its name or language.
    public static func made(name: String, isMarked: Bool) -> Capture.Kind? { isMarked ? kind(name: name) : nil }
}
