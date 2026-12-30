import Foundation

/// Captures and notes for one job, such as a bug: a plain folder in `Packs`, in the order things were made. Nothing in it dries up.
public struct Pack: Equatable, Identifiable, Sendable {
    public enum Item: Equatable, Identifiable, Sendable {
        /// A picture or movie, with the note written about it.
        case capture(Capture, note: Note?)
        /// A note that stands alone.
        case note(Note)

        public var id: String {
            switch self {
            case .capture(let capture, _): capture.path
            case .note(let note): note.path
            }
        }
        public var made: Date {
            switch self {
            case .capture(let capture, _): capture.taken
            case .note(let note): note.made
            }
        }
        public var capture: Capture? { if case .capture(let capture, _) = self { capture } else { nil } }
    }

    /// A text file, so that it can be read and written anywhere. The one about `shot.png` is `shot.png.txt`.
    public struct Note: Equatable, Sendable {
        public let path: String
        public let text: String
        public let made: Date

        public init(path: String, text: String, made: Date) { (self.path, self.text, self.made) = (path, text, made) }
    }

    public let path: String
    public let started: Date
    public let items: [Item]
    /// Names of whatever else somebody put into the folder, such as a log.
    public let others: [String]
    /// Not when macOS wouldn't show what is in it. Then it only looks empty.
    public let isRead: Bool

    public init(path: String, started: Date, items: [Item], others: [String] = [], isRead: Bool = true) {
        (self.path, self.started, self.items, self.others, self.isRead) = (path, started, items, others, isRead)
    }

    public var id: String { path }
    public var name: String { (path as NSString).lastPathComponent }
    public var captures: [Capture] { items.compactMap(\.capture) }
    public var noteCount: Int { items.count { $0.capture == nil } }

    public var summary: String {
        func count(_ number: Int, _ what: String) -> String? { number == 0 ? nil : number == 1 ? "1 \(what)" : "\(number) \(what)s" }
        let parts = [count(captures.count, "capture"), count(noteCount, "note"), count(others.count, "other file")].compactMap(\.self)
        return parts.isEmpty ? "Empty" : parts.joined(separator: ", ")
    }

    /// A name that every disk takes, or nothing when no letter is left.
    public static func folderName(_ wanted: String) -> String? {
        let plain = wanted.map { $0 == "/" || $0 == ":" || $0.isNewline || $0.unicodeScalars.contains { $0.properties.generalCategory == .control } ? "-" : $0 }
        // A dot in front would hide it.
        let name = String(String(plain).trimmingCharacters(in: .whitespaces).drop { $0 == "." || $0 == " " }.prefix(60)).trimmingCharacters(in: .whitespaces)
        return name.contains { $0.isLetter || $0.isNumber || $0.unicodeScalars.contains { $0.properties.isEmojiPresentation } } ? name : nil
    }

    // MARK: For agents

    /// All of it as text, with the path of each picture, and stills in place of recordings.
    /// - Parameter stills: by the path of the recording.
    /// - Parameter marked: by the path of the picture that has pins.
    public func text(stills: [String: [Still]], marked: [String: MarkedPicture] = [:], timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        func two(_ number: Int?) -> String { (number ?? 0) < 10 ? "0\(number ?? 0)" : "\(number ?? 0)" }
        func stamp(_ date: Date) -> String {
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            return "\(parts.year ?? 0)-\(two(parts.month))-\(two(parts.day)) \(two(parts.hour)):\(two(parts.minute)):\(two(parts.second))"
        }
        var blocks = ["# \(name)\n\(summary). Folder: \(path)"]
        for item in items {
            switch item {
            case .note(let note): blocks.append("## \(stamp(note.made)) Note\n\(note.text)")
            case .capture(let capture, let note):
                var lines = ["## \(stamp(capture.taken)) \(capture.kind == .screenshot ? "Screenshot" : "Recording")"]
                if let note { lines.append(note.text) }
                lines.append("File: \(capture.path)")
                lines += capture.pins?.lines(marked[capture.path]) ?? []
                lines += (stills[capture.path] ?? []).map { "Still at \($0.clock): \($0.path)" }
                blocks.append(lines.joined(separator: "\n"))
            }
        }
        if !others.isEmpty { blocks.append("## Other files in the folder\n" + others.joined(separator: "\n")) }
        return blocks.joined(separator: "\n\n")
    }
}

extension Pond {
    public var packs: String { root + "/Packs" }

    /// All packs, newest first.
    public func lookAtPacks() throws -> [Pack] {
        guard FileManager.default.fileExists(atPath: packs) else { return [] }
        return try FileManager.default.contentsOfDirectory(atPath: packs).compactMap { name in
            let path = packs + "/" + name
            guard !name.hasPrefix("."), isFolder(path), let about = try? FileManager.default.attributesOfItem(atPath: path) else { return nil }
            // One that can't be read is still there, and must not look as if it were gone.
            return (try? pack(at: path, about: about)) ?? Pack(path: path, started: Self.made(about), items: [], isRead: false)
        }
        .sorted { ($0.started, $0.path) > ($1.started, $1.path) }
    }

