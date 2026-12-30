import Foundation

/// A spot in a picture, and what somebody has to say about it.
public struct Pin: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    /// From 0 at the left to 1 at the right, so that the size of the picture doesn't matter.
    public private(set) var x: Double
    /// From 0 at the top to 1 at the bottom.
    public private(set) var y: Double
    public var text: String

    public init(id: UUID = UUID(), x: Double, y: Double, text: String = "") {
        (self.id, self.x, self.y, self.text) = (id, Self.inside(x), Self.inside(y), text)
    }

    public mutating func move(x: Double, y: Double) { (self.x, self.y) = (Self.inside(x), Self.inside(y)) }

    private static func inside(_ number: Double) -> Double { number.isFinite ? min(1, max(0, number)) : 0.5 }

    /// On one line, since each is one line for an agent.
    public var plain: String { text.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}

/// All pins of one picture, in the order of their numbers. They stay with the file, like its stamp.
public struct Pins: Codable, Equatable, Sendable {
    public let list: [Pin]
    public let changed: Date

    public static let most = 50
    static let longestText = 1000

    /// Leaves out pins that say nothing. Nothing is left without any other.
    public init?(_ pins: [Pin], changed: Date) {
        list = pins.filter { !$0.plain.isEmpty }.prefix(Self.most).map { Pin(id: $0.id, x: $0.x, y: $0.y, text: String($0.plain.prefix(Self.longestText))) }
        self.changed = changed
        if list.isEmpty { return nil }
    }

    public var data: Data? { try? JSONEncoder().encode(self) }

    /// Nothing for something that another program or a later Puddle wrote there.
    public init?(data: Data) {
        guard let found = try? JSONDecoder().decode(Pins.self, from: data) else { return nil }
        self.init(found.list, changed: found.changed)
    }

    public var summary: String { list.count == 1 ? "1 pinned note" : "\(list.count) pinned notes" }

    /// - Parameter picture: its size makes the positions exact.
    func lines(_ picture: MarkedPicture?) -> [String] {
        func percent(_ share: Double) -> Int { Int((share * 100).rounded()) }
        var lines: [String] = []
        if let picture {
            lines.append("With the numbers drawn in: \(picture.path)")
            lines.append("\(summary), in pixels from the top left of \(picture.width) x \(picture.height):")
        } else { lines.append("\(summary):") }
        for (pin, number) in zip(list, 1...) {
            let share = "\(percent(pin.x))% across, \(percent(pin.y))% down"
            let place = picture.map { "\(Int((pin.x * Double($0.width)).rounded())), \(Int((pin.y * Double($0.height)).rounded())) (\(share))" } ?? share
            lines.append("\(number). At \(place): \(pin.text)")
        }
        return lines
    }
}

/// A copy of a picture with the numbers drawn in, and the size of the picture itself.
public struct MarkedPicture: Equatable, Sendable {
    public let path: String
    public let width: Int
    public let height: Int

    public init(path: String, width: Int, height: Int) { (self.path, self.width, self.height) = (path, width, height) }
}

extension Capture {
    /// A recording has no one place to point at.
    public var takesPins: Bool { kind == .screenshot }

    /// For agents: the picture and what is pinned to it.
    public func pinText(marked: MarkedPicture?) -> String {
        (["# \(name)", "File: \(path)"] + (pins?.lines(marked) ?? ["Nothing is pinned to it."])).joined(separator: "\n")
    }
}

extension Pond {
    public enum PinProblem: Error, Equatable, LocalizedError {
        case gone, notWritten

        public var errorDescription: String? {
            switch self {
            case .gone: "This capture isn't in Puddle any more, so the notes can't be saved."
            case .notWritten: "The notes can't be saved on this disk."
            }
        }
    }

    func pins(of path: String) -> Pins? { stamps.pins(of: path).flatMap(Pins.init(data:)) }

    /// - Parameter pins: all of them. Those that say nothing are left out.
    public func setPins(_ pins: [Pin], on path: String, now: Date) throws {
        let path = own(path)
        guard path.hasPrefix(root + "/"), FileManager.default.fileExists(atPath: path) else { throw PinProblem.gone }
        let new = Pins(pins, changed: now), old = self.pins(of: path)
        // The same ones again must not make them the newest.
        guard new?.list != old?.list else { return }
        guard stamps.setPins(new?.data, on: path) else { throw PinProblem.notWritten }
    }
}
