import Foundation

/// How the `puddle` command and the app talk: a request and an answer, each a small file in this person's private temporary folder.
/// Agents that may not talk to apps can still write there.
public struct Mailbox: Sendable {
    public struct Request: Codable, Equatable, Sendable {
        public let id: UUID
        public let project: String
        public let call: AgentCall

        public init(project: String, call: AgentCall) {
            id = UUID()
            self.project = project
            self.call = call
        }
    }

    public struct Answer: Codable, Equatable, Sendable {
        public let lines: [String]
        public let problem: String?

        public init(lines: [String]) { (self.lines, problem) = (lines, nil) }
        public init(problem: String) { (lines, self.problem) = ([], problem) }
    }

    public enum Trouble: Error, Equatable { case noFolder, notOpen, noAnswer }

    /// A request that nobody took by then was asked while Puddle was closed.
    public static let takenWithin: TimeInterval = 5
    /// Longer than two questions stay on the screen, because another agent's can come first.
    public static let answeredWithin: TimeInterval = 250

    public let folder: String

    public init(folder: String = Mailbox.standard) { self.folder = folder }

    /// Not `NSTemporaryDirectory`, because an agent can have `TMPDIR` changed, and both sides must look in one place.
    public static var standard: String {
        if let copy = TestCopy.current { return copy.desk }
        #if os(macOS)
        var bytes = [UInt8](repeating: 0, count: Int(PATH_MAX))
        let count = bytes.withUnsafeMutableBytes { confstr(_CS_DARWIN_USER_TEMP_DIR, $0.baseAddress?.assumingMemoryBound(to: CChar.self), $0.count) }
        if count > 1, count <= bytes.count { return String(decoding: bytes.prefix(count - 1), as: UTF8.self) + "dev.btran.puddle.desk" }
        #endif
        return "/tmp/dev.btran.puddle.desk-\(getuid())"
    }

    /// Makes the folder, and refuses one that another person could look into.
    public func open() throws(Trouble) {
        mkdir(folder, 0o700)
        guard let about = try? FileManager.default.attributesOfItem(atPath: folder), about[.type] as? FileAttributeType == .typeDirectory,
            (about[.ownerAccountID] as? NSNumber)?.uint32Value == getuid(), let mode = (about[.posixPermissions] as? NSNumber)?.intValue, mode & 0o077 == 0
        else { throw .noFolder }
    }

    private func path(_ id: UUID, _ kind: String) -> String { "\(folder)/\(id.uuidString).\(kind)" }

    private func write(_ value: some Encodable, to path: String) throws(Trouble) {
        // In one step, so that nobody reads half of it. Not with `.atomic`, which needs the temporary folder, too, and an agent in a sandbox may write only here.
        let part = path + ".part"
        guard let data = try? JSONEncoder().encode(value), (try? data.write(to: URL(fileURLWithPath: part))) != nil else { throw .noFolder }
        guard rename(part, path) == 0 else { unlink(part); throw .noFolder }
    }

    // MARK: The command's side

    /// Blocking.
    public func ask(_ request: Request, takenWithin: TimeInterval = Mailbox.takenWithin, answeredWithin: TimeInterval = Mailbox.answeredWithin) throws(Trouble) -> Answer {
        try open()
        let question = path(request.id, "request"), answer = path(request.id, "answer")
        try write(request, to: question)
        let start = Date()
        while true {
            if let data = FileManager.default.contents(atPath: answer), let found = try? JSONDecoder().decode(Answer.self, from: data) {
                unlink(answer)
                return found
            }
            let waited = Date().timeIntervalSince(start)
            // Whoever takes the question away first has it, so a late app doesn't answer what was given up.
            if waited > takenWithin, unlink(question) == 0 { throw .notOpen }
            if waited > answeredWithin { throw .noAnswer }
            usleep(50_000)
        }
    }

    // MARK: The app's side

    /// What a `puddle` hears that is newer than the app that is open.
    static let unknown = "the Puddle that is open doesn't know this command. It was probably updated: ask the user to quit Puddle and open it again"

    /// Takes the requests that wait, in the order they were asked. Each is given out once.
    public func take() -> [Request] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        for name in names where name.hasSuffix(".answer") { tidy(folder + "/" + name) }
        let asked = names.filter { $0.hasSuffix(".request") }.map { name in
            (name: name, made: (try? FileManager.default.attributesOfItem(atPath: folder + "/" + name))?[.modificationDate] as? Date)
        }
        return asked.sorted { ($0.made ?? .distantPast, $0.name) < ($1.made ?? .distantPast, $1.name) }.compactMap { name, made in
            let path = folder + "/" + name
            let data = FileManager.default.contents(atPath: path)
            guard unlink(path) == 0, let data else { return nil }
            // Whoever asked was stopped while Puddle was closed. Nobody waits for that answer.
            if let made, Date().timeIntervalSince(made) > Self.takenWithin * 2 { return nil }
            if let request = try? JSONDecoder().decode(Request.self, from: data) { return request }
            // Without an answer, whoever asked would wait for minutes. The name of the file says who.
            if let id = UUID(uuidString: String(name.dropLast(".request".count))) { try? write(Answer(problem: Self.unknown), to: self.path(id, "answer")) }
            return nil
        }
    }

    /// An answer that nobody came back for.
    private func tidy(_ path: String) {
        guard let made = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date, Date().timeIntervalSince(made) > 600 else { return }
        unlink(path)
    }

    public func answer(_ request: Request, with answer: Answer) { try? write(answer, to: path(request.id, "answer")) }
}
