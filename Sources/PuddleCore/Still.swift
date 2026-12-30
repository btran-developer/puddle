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
    public static func moments(duration: Double, most: Int = 60) -> [Double] {
        guard duration.isFinite, duration > 0 else { return [] }
        let count = min(most, max(1, Int(duration * 2)))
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

    public static let mostSteps = 12
    /// Looks closer than for a pack, because here somebody wants to see every step.
    public static let mostStepMoments = 120

    /// One picture for each time the screen really changed, in order, also when it went back to what it was. The first is always one of them.
    /// - Parameter looks: each picture made tiny, as grays, all of one size.
    /// - Parameter most: With more changes than this, only the largest count.
    public static func steps(_ looks: [[UInt8]], most: Int = Still.mostSteps) -> [Int] {
        guard !looks.isEmpty, most > 0 else { return [] }
        var steps: [(index: Int, change: Double)] = []
        var last = looks[0], waited = 0
        for index in looks.indices.dropFirst() {
            let change = difference(looks[index], last)
            guard change > leastDifference else { waited = 0; continue }
            // In the middle of an animation, the picture after it says more. But what was there only for a moment counts, too, and a movie never comes to rest.
            if waited < 2, index + 1 < looks.count, difference(looks[index + 1], looks[index]) > leastDifference, difference(looks[index + 1], last) > leastDifference {
                waited += 1
                continue
            }
            steps.append((index, change))
            (last, waited) = (looks[index], 0)
        }
        let largest = steps.sorted { ($0.change, $1.index) > ($1.change, $0.index) }.prefix(most - 1)
        return [0] + largest.map(\.index).sorted()
    }

    /// Less than this is a pointer that moved or a cursor that blinks.
    static let leastDifference = 0.004

    /// How much of the picture is clearly different, from 0 to 1.
    static func difference(_ one: [UInt8], _ other: [UInt8]) -> Double {
        guard one.count == other.count, !one.isEmpty else { return 1 }
        return Double(zip(one, other).count { abs(Int($0) - Int($1)) > 24 }) / Double(one.count)
    }
}

extension Capture {
    /// For agents: where the recording is, and a picture for each step in it.
    /// - Parameter isAll: whether somebody left none of them out.
    public func stepText(_ stills: [Still], isAll: Bool = true) -> String {
        var lines = ["Recording: \(path)"] + stills.map { "Still at \($0.clock): \($0.path)" }
        if isAll, stills.count == 1 { lines.append("Nothing else changed enough to see.") }
        if isAll, stills.count >= Still.mostSteps { lines.append("These are the \(Still.mostSteps) largest changes. There may be more.") }
        return lines.joined(separator: "\n")
    }
}
