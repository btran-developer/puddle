import Foundation
import Testing
@testable import PuddleCore

let start = Date(timeIntervalSince1970: 1_800_000_000)
func after(days: Double) -> Date { start.addingTimeInterval(days * Drying.day) }

/// Stamps by a file's number, so that they follow it when it moves, as they do on a Mac.
final class Notes: StampKeeping, @unchecked Sendable {
    private let lock = NSLock()
    private var all: [Int: Stamp] = [:]
    private var visitors: Set<Int> = []
    var refuses = false

    private func number(_ path: String) -> Int? {
        ((try? FileManager.default.attributesOfItem(atPath: path))?[.systemFileNumber] as? NSNumber)?.intValue
    }
    func stamp(of path: String) -> Stamp? { lock.withLock { number(path).flatMap { all[$0] } } }
    func set(_ stamp: Stamp?, on path: String) -> Bool {
        lock.withLock {
            guard !refuses, let number = number(path) else { return false }
            all[number] = stamp
            visitors.insert(number)
            return true
        }
    }
    private var pinned: [Int: Data] = [:]
    func pins(of path: String) -> Data? { lock.withLock { number(path).flatMap { pinned[$0] } } }
    func setPins(_ data: Data?, on path: String) -> Bool {
        lock.withLock {
            guard !refuses, let number = number(path) else { return false }
            pinned[number] = data
            return true
        }
    }
    private var ties: [Int: Data] = [:]
    func tie(of path: String) -> Data? { lock.withLock { number(path).flatMap { ties[$0] } } }
    func setTie(_ data: Data?, on path: String) -> Bool {
        lock.withLock {
            guard !refuses, let number = number(path) else { return false }
            ties[number] = data
            return true
        }
    }
    func wasHere(_ path: String) -> Bool { lock.withLock { number(path).map(visitors.contains) ?? false } }
}

/// A Trash that is only a folder.
struct Bin: Trashing {
    let folder: String
    func trash(_ path: String) throws { try FileManager.default.moveItem(atPath: path, toPath: folder + "/" + (path as NSString).lastPathComponent) }
}

struct World {
    let root = NSTemporaryDirectory() + "puddle-" + UUID().uuidString
    let notes = Notes()
    let pond: Pond
    var desktop: String { root + "/Desktop" }
    var bin: String { root + "/Bin" }

    init() throws {
        pond = Pond(root: root + "/Puddle", stamps: notes, trash: Bin(folder: root + "/Bin"))
        try pond.prepare()
        for folder in [desktop, bin] { try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true) }
    }

    @discardableResult
    func make(_ name: String, in folder: String, holding text: String = "x") throws -> String {
        try Data(text.utf8).write(to: URL(fileURLWithPath: folder + "/" + name))
        return folder + "/" + name
    }
    func names(_ folder: String) -> [String] { ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).sorted() }
    func text(_ path: String) -> String? { FileManager.default.contents(atPath: path).map { String(decoding: $0, as: UTF8.self) } }
    func remove() { try? FileManager.default.removeItem(atPath: root) }
}
