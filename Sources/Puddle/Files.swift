import Foundation
import PuddleCore

/// Notes on files, as extended attributes: they stay when a file is renamed, moved or copied, and nothing else has to be kept in step.
nonisolated struct FileStamps: StampKeeping {
    static let attribute = "dev.btran.puddle.stamp"
    /// In place of the dates, once a file is kept.
    private static let keptMark = "kept"

    /// "1 <arrived> [<warned>]", in seconds since 1970, or "1 kept".
    static func text(_ stamp: Stamp?) -> String {
        guard let stamp else { return "1 " + keptMark }
        return (["1", String(stamp.arrived.timeIntervalSince1970)] + (stamp.warned.map { [String($0.timeIntervalSince1970)] } ?? [])).joined(separator: " ")
    }

    static func stamp(_ text: String) -> Stamp? {
        let parts = text.split(separator: " ")
        guard parts.count >= 2, parts[0] == "1", let arrived = Double(parts[1]), arrived.isFinite else { return nil }
        let warned = parts.count > 2 ? Double(parts[2]) : nil
        return Stamp(arrived: Date(timeIntervalSince1970: arrived), warned: warned.map { Date(timeIntervalSince1970: $0) })
    }

    func stamp(of path: String) -> Stamp? { Attribute.read(Self.attribute, of: path).flatMap { Self.stamp(String(decoding: $0, as: UTF8.self)) } }

    func set(_ stamp: Stamp?, on path: String) -> Bool { Attribute.write(Data(Self.text(stamp).utf8), Self.attribute, on: path) }

    func wasHere(_ path: String) -> Bool { Attribute.exists(Self.attribute, on: path) }

    private static let pinsAttribute = "dev.btran.puddle.pins"
    private static let tieAttribute = "dev.btran.puddle.tie"

    func pins(of path: String) -> Data? { Attribute.read(Self.pinsAttribute, of: path) }

    func setPins(_ data: Data?, on path: String) -> Bool {
        if let data { Attribute.write(data, Self.pinsAttribute, on: path) } else { Attribute.remove(Self.pinsAttribute, from: path) }
    }

    func tie(of path: String) -> Data? { Attribute.read(Self.tieAttribute, of: path) }

    func setTie(_ data: Data?, on path: String) -> Bool {
        if let data { Attribute.write(data, Self.tieAttribute, on: path) } else { Attribute.remove(Self.tieAttribute, from: path) }
    }
}

nonisolated enum Attribute {
    /// macOS leaves the first on a screenshot and the second on a recording, never both.
    static let screenshot = "com.apple.metadata:kMDItemIsScreenCapture"
    static let recording = "com.apple.metadata:kMDItemIsScreenRecording"

    static func isCapture(_ path: String) -> Bool { exists(screenshot, on: path) || exists(recording, on: path) }

    static func exists(_ name: String, on path: String) -> Bool { getxattr(path, name, nil, 0, 0, XATTR_NOFOLLOW) >= 0 }

    static func read(_ name: String, of path: String) -> Data? {
        let size = getxattr(path, name, nil, 0, 0, XATTR_NOFOLLOW)
        // No note of Puddle's is anywhere near this long.
        guard size >= 0, size <= 1_000_000 else { return nil }
        var bytes = [UInt8](repeating: 0, count: size)
        let count = getxattr(path, name, &bytes, size, 0, XATTR_NOFOLLOW)
        return count >= 0 ? Data(bytes.prefix(count)) : nil
    }

    static func write(_ data: Data, _ name: String, on path: String) -> Bool {
        data.withUnsafeBytes { setxattr(path, name, $0.baseAddress, $0.count, 0, XATTR_NOFOLLOW) } == 0
    }

    /// Returns whether it is gone, also when it was never there.
    static func remove(_ name: String, from path: String) -> Bool { removexattr(path, name, XATTR_NOFOLLOW) == 0 || errno == ENOATTR }
}

nonisolated struct MacTrash: Trashing {
    func trash(_ path: String) throws { try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil) }
}

