import Foundation

/// Keeps a stamp with its file, so that it stays when the file is renamed or moved.
public protocol StampKeeping: Sendable {
    func stamp(of path: String) -> Stamp?
    /// Returns whether it is really there now.
    func set(_ stamp: Stamp?, on path: String) -> Bool
    /// Whether it was ever here, kept ones and copies included.
    func wasHere(_ path: String) -> Bool
    /// What is pinned to a picture, as `Pins` wrote it.
    func pins(of path: String) -> Data?
    /// Returns whether it is really there now, or really gone.
    func setPins(_ data: Data?, on path: String) -> Bool
    /// What ties a picture to another, as `Tie` wrote it.
    func tie(of path: String) -> Data?
    func setTie(_ data: Data?, on path: String) -> Bool
}

public protocol Trashing: Sendable {
    func trash(_ path: String) throws
}

/// Puddle's folder: `Captures` dries up, `Kept` and `Packs` don't. The files are the only record, so whatever somebody moves in Finder or FXer counts.
public struct Pond: Sendable {
    public let root: String
    let stamps: any StampKeeping
    let trash: any Trashing

    public init(root: String, stamps: any StampKeeping, trash: any Trashing) {
        self.root = root
        self.stamps = stamps
        self.trash = trash
    }

    /// The same place as Puddle names it, below `root`. macOS and agents can name it another way when a folder on the way is a link, such as Pictures on another disk.
    /// A path from somewhere else stays as it is.
    public func own(_ path: String) -> String {
        if path == root || path.hasPrefix(root + "/") { return path }
        // The longest first, because each of these can be a link, too.
        for folder in [captures, kept, packs, root] {
            guard let real = Self.real(folder) else { continue }
            if path == real || path.hasPrefix(real + "/") { return folder + path.dropFirst(real.count) }
        }
        return path
    }

    /// Without links. Not `resolvingSymlinksInPath`, which leaves out /private, while macOS names an open file with it.
    private static func real(_ path: String) -> String? {
        var bytes = [CChar](repeating: 0, count: Int(PATH_MAX) + 1)
        guard realpath(path, &bytes) != nil else { return nil }
        return String(decoding: bytes.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }

    public var captures: String { root + "/Captures" }
    public var kept: String { root + "/Kept" }

    public func prepare() throws {
        for folder in [captures, kept] { try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true) }
    }

    // MARK: Looking

    /// Everything here, newest first. Gives a stamp to what somebody put into `Captures`, and takes it from what was moved to `Kept`.
    public func look(now: Date) throws -> [Capture] {
        let drying = try files(in: captures).map { file in
            Capture(path: file.path, kind: file.kind, isKept: false, taken: file.made, stamp: stamped(file.path, now: now), pins: pins(of: file.path), tie: tie(of: file.path))
        }
        let safe = try files(in: kept).map { file in
            if stamps.stamp(of: file.path) != nil { _ = stamps.set(nil, on: file.path) }
            return Capture(path: file.path, kind: file.kind, isKept: true, taken: file.made, stamp: nil, pins: pins(of: file.path), tie: tie(of: file.path))
        }
        return (drying + safe).sorted { ($0.taken, $0.path) > ($1.taken, $1.path) }
    }

    /// One that can't be marked has no stamp, and stays for good: better a file too many than one that was needed.
    private func stamped(_ path: String, now: Date) -> Stamp? {
        if let stamp = stamps.stamp(of: path) { return stamp }
        let new = Stamp(arrived: now)
        return stamps.set(new, on: path) ? new : nil
    }

    private func files(in folder: String) throws -> [Found] {
        try Self.files(in: folder) { CaptureSign.kind(name: $0) }
    }

    /// Plain pictures and movies that `kind` recognises, by their path. No links, folders or hidden files.
    public static func files(in folder: String, kind: (_ path: String) -> Capture.Kind?) throws -> [Found] {
        try FileManager.default.contentsOfDirectory(atPath: folder).compactMap { name in
            let path = folder + "/" + name
            // By name first: a Desktop can hold thousands of other files, and asking the disk about each is slow.
            guard !name.hasPrefix("."), CaptureSign.kind(name: name) != nil, let about = try? FileManager.default.attributesOfItem(atPath: path),
                about[.type] as? FileAttributeType == .typeRegular, let kind = kind(path)
            else { return nil }
            let modified = about[.modificationDate] as? Date ?? .distantPast
            return Found(
                path: path, kind: kind, made: about[.creationDate] as? Date ?? modified, modified: modified,
                size: (about[.size] as? NSNumber)?.int64Value ?? 0)
        }
    }

