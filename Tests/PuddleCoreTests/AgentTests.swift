import Foundation
import Testing
@testable import PuddleCore

@Suite struct AgentTests {
    @Test func understandsItsCommands() throws {
        func parse(_ line: String) throws -> AgentCall { try AgentCall.parse(line.split(separator: " ").map(String.init), folder: "/work") }
        #expect(try parse("latest") == .latest(.any))
        #expect(try parse("latest --recording") == .latest(.recording))
        #expect(try parse("find payment declined") == .find("payment declined"))
        #expect(try parse("stills") == .stills(""))
        #expect(try parse("stills checkout bug") == .stills("checkout bug"))
        #expect(try parse("add shot.png") == .add("/work/shot.png"))
        #expect(try parse("add /tmp/shot.png") == .add("/tmp/shot.png"))
        for line in ["", "find", "add", "add a b", "latest --all", "keep a.png", "delete a.png"] {
            #expect(throws: AgentCall.Mistake.usage, "\(line)") { try parse(line) }
        }
    }

    private func capture(_ name: String, _ kind: Capture.Kind, day: Double, isKept: Bool = false) -> Capture {
        Capture(path: "/p/" + name, kind: kind, isKept: isKept, taken: after(days: day), stamp: nil)
    }

    @Test func picksTheNewest() {
        let all = [capture("old.png", .screenshot, day: 1), capture("new.mov", .recording, day: 3), capture("mid.png", .screenshot, day: 2, isKept: true)]
        #expect(AgentCall.latest(.any).pick(from: all, words: [:]).map(\.name) == ["new.mov"])
        #expect(AgentCall.latest(.screenshot).pick(from: all, words: [:]).map(\.name) == ["mid.png"])
        #expect(AgentCall.latest(.any).pick(from: [], words: [:]).isEmpty)
        #expect(AgentCall.find("declined").pick(from: all, words: ["/p/old.png": "Payment declined", "/p/mid.png": "DECLINED"]).map(\.name) == ["mid.png", "old.png"])
        let many = (0..<50).map { capture("a\($0).png", .screenshot, day: Double($0)) }
        #expect(AgentCall.find("a").pick(from: many, words: [:]).count == AgentCall.most)
    }

    @Test func picksARecordingForStills() {
        let all = [capture("Checkout.mov", .recording, day: 1), capture("new.mov", .recording, day: 2), capture("Checkout.png", .screenshot, day: 3)]
        #expect(AgentCall.stills("").pick(from: all, words: [:]).map(\.name) == ["new.mov"])
        #expect(AgentCall.stills("checkout").pick(from: all, words: [:]).map(\.name) == ["Checkout.mov"])
        #expect(AgentCall.stills("/p/Checkout.mov").pick(from: all, words: [:]).map(\.name) == ["Checkout.mov"])
        #expect(AgentCall.stills("/p/Checkout.png").pick(from: all, words: [:]).isEmpty)
    }

    @Test func findsTheProjectAround() throws {
        let world = try World()
        defer { world.remove() }
        try FileManager.default.createDirectory(atPath: world.root + "/shop/src/deep", withIntermediateDirectories: true)
        #expect(AgentCall.project(of: world.root + "/shop/src") == world.root + "/shop/src")
        // In a worktree, `.git` is a file.
        try world.make(".git", in: world.root + "/shop")
        #expect(AgentCall.project(of: world.root + "/shop/src/deep").hasSuffix("/shop"))
    }

