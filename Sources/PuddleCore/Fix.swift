import Foundation

/// Ties a picture of a fix to the picture of what was wrong. Each file has one, so that both can move.
public struct Tie: Codable, Equatable, Sendable {
    public enum Verdict: String, Codable, Sendable { case looksRight, notYet }

    /// What others call this file.
    public let id: UUID
    /// The `id` of the picture that this one answers. Nothing for a picture that is only answered.
    public let of: UUID?
    /// What the agent says about it.
    public let note: String?
    /// What the person said. Only they do.
    public var verdict: Verdict?

    public init(id: UUID = UUID(), of: UUID? = nil, note: String? = nil, verdict: Verdict? = nil) {
        let plain = note?.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(500)
        (self.id, self.of, self.verdict) = (id, of, verdict)
        self.note = plain.flatMap { $0.isEmpty ? nil : String($0) }
    }
}

/// What was wrong, and a picture of it fixed.
public struct Fix: Equatable, Identifiable, Sendable {
    public let before: Capture
    public let after: Capture

    public var id: String { after.path }
    public var verdict: Tie.Verdict? { after.tie?.verdict }
    public var note: String? { after.tie?.note }

    /// The newest first. A fix whose other picture is gone has nothing to compare.
    public static func all(in captures: [Capture]) -> [Fix] {
        // A copy made in Finder has the same `id`. Then the older file is the one that was meant.
        let known = Dictionary(captures.compactMap { capture in capture.tie.map { ($0.id, capture) } }) { ($0.taken, $0.path) <= ($1.taken, $1.path) ? $0 : $1 }
        return captures.compactMap { after in
            guard let of = after.tie?.of, let before = known[of], before.path != after.path else { return nil }
            return Fix(before: before, after: after)
        }
        .sorted { ($0.after.taken, $0.id) > ($1.after.taken, $1.id) }
    }

    /// Those that wait for the person. A newer fix for the same picture takes the place of an older one.
    public static func waiting(in captures: [Capture]) -> [Fix] {
        var seen: Set<String> = []
        return all(in: captures).filter { seen.insert($0.before.path).inserted && $0.verdict == nil }
    }

    /// Whether one can be laid over the other. Otherwise they are shown side by side.
    public static func lineUp(_ one: (width: Int, height: Int), _ other: (width: Int, height: Int)) -> Bool {
        guard one.width > 0, one.height > 0, other.width > 0, other.height > 0 else { return false }
        let first = Double(one.width) / Double(one.height), second = Double(other.width) / Double(other.height)
        return abs(first / second - 1) < 0.03
    }

    /// For agents, below the notes on either picture.
    public func lines() -> [String] {
        let said = switch verdict {
        case .looksRight: "The user says it looks right."
        case .notYet: "The user says not yet." + (after.pins == nil ? "" : " They pinned notes to it: \(after.pins!.summary).")
        case nil: "The user hasn't answered yet."
        }
        return ["Before: \(before.path)", "After: \(after.path)"] + (note.map { ["You said: \($0)"] } ?? []) + [said]
    }
}

extension Pond {
    public enum FixProblem: Error, Equatable, LocalizedError {
        case noBefore, notWritten

        public var errorDescription: String? {
            switch self {
            case .noBefore: "That picture isn't in Puddle any more."
            case .notWritten: "The answer can't be saved on this disk."
            }
        }
    }

    func tie(of path: String) -> Tie? { stamps.tie(of: path).flatMap { try? JSONDecoder().decode(Tie.self, from: $0) } }

    private func set(_ tie: Tie, on path: String) throws {
        guard let data = try? JSONEncoder().encode(tie), stamps.setTie(data, on: path) else { throw FixProblem.notWritten }
    }

    /// For agents: a copy of a picture that shows the fix. It goes where the first one is, but never among the kept ones, since only a person keeps something.
    @discardableResult
    public func addFix(_ path: String, for before: String, note: String?, now: Date) throws -> String {
        let asked = own(before)
        guard asked.hasPrefix(root + "/"), CaptureSign.kind(name: asked) == .screenshot, FileManager.default.fileExists(atPath: asked) else { throw FixProblem.noBefore }
        guard CaptureSign.kind(name: path) == .screenshot else { throw CocoaError(.fileReadUnsupportedScheme) }
        let before = try original(of: asked, now: now), first = tie(of: before) ?? Tie()
        try set(first, on: before)
        let folder = (before as NSString).deletingLastPathComponent
        let new = folder.hasPrefix(packs + "/") ? try addCopy(of: path, toPack: folder, note: nil) : try addCopy(of: path, now: now)
        try set(Tie(of: first.id, note: note), on: new)
        return new
    }

    /// After "not yet", an agent answers the notes on its own attempt. What counts is still the picture of what was wrong, as long as it is here.
    private func original(of path: String, now: Date) throws -> String {
        guard let of = tie(of: path)?.of else { return path }
        return Fix.all(in: try look(now: now) + lookAtPacks().flatMap(\.captures)).first { $0.after.path == path && $0.before.tie?.id == of }?.before.path ?? path
    }

    /// Only for a person. What looks right is kept, both pictures of it.
    public func answer(_ fix: Fix, _ verdict: Tie.Verdict) throws {
        guard var tie = tie(of: fix.after.path) else { throw FixProblem.noBefore }
        tie.verdict = verdict
        try set(tie, on: fix.after.path)
        guard verdict == .looksRight else { return }
        for capture in [fix.before, fix.after] where capture.isInPuddle { try keep(capture.path) }
    }
}
