import Foundation

/// Tells a person's agents about Puddle: one file in their own home folder, only when somebody asks for it, and never over something else.
public struct AgentSkill: Sendable {
    /// Where agents look for a person's own skills. Claude Code reads the first, most others the second.
    static let places = [".claude/skills", ".agents/skills"]

    private let home: String
    private let command: String

    /// - Parameter command: the full path of `puddle`, inside the app.
    public init(home: String, command: String) {
        self.home = home
        self.command = command
    }

    private var files: [String] { Self.places.map { "\(home)/\($0)/puddle/SKILL.md" } }
    /// Only for agents that left a folder here. Without any, for Claude Code.
    private var wanted: [String] {
        let found = zip(Self.places, files).filter { place, _ in FileManager.default.fileExists(atPath: home + "/" + place.split(separator: "/")[0]) }.map(\.1)
        return found.isEmpty ? [files[0]] : found
    }

    /// Returns what went wrong.
    public func install() -> String? {
        var problems: [String] = []
        for file in wanted {
            let folder = (file as NSString).deletingLastPathComponent
            if FileManager.default.fileExists(atPath: folder), !isOurs(file) {
                problems.append("Something else is at \(short(folder)), and was left alone.")
                continue
            }
            do {
                try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
                try Data(text.utf8).write(to: URL(fileURLWithPath: file), options: .atomic)
            } catch { problems.append("\(short(file)) could not be written: \(error.localizedDescription)") }
        }
        return problems.isEmpty ? nil : problems.joined(separator: " ")
    }

    /// Brings instructions that this Puddle wrote in an earlier version up to date. The person asked for them once, so nothing appears where nothing was.
    /// Those of another copy of Puddle stay: its owner chose which one agents talk to.
    public func refresh() {
        for file in files where isOurs(file) {
            guard let old = FileManager.default.contents(atPath: file), old != Data(text.utf8), String(decoding: old, as: UTF8.self).contains("`\(quoted) ") else { continue }
            try? Data(text.utf8).write(to: URL(fileURLWithPath: file), options: .atomic)
        }
    }

    /// Takes away only what Puddle wrote and nobody changed.
    public func uninstall() -> String? {
        var problems: [String] = []
        for file in files where FileManager.default.fileExists(atPath: file) {
            guard isOurs(file) else { problems.append("\(short(file)) was changed since, so it was left alone."); continue }
            if unlink(file) != 0 { problems.append("\(short(file)) could not be removed.") } else { rmdir((file as NSString).deletingLastPathComponent) }
        }
        return problems.isEmpty ? nil : problems.joined(separator: " ")
    }

    public var isInstalled: Bool { wanted.allSatisfy { FileManager.default.contents(atPath: $0) == Data(text.utf8) } }

    private func short(_ path: String) -> String { path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path }

    // MARK: The text

    /// The last line holds a checksum of the others, so a later Puddle knows its own file from one that somebody changed.
    private func isOurs(_ file: String) -> Bool {
        guard let data = FileManager.default.contents(atPath: file) else { return false }
        let text = String(decoding: data, as: UTF8.self)
        guard let end = text.range(of: Self.mark, options: .backwards) else { return false }
        return text == Self.signed(String(text[..<end.lowerBound]))
    }

    private static let mark = "<!-- Written by Puddle, "

    static func signed(_ text: String) -> String {
        let sum = text.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
        return text + mark + String(sum, radix: 16) + " -->\n"
    }

    /// In single quotes a shell takes everything as it is, except a single quote.
    private var quoted: String { "'" + command.replacingOccurrences(of: "'", with: "'\\''") + "'" }

    var text: String {
        let puddle = quoted
        return Self.signed("""
            ---
            name: puddle
            description: Finds the user's screenshots and screen recordings on this Mac. Use it when the user mentions a screenshot or recording they made ("look at my last screenshot", "what goes wrong in my recording?", "the screenshot with the error"), wants a picture you made put with their captures, mentions an evidence pack ("write a bug report from my pack"), notes they pinned to a picture ("look at my notes in Puddle"), or asks about Puddle itself: whether it can do something, or how ("can Puddle do this?", "how do I keep a screenshot for longer?").
            ---

            # Puddle

            Puddle collects the user's screenshots and recordings. This command connects you with it:

            - `\(puddle) latest` prints the path of the newest capture. `--screenshot` or `--recording` asks for one kind. Then read the picture at that path. For a recording, use `stills`.
            - `\(puddle) find <words>` prints the paths of captures that have all these words in their name or in the picture, newest first. Use few words, because the text in pictures isn't always read exactly.
            - `\(puddle) add <file>` puts a copy of a picture or recording into Puddle. Use it only when the user asks for it.
            - `\(puddle) pack` prints the evidence pack that the user is collecting, or the newest one: notes, pictures, and stills from recordings, in order. `\(puddle) pack <words>` finds one by its name. Read the pictures at the paths it prints.
            - `\(puddle) add <file> --pack --note <words>` puts a copy into the pack that the user is collecting now, with a line on what it shows. Use it when the user asks for proof in the pack. Only the user starts a pack.
            - `\(puddle) stills` turns the newest recording into pictures: it prints the path of a still for each time the screen changed, with its time. `\(puddle) stills <words>` takes one with these words in its name, and `\(puddle) stills <path>` the one at that path. Read the stills in order, because you can't watch the recording itself. Something that showed for less than half a second can be missing.
            - `\(puddle) notes` prints what the user pinned to a picture last: the path of the picture, a copy with numbered marks drawn in, and each note with its place. `\(puddle) notes <words>` finds another one. Look at both pictures, then work through the notes by number.
            - `\(puddle) add <file> --after <path> --note <words>` puts a picture of the fix beside the picture at that path, which `notes` printed. The user compares them. Take it of the same part of the screen at the same size, and do this when you fixed what a note says and can take a picture of it.
            - `\(puddle) answer` prints what the user said about your newest fix: it looks right, not yet, or no answer so far. After "not yet", `\(puddle) notes` often says why. Ask once when the user tells you to, not again and again.
            - `\(puddle) manual` prints the user manual of the Puddle that the user has. Read it before you answer what Puddle can do, whether it can do something, or how to do what the user describes.
              Give the steps with the names of the buttons, and say so when Puddle can't do it. If the manual doesn't mention it, say that instead of guessing. This one works while Puddle is closed, and asks the user nothing.

            Except for the manual, the first time in a project, Puddle asks the user whether you may, and the command waits a few minutes at most for the answer. If the user says no, don't ask again and don't look for the files another way.
            Ask only for captures that the user meant. Captures can show private things, so don't copy them into the project, a commit or a message unless the user says so.
            Whether a capture is kept or cleared is up to the user. If the command says that Puddle is not open, tell the user so.


            """)
    }
}