/// Does everything that touches the disk, one thing at a time and never on the main thread.
actor Keeper {
    struct Look: Sendable {
        /// Those in packs, too.
        var captures: [Capture] = []
        var packs: [Pack] = []
        var sawPacks = false
        /// Whether every folder could be read. Otherwise a capture that is missing here may still be there.
        var isWhole: Bool { sawPacks && packs.allSatisfy(\.isRead) }
        /// What it was asked to collect in.
        var collecting: String?
        /// Captures from before Puddle was turned on, still where macOS saved them.
        var older: [String] = []
        var source = ""
        var isWaiting = false
        var warned = 0
        var dried = 0
        var problems: [String] = []
        /// macOS doesn't let Puddle read the folder that captures are saved in.
        var isLockedOut = false

        func without(_ paths: Set<String>) -> Look {
            var look = self
            look.captures.removeAll { capture in paths.contains { capture.path == $0 || capture.path.hasPrefix($0 + "/") } }
            look.packs = packs.filter { !paths.contains($0.path) }.map { $0.without(paths) }
            return look
        }
    }

    private let pond: Pond
    private let home: String
    private let fixedSource: String?
    private var collector = Collector()

    init(pond: Pond, home: String = NSHomeDirectory(), source: String? = nil) {
        self.pond = pond
        fixedSource = source
        self.home = home
    }

    private func source() -> String {
        fixedSource ?? SaveFolder.path(setting: UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location"), home: home)
    }

    /// - Parameter turnedOn: Nothing while Puddle doesn't catch. Then it doesn't look at the folder at all, so macOS doesn't ask about it.
    /// - Parameter collecting: the pack that new captures go into.
    func look(turnedOn: Date?, isPaused: Bool, collecting: String?) -> Look {
        var look = Look()
        look.collecting = collecting
        let now = Date()
        look.source = source()
        do { try pond.prepare() } catch {
            look.problems.append("Puddle can't make its folder in Pictures: \(error.localizedDescription)")
            return look
        }
        if let turnedOn { collect(into: &look, turnedOn: turnedOn, isPaused: isPaused, collecting: collecting, now: now) }
        do {
            let tended = try pond.tend(now: now)
            look.warned = tended.warned.count
            look.dried = tended.dried.count
            if !tended.failed.isEmpty { look.problems.append("Could not move to the Trash: \(tended.failed.joined(separator: ", "))") }
            look.captures = try pond.look(now: now)
            look.packs = try pond.lookAtPacks()
            look.sawPacks = true
            look.captures += look.packs.flatMap(\.captures)
        } catch { look.problems.append("Puddle can't read its folder: \(error.localizedDescription)") }
        return look
    }

    private func collect(into look: inout Look, turnedOn: Date, isPaused: Bool, collecting: String?, now: Date) {
        let found: [Found]
        do { found = try pond.found(in: look.source) { Attribute.isCapture($0) } } catch {
            look.isLockedOut = true
            return
        }
        let answer = collector.look(at: found, turnedOn: turnedOn, now: now)
        look.older = answer.older.map(\.path)
        guard !isPaused else { return }
        look.isWaiting = answer.isWaiting
        for file in answer.ready {
            do {
                // The pack can be gone since. Then the capture belongs in the puddle.
                do { if let collecting { try pond.add(file.path, toPack: collecting); continue } } catch Pond.PackProblem.gone {}
                try pond.add(file.path, now: now)
            } catch {
                look.problems.append("Could not move \((file.path as NSString).lastPathComponent): \(error.localizedDescription)")
            }
        }
    }

    func addCopy(of path: String) throws -> String { try pond.addCopy(of: path, now: Date()) }

    func addCopy(of path: String, toPack pack: String, note: String?) throws -> String { try pond.addCopy(of: path, toPack: pack, note: note) }
    /// Returns what went wrong.
    func savePins(_ pins: [Pin], on path: String) -> String? {
        do { try pond.setPins(pins, on: path, now: Date()) } catch { return error.localizedDescription }
        return nil
    }

    func addFix(_ path: String, for before: String, note: String?) throws -> String { try pond.addFix(path, for: before, note: note, now: Date()) }

    func startPack(_ name: String) throws -> String { try pond.startPack(name) }

    /// Returns what went wrong, or how to take it back.
    func moving(_ path: String, _ change: @Sendable (Pond, String) throws -> String) -> (move: Move?, problem: String?) {
        do { return (try pond.moving(path, change), nil) } catch { return (nil, "\((path as NSString).lastPathComponent): \(error.localizedDescription)") }
    }

    /// Runs one change after another. Returns what went wrong.
    func change(_ paths: [String], _ change: @Sendable (Pond, String) throws -> Void) -> String? {
        var problems: [String] = []
        for path in paths {
            do { try change(pond, path) } catch { problems.append("\((path as NSString).lastPathComponent): \(error.localizedDescription)") }
        }
        return problems.isEmpty ? nil : problems.joined(separator: "\n")
    }
}
