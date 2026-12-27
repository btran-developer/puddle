import Foundation

/// What Puddle remembers about one capture that isn't kept.
public struct Stamp: Equatable, Sendable, Codable {
    /// When it came into the puddle, not when it was taken: an old screenshot tidied from the desktop gets its full time, too.
    public var arrived: Date
    /// When Puddle first said that it is nearly dry.
    public var warned: Date?

    public init(arrived: Date, warned: Date? = nil) {
        self.arrived = arrived
        self.warned = warned
    }
}

/// How long a capture stays, and when it goes to the Trash.
public enum Drying {
    public static let day: TimeInterval = 86_400
    public static let days = 7

    public enum Stage: Equatable, Sendable { case full, shrinking, nearlyDry }

    /// Nothing goes without a day's warning, also when the Mac was asleep for the whole week.
    public static func dries(_ stamp: Stamp, now: Date) -> Date {
        let planned = min(stamp.arrived, now).addingTimeInterval(Double(days) * day)
        // A clock that was wrong and got mended can leave a warning in the future. That one doesn't count.
        let warned = stamp.warned.map { min($0, now) } ?? now
        return max(planned, warned.addingTimeInterval(day))
    }

    public static func needsWarning(_ stamp: Stamp, now: Date) -> Bool {
        stamp.warned == nil && now.timeIntervalSince(stamp.arrived) >= Double(days - 1) * day
    }

    public static func isDue(_ stamp: Stamp, now: Date) -> Bool {
        stamp.warned != nil && now >= dries(stamp, now: now)
    }

    /// Whole days, counted up: something that goes in an hour has 1 day left, never 0.
    public static func daysLeft(_ stamp: Stamp, now: Date) -> Int {
        max(1, Int((dries(stamp, now: now).timeIntervalSince(now) / day).rounded(.up)))
    }

    public static func stage(daysLeft: Int) -> Stage {
        daysLeft <= 1 ? .nearlyDry : daysLeft <= 4 ? .shrinking : .full
    }
}