    @Test func aQuestionGetsItsOwnAnswer() async throws {
        let box = Mailbox(folder: NSTemporaryDirectory() + "desk-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(atPath: box.folder) }
        let request = Mailbox.Request(project: "/shop", call: .find("a \"b\"\n"))
        async let answer = Task.detached { try box.ask(request) }.value
        var taken: [Mailbox.Request] = []
        while taken.isEmpty { taken = box.take(); try await Task.sleep(for: .milliseconds(5)) }
        #expect(taken == [request])
        #expect(box.take().isEmpty)
        box.answer(request, with: .init(lines: ["/p/a.png"]))
        #expect(try await answer == .init(lines: ["/p/a.png"]))
        #expect(try FileManager.default.contentsOfDirectory(atPath: box.folder).isEmpty)
    }

    @Test func whoAsksFirstIsAnsweredFirst() throws {
        let box = Mailbox(folder: NSTemporaryDirectory() + "desk-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(atPath: box.folder) }
        try box.open()
        let asked = (0..<8).map { Mailbox.Request(project: "\($0)", call: .latest(.any)) }
        for (request, number) in zip(asked, 0...) {
            let file = box.folder + "/" + request.id.uuidString + ".request"
            try JSONEncoder().encode(request).write(to: URL(fileURLWithPath: file))
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: Double(number) * 0.1 - 2)], ofItemAtPath: file)
        }
        #expect(box.take() == asked)
    }

    @Test func aNewerCommandIsToldAtOnce() throws {
        let box = Mailbox(folder: NSTemporaryDirectory() + "desk-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(atPath: box.folder) }
        try box.open()
        let id = UUID().uuidString
        try Data(#"{"id":"\#(id)","project":"/shop","call":{"somethingNew":{}}}"#.utf8).write(to: URL(fileURLWithPath: box.folder + "/\(id).request"))
        #expect(box.take().isEmpty)
        let answer = try JSONDecoder().decode(Mailbox.Answer.self, from: Data(contentsOf: URL(fileURLWithPath: box.folder + "/\(id).answer")))
        #expect(answer == .init(problem: Mailbox.unknown))
    }

    @Test func onlyTheProjectInQuestionWaits() {
        func request(_ project: String, _ words: String = "") -> Mailbox.Request { .init(project: project, call: .notes(words)) }
        var desk = Desk(), known: [String: Desk.Standing] = ["/yes": .allowed, "/no": .refused]
        func rest() -> [Mailbox.Request] { var all: [Mailbox.Request] = []; while let next = desk.next() { all.append(next) }; return all }
        #expect(desk.next() == nil && desk.question == nil)
        let new = [request("/new", "1"), request("/new", "2")], other = request("/other"), yes = [request("/yes", "1"), request("/yes", "2")], no = request("/no")
        desk.take([new[0], yes[0], other, no, new[1], yes[1]]) { known[$0] ?? .unknown }
        #expect(rest() == [yes[0], no, yes[1]])
        #expect(desk.question == "/new")
        // The answer about one says nothing about another.
        known["/new"] = .allowed
        desk.settle("/new")
        let late = request("/new", "3")
        desk.take([late]) { known[$0] ?? .unknown }
        #expect(rest() == new + [late] && desk.question == "/other")
        desk.settle("/other")
        #expect(rest() == [other] && desk.question == nil)
    }

    @Test func onlyASearchWaitsForWords() {
        for call in [AgentCall.find("total"), .notes("total")] { #expect(call.needsWords, "\(call)") }
        for call in [AgentCall.latest(.any), .add("/a.png"), .addToPack("/a.png", note: nil), .addFix("/a.png", for: "/b.png", note: nil), .pack("bug"), .stills("bug"), .answer("bug"), .notes(" ")] {
            #expect(!call.needsWords, "\(call)")
        }
    }

    @Test func saysWhenNobodyIsThere() throws {
        let box = Mailbox(folder: NSTemporaryDirectory() + "desk-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(atPath: box.folder) }
        #expect(throws: Mailbox.Trouble.notOpen) { try box.ask(.init(project: "/shop", call: .latest(.any)), takenWithin: 0.1) }
        #expect(box.take().isEmpty)
    }

    @Test func forgetsAQuestionThatNobodyWaitsFor() throws {
        let box = Mailbox(folder: NSTemporaryDirectory() + "desk-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(atPath: box.folder) }
        try box.open()
        let request = Mailbox.Request(project: "/shop", call: .latest(.any))
        let file = box.folder + "/" + request.id.uuidString + ".request"
        try JSONEncoder().encode(request).write(to: URL(fileURLWithPath: file))
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -60)], ofItemAtPath: file)
        #expect(box.take().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file))
    }

    @Test func refusesAFolderThatOthersCanRead() throws {
        let box = Mailbox(folder: NSTemporaryDirectory() + "desk-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(atPath: box.folder) }
        try FileManager.default.createDirectory(atPath: box.folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o755])
        #expect(throws: Mailbox.Trouble.noFolder) { try box.open() }
    }

    @Test func addsACopyAndLeavesTheOriginal() throws {
        let world = try World()
        defer { world.remove() }
        let picture = try world.make("chart.png", in: world.desktop)
        let new = try world.pond.addCopy(of: picture, now: start)
        #expect(world.text(picture) == "x" && world.text(new) == "x")
        #expect(try world.pond.look(now: start).first?.daysLeft(now: start) == 7)
        let secret = try world.make("key.txt", in: world.desktop)
        #expect(throws: (any Error).self) { try world.pond.addCopy(of: secret, now: start) }
        try FileManager.default.createSymbolicLink(atPath: world.desktop + "/link.png", withDestinationPath: secret)
        #expect(throws: (any Error).self) { try world.pond.addCopy(of: world.desktop + "/link.png", now: start) }
        #expect(world.names(world.pond.captures) == ["chart.png"])
    }

    @Test func theSkillNeverReplacesSomethingElse() throws {
        let world = try World()
        defer { world.remove() }
        let skill = AgentSkill(home: world.root, command: "/Apps/It's Puddle.app/puddle")
        let file = world.root + "/.claude/skills/puddle/SKILL.md"
        #expect(skill.install() == nil && skill.isInstalled)
        #expect(world.text(file)?.contains("'/Apps/It'\\''s Puddle.app/puddle' latest") == true)
        // Another Puddle knows it for its own.
        #expect(AgentSkill(home: world.root, command: "/other").install() == nil)
        #expect(world.text(file)?.contains("'/other' latest") == true)
        try Data((world.text(file)! .replacingOccurrences(of: "few words", with: "many words")).utf8).write(to: URL(fileURLWithPath: file))
        #expect(skill.install() != nil && skill.uninstall() != nil)
        #expect(world.text(file)?.contains("many words") == true)
        try FileManager.default.removeItem(atPath: file)
        #expect(skill.install() != nil, "An empty folder of that name isn't ours either")
    }

    @Test func anOlderSkillOfThisPuddleIsBroughtUpToDate() throws {
        let world = try World()
        defer { world.remove() }
        let skill = AgentSkill(home: world.root, command: "/p"), file = world.root + "/.claude/skills/puddle/SKILL.md"
        skill.refresh()
        #expect(world.text(file) == nil, "Nobody asked for it")
        // As an earlier version wrote it.
        func write(_ text: String) throws { try Data(text.utf8).write(to: URL(fileURLWithPath: file)) }
        #expect(skill.install() == nil)
        try write(AgentSkill.signed("# Puddle\n- `'/p' latest`\n"))
        skill.refresh()
        #expect(skill.isInstalled)
        for other in [AgentSkill.signed("# Puddle\n- `'/other/p' latest`\n"), "# Puddle\n- `'/p' latest`, and my own words\n"] {
            try write(other)
            skill.refresh()
            #expect(world.text(file) == other)
        }
    }

    @Test func theSkillGoesWithoutATrace() throws {
        let world = try World()
        defer { world.remove() }
        try FileManager.default.createDirectory(atPath: world.root + "/.agents", withIntermediateDirectories: true)
        let skill = AgentSkill(home: world.root, command: "/p")
        #expect(skill.install() == nil)
        #expect(world.names(world.root + "/.agents/skills/puddle") == ["SKILL.md"])
        #expect(world.names(world.root + "/.claude").isEmpty)
        #expect(skill.uninstall() == nil && !skill.isInstalled)
        #expect(world.names(world.root + "/.agents/skills").isEmpty)
    }
}