    /// Captures that macOS saved in a folder. One that was dragged out of the puddle is there on purpose, so it is not caught again.
    public func found(in folder: String, isMarked: (_ path: String) -> Bool) throws -> [Found] {
        let own = own(folder)
        guard own != captures, own != kept, own != packs, !own.hasPrefix(packs + "/") else { return [] }
        return try Self.files(in: folder) { path in
            let name = (path as NSString).lastPathComponent
            guard let kind = CaptureSign.made(name: name, isMarked: isMarked(path)) else { return nil }
            return stamps.wasHere(path) ? nil : kind
        }
    }

    // MARK: Changing

    /// Moves a capture into the puddle, with its full time. Returns its new path.
    @discardableResult
    public func add(_ path: String, now: Date) throws -> String {
        let new = try move(path, to: captures)
        // Without a stamp it doesn't dry up, and the next look tries again.
        _ = stamps.set(Stamp(arrived: now), on: new)
        return new
    }

    /// For agents: leaves the original where it is. Only a plain picture or movie.
    @discardableResult
    public func addCopy(of path: String, now: Date) throws -> String {
        let new = try copy(path, to: captures)
        _ = stamps.set(Stamp(arrived: now), on: new)
        return new
    }

    func copy(_ path: String, to folder: String) throws -> String {
        let name = (path as NSString).lastPathComponent
        guard CaptureSign.kind(name: name) != nil, let about = try? FileManager.default.attributesOfItem(atPath: path),
            about[.type] as? FileAttributeType == .typeRegular
        else { throw CocoaError(.fileReadUnsupportedScheme) }
        let new = try free(name, in: folder)
        try FileManager.default.copyItem(atPath: path, toPath: new)
        // The copy of a pinned capture is another picture, and nobody pinned anything to that.
        if stamps.pins(of: new) != nil { _ = stamps.setPins(nil, on: new) }
        if stamps.tie(of: new) != nil { _ = stamps.setTie(nil, on: new) }
        return new
    }

    @discardableResult
    public func keep(_ path: String) throws -> String {
        let new = try move(path, to: kept)
        _ = stamps.set(nil, on: new)
        return new
    }

    /// Back into the puddle, with its full time.
    @discardableResult
    public func letGo(_ path: String, now: Date) throws -> String { try add(path, now: now) }

    public func discard(_ path: String) throws { try clear(path, evenMarked: true) }

    /// Moves a capture to the Trash without its used-up days, so that one put back from there gets its full time.
    /// They go first: Puddle may not reach a file that is in the Trash.
    /// - Parameter evenMarked: whether it also goes when its days can't be taken off. Only when somebody asked for it.
    private func clear(_ path: String, evenMarked: Bool) throws {
        let stamp = stamps.stamp(of: path)
        if stamp != nil, !stamps.set(nil, on: path), !evenMarked { throw CocoaError(.fileWriteNoPermission) }
        do { try trash.trash(path) } catch {
            // It is still here, so its days go on.
            if let stamp { _ = stamps.set(stamp, on: path) }
            throw error
        }
    }

    public struct Tended: Equatable, Sendable {
        /// Told now for the first time that they are nearly dry.
        public var warned: [String] = []
        public var dried: [String] = []
        public var failed: [String] = []

        public init() {}
    }

    /// Warns about what is nearly dry, and moves what is dry to the Trash.
    public func tend(now: Date) throws -> Tended {
        var tended = Tended()
        for file in try files(in: captures) {
            guard let stamp = stamped(file.path, now: now) else { continue }
            let name = (file.path as NSString).lastPathComponent
            if Drying.isDue(stamp, now: now) {
                do {
                    try clear(file.path, evenMarked: false)
                    tended.dried.append(name)
                } catch { tended.failed.append(name) }
            } else if Drying.needsWarning(stamp, now: now) {
                if stamps.set(Stamp(arrived: stamp.arrived, warned: now), on: file.path) { tended.warned.append(name) }
            }
        }
        return tended
    }

    /// Never over another file: that one keeps its name, and this one gets a number.
    func move(_ path: String, to folder: String) throws -> String {
        if (path as NSString).deletingLastPathComponent == folder { return path }
        let new = try free((path as NSString).lastPathComponent, in: folder)
        // Refuses when something took the name just now.
        try FileManager.default.moveItem(atPath: path, toPath: new)
        return new
    }

    func free(_ wanted: String, in folder: String, hasExtension: Bool = true) throws -> String {
        let name = hasExtension ? (wanted as NSString).deletingPathExtension : wanted
        let ending = hasExtension && !(wanted as NSString).pathExtension.isEmpty ? "." + (wanted as NSString).pathExtension : ""
        for number in 1...999 {
            let new = folder + "/" + (number == 1 ? wanted : "\(name) \(number)\(ending)")
            // A broken link is something, too.
            if (try? FileManager.default.attributesOfItem(atPath: new)) == nil { return new }
        }
        throw CocoaError(.fileWriteFileExists)
    }
}
