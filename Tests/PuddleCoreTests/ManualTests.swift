import Foundation
import Testing
@testable import PuddleCore

@Suite struct ManualTests {
    private let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().path
    private func read(_ path: String) throws -> String { try String(contentsOfFile: repository + "/" + path, encoding: .utf8) }

    /// Somebody told to press a button must find it. Bold in the manual means just that.
    @Test func namesOnlyWhatIsInTheApp() throws {
        let app = try FileManager.default.contentsOfDirectory(atPath: repository + "/Sources/Puddle").filter { $0.hasSuffix(".swift") && $0 != "DevTools.swift" }.map { try read("Sources/Puddle/" + $0) }.joined()
        let names = Set(try read("docs/manual.md").matches(of: /\*\*([^*\n]+)\*\*/).map { String($0.1) }).subtracting(["bold"])
        #expect(names.count > 30)
        for name in names.sorted() { #expect(app.contains("\"" + name), "The app shows no “\(name)”") }
    }

    @Test func hasEveryCommand() throws {
        func commands(_ text: String, _ pattern: Regex<(Substring, Substring)>) -> Set<String> { Set(text.matches(of: pattern).map { String($0.1) }) }
        #expect(commands(try read("docs/manual.md"), /\| `puddle ([a-z]+)/) == commands(AgentCall.usage, /puddle ([a-z]+)/))
    }

    @Test func isReadFromTheAppAlsoThroughALink() throws {
        let world = try World()
        defer { world.remove() }
        let contents = world.root + "/Puddle.app/Contents"
        for folder in ["Helpers", "Resources"] { try FileManager.default.createDirectory(atPath: contents + "/" + folder, withIntermediateDirectories: true) }
        try world.make("puddle", in: contents + "/Helpers")
        #expect(Manual.text(beside: contents + "/Helpers/puddle") == nil)
        try Data("# Manual\n".utf8).write(to: URL(fileURLWithPath: contents + "/Resources/Manual.md"))
        try FileManager.default.createSymbolicLink(atPath: world.root + "/link", withDestinationPath: contents + "/Helpers/puddle")
        #expect(Manual.text(beside: world.root + "/link") == "# Manual\n")
        #expect(throws: AgentCall.Mistake.wantsManual) { try AgentCall.parse(["manual"], folder: "/work") }
    }

    @Test func hasAPageForEachRelease() {
        #expect(Manual.page(release: "0.2.0").path == "/btran-developer/puddle/blob/v0.2.0/docs/manual.md")
        #expect(Manual.page(release: nil).path == "/btran-developer/puddle/blob/main/docs/manual.md")
    }
}