    private func pack(at path: String, about: [FileAttributeKey: Any]) throws -> Pack {
        let name = (path as NSString).lastPathComponent
        let captures = try Self.files(in: path) { CaptureSign.kind(name: $0) }.map { file in
            // It was dragged here from the puddle. In a pack it stays.
            if stamps.stamp(of: file.path) != nil { _ = stamps.set(nil, on: file.path) }
            return Capture(path: file.path, kind: file.kind, isKept: false, taken: file.made, stamp: nil, pack: name, pins: pins(of: file.path), tie: tie(of: file.path))
        }
        var notes: [String: Pack.Note] = [:], others: [String] = []
        let known = Set(captures.map(\.name))
        for name in try FileManager.default.contentsOfDirectory(atPath: path).sorted() where !name.hasPrefix(".") && !known.contains(name) {
            if let note = Self.note(at: path + "/" + name) { notes[note.path] = note } else { others.append(name) }
        }
        var items = captures.map { Pack.Item.capture($0, note: notes.removeValue(forKey: $0.path + ".txt")) }
        items += notes.values.map(Pack.Item.note)
        return Pack(path: path, started: Self.made(about), items: items.sorted { ($0.made, $0.id) < ($1.made, $1.id) }, others: others)
    }

    /// Only short text files. A long one is more likely a log.
    private static func note(at path: String) -> Pack.Note? {
        guard path.lowercased().hasSuffix(".txt"), let about = try? FileManager.default.attributesOfItem(atPath: path),
            about[.type] as? FileAttributeType == .typeRegular, let size = (about[.size] as? NSNumber)?.intValue, size <= 20_000,
            let data = FileManager.default.contents(atPath: path), let text = String(data: data, encoding: .utf8)
        else { return nil }
        return Pack.Note(path: path, text: text, made: made(about))
    }

    private static func made(_ about: [FileAttributeKey: Any]) -> Date {
        about[.creationDate] as? Date ?? about[.modificationDate] as? Date ?? .distantPast
    }

    func isFolder(_ path: String) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.type] as? FileAttributeType == .typeDirectory
    }

    // MARK: Changing

    public enum PackProblem: Error, Equatable, LocalizedError {
        case noName, gone, noteChanged

        public var errorDescription: String? {
            switch self {
            case .noName: "A pack needs a name with a letter or a number."
            case .gone: "That pack isn't there any more."
            case .noteChanged: "The note was changed somewhere else, so it was left alone."
            }
        }
    }

    /// Returns its path. A second pack of the same name gets a number.
    public func startPack(_ wanted: String) throws -> String {
        guard let name = Pack.folderName(wanted) else { throw PackProblem.noName }
        try FileManager.default.createDirectory(atPath: packs, withIntermediateDirectories: true)
        let path = try free(name, in: packs, hasExtension: false)
        try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: false)
        return path
    }

    private func check(_ pack: String) throws {
        guard (pack as NSString).deletingLastPathComponent == packs, isFolder(pack) else { throw PackProblem.gone }
    }

    @discardableResult
    public func add(_ path: String, toPack pack: String) throws -> String {
        try check(pack)
        let new = try move(path, to: pack)
        // Says that it was here, so that a copy dragged out isn't caught again.
        _ = stamps.set(nil, on: new)
        return new
    }

    /// For agents, with what it shows.
    @discardableResult
    public func addCopy(of path: String, toPack pack: String, note: String?) throws -> String {
        try check(pack)
        let new = try copy(path, to: pack)
        _ = stamps.set(nil, on: new)
        if let note { try setNote(note, at: new + ".txt", was: nil) }
        return new
    }

    @discardableResult
    public func addNote(_ text: String, toPack pack: String) throws -> String {
        try check(pack)
        let path = try free("Note.txt", in: pack)
        try setNote(text, at: path, was: nil)
        return path
    }

    /// Writes a note, or moves it to the Trash when nothing is left of it.
    /// - Parameter was: what it said before, and nothing for a new one. When it says something else by now, somebody wrote it elsewhere, and theirs stays.
    public func setNote(_ text: String, at path: String, was: String?) throws {
        let about = try? FileManager.default.attributesOfItem(atPath: path)
        guard about == nil ? was == nil : was != nil && Self.note(at: path)?.text == was else { throw PackProblem.noteChanged }
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            if about != nil { try trash.trash(path) }
            return
        }
        try Data(text.utf8).write(to: URL(fileURLWithPath: path), options: .atomic)
        // A new file took the old one's place, and must not move to the end of the pack.
        if let made = about?[.creationDate] as? Date { try? FileManager.default.setAttributes([.creationDate: made], ofItemAtPath: path) }
    }

    /// With the note about it.
    public func discardFromPack(_ path: String) throws {
        try trash.trash(path)
        if Self.note(at: path + ".txt") != nil { try trash.trash(path + ".txt") }
    }

    public func discardPack(_ pack: String) throws {
        try check(pack)
        try trash.trash(pack)
    }
}
