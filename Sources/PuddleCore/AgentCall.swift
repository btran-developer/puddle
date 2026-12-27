import Foundation

/// What an agent can ask for. Nothing here keeps, moves away or clears a capture: that is for a person.
public enum AgentCall: Codable, Equatable, Sendable {
    case latest(LatestKind)
    case find(String)
    case add(String)

    public enum LatestKind: String, Codable, Sendable { case any, screenshot, recording }

    public static let usage = """
        usage: puddle latest [--screenshot | --recording]  prints the path of the newest capture
               puddle find <words>                          prints the captures that have all these words in their name or picture, newest first
               puddle add <file>                            puts a copy of a picture or recording into Puddle
        """

    public enum Mistake: Error, Equatable { case usage, wantsHelp }

    /// - Parameter folder: where a path without a leading slash starts.
    public static func parse(_ arguments: [String], folder: String) throws(Mistake) -> AgentCall {
        guard let first = arguments.first else { throw .usage }
        let rest = Array(arguments.dropFirst())
        switch first {
        case "-h", "--help", "help": throw .wantsHelp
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
            guard rest.count == 1, !rest[0].isEmpty else { throw .usage }
            return .add(rest[0].hasPrefix("/") ? rest[0] : folder + "/" + rest[0])
        default: throw .usage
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
        case .add: return []
        }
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
