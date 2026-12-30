import Foundation

/// What an agent can ask for. Nothing here keeps, moves away or clears a capture: that is for a person.
public enum AgentCall: Codable, Equatable, Sendable {
    case latest(LatestKind)
    case find(String)
    case add(String)
    /// Into the pack that the person is collecting now.
    case addToPack(String, note: String?)
    /// The pack with these words in its name. Without any, the one being collected, or the newest.
    case pack(String)
    /// A recording as a few pictures: the newest one, the one at this path, or the newest with these words in its name.
    case stills(String)
    /// What the person pinned to a picture: the one pinned last, or the one with these words.
    case notes(String)
    /// A picture of something fixed, for the one at the second path.
    case addFix(String, for: String, note: String?)
    /// What the person said about the newest fix, or the one with these words.
    case answer(String)

    public enum LatestKind: String, Codable, Sendable { case any, screenshot, recording }

    public static let usage = """
        usage: puddle latest [--screenshot | --recording]  prints the path of the newest capture
               puddle find <words>                          prints the captures that have all these words in their name or picture, newest first
               puddle add <file>                            puts a copy of a picture or recording into Puddle
               puddle add <file> --pack [--note <words>]    puts it into the pack that the user is collecting now, with a note
               puddle pack [<words>]                        prints a pack: its notes, pictures and stills from recordings, in order
               puddle stills [<words> | <path>]             prints a still for each time the screen changed in a recording: the newest, or the one with these words in its name
               puddle notes [<words>]                       prints what the user pinned to a picture, and where: the newest, or the one with these words
               puddle add <file> --after <picture> [--note <words>]  puts a picture of the fix beside a picture in Puddle, for the user to compare
               puddle answer [<words>]                      prints what the user said about a fix: the newest, or the one with these words
               puddle manual                                prints Puddle's user manual: what it can do, and how. Works while Puddle is closed
        """

    /// `wantsHelp` and `wantsManual` are no mistakes, but nothing to ask Puddle either: the command answers them by itself.
    public enum Mistake: Error, Equatable { case usage, wantsHelp, wantsManual }

    /// - Parameter folder: where a path without a leading slash starts.
    public static func parse(_ arguments: [String], folder: String) throws(Mistake) -> AgentCall {
        guard let first = arguments.first else { throw .usage }
        let rest = Array(arguments.dropFirst())
        switch first {
        case "-h", "--help", "help": throw .wantsHelp
        case "manual": throw .wantsManual
        case "latest":
            switch rest {
            case []: return .latest(.any)
            case ["--screenshot"]: return .latest(.screenshot)
            case ["--recording"]: return .latest(.recording)
            default: throw .usage
            }
        case "find":
            let words = rest.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !words.isEmpty else { throw .usage }
            return .find(words)
        case "add":
            guard let file = rest.first, !file.isEmpty else { throw .usage }
            let path = file.hasPrefix("/") ? file : folder + "/" + file
            if rest.count == 1 { return .add(path) }
            if rest[1] == "--after" {
                guard rest.count >= 3, rest[2].hasPrefix("/"), rest.count == 3 || rest[3] == "--note" else { throw .usage }
                let note = rest.dropFirst(4).joined(separator: " ")
                guard rest.count == 3 || !note.allSatisfy(\.isWhitespace) else { throw .usage }
                return .addFix(path, for: rest[2], note: rest.count == 3 ? nil : note)
            }
            guard rest[1] == "--pack" else { throw .usage }
            if rest.count == 2 { return .addToPack(path, note: nil) }
            let note = rest.dropFirst(3).joined(separator: " ")
            guard rest[2] == "--note", !note.allSatisfy(\.isWhitespace) else { throw .usage }
            return .addToPack(path, note: note)
        case "pack": return .pack(rest.joined(separator: " "))
        case "stills": return .stills(rest.joined(separator: " "))
        case "answer": return .answer(rest.joined(separator: " "))
        case "notes": return .notes(rest.joined(separator: " "))
        default: throw .usage
        }
    }

    /// Whether the answer depends on what was read in captures. Reading many takes minutes, and nobody else should wait for that.
    public var needsWords: Bool {
        switch self {
        case .find: true
        case .notes(let words): !words.allSatisfy(\.isWhitespace)
        case .latest, .add, .addToPack, .addFix, .pack, .stills, .answer: false
        }
    }

    public static let most = 20

    /// The captures that answer it. - Parameter words: what was read in each, by path.
    public func pick(from captures: [Capture], words: [String: String]) -> [Capture] {
        let newest = captures.sorted { ($0.taken, $0.path) > ($1.taken, $1.path) }
        switch self {
        case .latest(let kind):
            return Array(newest.first { kind == .any || $0.kind == (kind == .screenshot ? .screenshot : .recording) }.map { [$0] } ?? [])
        case .find(let query): return Array(newest.filter { Search.matches(query, name: $0.name, text: words[$0.path]) }.prefix(Self.most))
        case .stills(let query):
            let recordings = newest.filter { $0.kind == .recording }
            if let there = recordings.first(where: { $0.path == query }) { return [there] }
            return recordings.first { Search.matches(query, name: $0.name, text: nil) }.map { [$0] } ?? []
        case .notes(let query):
            return captures.compactMap { capture in capture.pins.map { (capture, $0) } }
                .filter { capture, pins in Search.matches(query, name: capture.name, text: ([words[capture.path] ?? ""] + pins.list.map(\.text)).joined(separator: "\n")) }
                .sorted { ($0.1.changed, $0.0.path) > ($1.1.changed, $1.0.path) }.map(\.0)
        case .add, .addToPack, .addFix, .answer, .pack: return []
        }
    }

    public static func pick(_ words: String, from fixes: [Fix]) -> Fix? {
        fixes.first { Search.matches(words, name: $0.before.name + "\n" + $0.after.name, text: $0.note) }
    }

    /// - Parameter collecting: the path of the pack that the person is collecting now.
    public static func pick(_ words: String, from packs: [Pack], collecting: String?) -> Pack? {
        let newest = packs.sorted { ($0.path == collecting ? 1 : 0, $0.started, $0.path) > ($1.path == collecting ? 1 : 0, $1.started, $1.path) }
        return newest.first { Search.matches(words, name: $0.name, text: nil) }
    }

    /// The project a folder belongs to: the closest one around it with a `.git`, or the folder itself.
    public static func project(of folder: String) -> String {
        var here = URL(fileURLWithPath: folder).standardizedFileURL
        while here.path != "/" {
            if FileManager.default.fileExists(atPath: here.appendingPathComponent(".git").path) { return here.path }
            here.deleteLastPathComponent()
        }
        return folder
    }
}
