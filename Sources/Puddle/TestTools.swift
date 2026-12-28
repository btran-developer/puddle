import AppKit
import PuddleCore

/// What a test asks its copy of Puddle to do. A person's own Puddle refuses all of it, so none of this can reach real captures.
enum TestTools {
    nonisolated struct Bin: Trashing {
        let folder: String
        func trash(_ path: String) throws { try FileManager.default.moveItem(atPath: path, toPath: "\(folder)/\(UUID().uuidString) \((path as NSString).lastPathComponent)") }
    }

    private struct Note: Decodable { let x: Double, y: Double, text: String }

    private struct Shown: Encodable {
        let path: String, isKept: Bool, notes: [String]
        /// The path of the picture that this one is a fix for.
        let fixFor: String?
        let said: String?, verdict: String?
    }

    static let options = ["--test-notes", "--test-skill", "--test-state"]

    static func pond(_ copy: TestCopy) -> Pond { Pond(root: copy.pond, stamps: FileStamps(), trash: Bin(folder: copy.bin)) }

    /// Returns the exit code.
    static func run(_ arguments: [String]) -> Int32 {
        guard let copy = TestCopy.current else { return fail("only a test copy does that. scripts/build.sh --test makes one") }
        do {
            try copy.prepare()
            let pond = pond(copy)
            try pond.prepare()
            switch (arguments.first, arguments.count) {
            case ("--test-notes", 3):
                let notes = try JSONDecoder().decode([Note].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[2])))
                let path = try pond.addCopy(of: arguments[1], now: .now)
                try pond.setPins(notes.map { Pin(x: $0.x, y: $0.y, text: $0.text) }, on: path, now: .now)
                print(path)
            case ("--test-skill", 2):
                // The same words that a person's agents get, from the same place.
                if let problem = AgentSkill(home: arguments[1], command: AgentDesk.command).install() { return fail(problem) }
            case ("--test-state", 1):
                let captures = try pond.look(now: .now) + pond.lookAtPacks().flatMap(\.captures), fixes = Fix.all(in: captures)
                let shown = captures.map { capture in
                    let fix = fixes.first { $0.after.path == capture.path }
                    return Shown(
                        path: capture.path, isKept: capture.isKept, notes: capture.pins?.list.map(\.text) ?? [], fixFor: fix?.before.path, said: fix?.note,
                        verdict: capture.tie?.verdict?.rawValue)
                }
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
                print(String(decoding: try encoder.encode(shown), as: UTF8.self))
            default: return fail("usage: --test-notes <picture> <notes.json> | --test-skill <project> | --test-state")
            }
            return 0
        } catch { return fail(error.localizedDescription) }
    }

    private static func fail(_ text: String) -> Int32 {
        FileHandle.standardError.write(Data("puddle: \(text)\n".utf8))
        return 2
    }
}
