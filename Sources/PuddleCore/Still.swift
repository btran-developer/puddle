import Foundation

/// One picture out of a recording. Agents see pictures, not movies, and a teammate can read a page faster than watch one.
public struct Still: Equatable, Sendable {
    public let path: String
    public let seconds: Double

    public init(path: String, seconds: Double) { (self.path, self.seconds) = (path, seconds) }

    public var clock: String { Self.clock(seconds) }

    public static func clock(_ seconds: Double) -> String {
        let whole = Int(max(0, seconds))
        return "\(whole / 60):" + (whole % 60 < 10 ? "0" : "") + "\(whole % 60)"
    }

    /// Small enough for agents to read cheaply, large enough for the words in it.
    public static let longestSide = 1280
    public static let most = 6

    /// When to look into a recording: twice a second in a short one, further apart in a long one. Never at the very end, where some movies have no picture.
    public static func moments(duration: Double) -> [Double] {
        guard duration.isFinite, duration > 0 else { return [] }
        let count = min(60, max(1, Int(duration * 2)))
        return (0..<count).map { duration * Double($0) / Double(count) }
    }

    /// Picks the pictures that show the most different things, in order. The first is always one of them.
    /// - Parameter looks: each picture made tiny, as grays, all of one size.
    public static func choose(_ looks: [[UInt8]], most: Int = Still.most) -> [Int] {
        guard !looks.isEmpty, most > 0 else { return [] }
        var chosen = [0]
        var nearest = looks.map { difference($0, looks[0]) }
        while chosen.count < most, let next = nearest.indices.max(by: { nearest[$0] < nearest[$1] }), nearest[next] > leastDifference {
            chosen.append(next)
            for index in looks.indices { nearest[index] = min(nearest[index], difference(looks[index], looks[next])) }
        }
        return chosen.sorted()
    }

    /// Less than this is a pointer that moved or a cursor that blinks.
    static let leastDifference = 0.004

    /// How much of the picture is clearly different, from 0 to 1.
    static func difference(_ one: [UInt8], _ other: [UInt8]) -> Double {
        guard one.count == other.count, !one.isEmpty else { return 1 }
        return Double(zip(one, other).count { abs(Int($0) - Int($1)) > 24 }) / Double(one.count)
    }
}
